#!/bin/bash
# Boot-time setup of ONE MySQL 8.4 node (role primary or replica).
# Started once by EC2 user data as root. Secrets are read from SSM Parameter Store
# through the instance profile. Nothing secret lives in user data or in git.
set -euo pipefail
export HOME=/root

if [ -f /var/lib/db-ops-setup-done ]; then
  echo "setup already done"
  exit 0
fi

# shellcheck disable=SC1091
. /etc/db/node.env

log() { echo "[$(date -u +%FT%TZ)] $*"; }
ssm() { aws ssm get-parameter --name "$1" --with-decryption --query Parameter.Value --output text; }
retry() { local n=$1 i; shift; for i in $(seq 1 "$n"); do "$@" && return 0; sleep 10; done; return 1; }

log "role=$ROLE: waiting for outbound HTTPS (needs the NAT gateway)"
retry 60 curl -fsS --max-time 5 -o /dev/null https://repo.mysql.com/

log "installing MySQL 8.4 LTS from the official repository"
cat > /etc/yum.repos.d/mysql-8.4-lts.repo <<'EOF'
[mysql-8.4-lts-community]
name=MySQL 8.4 LTS Community Server
baseurl=https://repo.mysql.com/yum/mysql-8.4-community/el/9/$basearch/
enabled=1
gpgcheck=1
gpgkey=https://repo.mysql.com/RPM-GPG-KEY-mysql-2023
EOF
rpm --import https://repo.mysql.com/RPM-GPG-KEY-mysql-2023
dnf install -y mysql-community-server
systemctl stop mysqld 2>/dev/null || true

log "preparing the separate encrypted data disk $VOLUME_ID"
DEV="/dev/disk/by-id/nvme-Amazon_Elastic_Block_Store_${VOLUME_ID//-/}"
retry 60 test -b "$DEV"
if ! blkid "$DEV" >/dev/null 2>&1; then
  mkfs.xfs -f "$DEV"
fi
UUID=$(blkid -s UUID -o value "$DEV")
grep -q "$UUID" /etc/fstab || echo "UUID=$UUID /var/lib/mysql xfs defaults,nofail 0 2" >> /etc/fstab
mount -a
chown mysql:mysql /var/lib/mysql
chmod 0750 /var/lib/mysql

case "$PW_REQUIRE_SYMBOL" in true | yes | 1) SPECIAL_COUNT=1 ;; *) SPECIAL_COUNT=0 ;; esac

log "writing the MySQL configuration (GTID, binlog, no X protocol)"
cat >> /etc/my.cnf <<EOF

# --- added by the $PREFIX bootstrap ---
[mysqld]
server-id=$SERVER_ID
bind-address=0.0.0.0
mysqlx=OFF
skip-name-resolve=ON
log-bin=binlog
binlog_expire_logs_seconds=259200
gtid_mode=ON
enforce_gtid_consistency=ON
sync_binlog=1
innodb_flush_log_at_trx_commit=1
innodb_buffer_pool_size=512M
relay_log=relay-bin
log_replica_updates=ON
EOF

log "initializing the data directory and starting mysqld"
mysqld --initialize-insecure --user=mysql
systemctl enable --now mysqld
retry 30 mysqladmin --silent ping

ADMIN_PW=$(ssm "$PARAM_ADMIN")
RW_PW=$(ssm "$PARAM_APP_RW")
RO_PW=$(ssm "$PARAM_APP_RO")
REPL_PW=$(ssm "$PARAM_REPL")

log "enabling the password policy (length $PW_MIN_LENGTH, special characters $SPECIAL_COUNT) and setting the root password"
# sql_log_bin=0: these steps are local to this node and must not replicate.
mysql <<SQL
SET sql_log_bin = 0;
INSTALL COMPONENT 'file://component_validate_password';
SET PERSIST validate_password.length = $PW_MIN_LENGTH;
SET PERSIST validate_password.policy = 'MEDIUM';
SET PERSIST validate_password.mixed_case_count = 1;
SET PERSIST validate_password.number_count = 1;
SET PERSIST validate_password.special_char_count = $SPECIAL_COUNT;
ALTER USER 'root'@'localhost' IDENTIFIED BY '$ADMIN_PW';
SQL

umask 077
cat > /root/.my.cnf <<EOF
[client]
user=root
password=$ADMIN_PW
EOF
chmod 0600 /root/.my.cnf

if [ "$ROLE" = primary ]; then
  log "primary: creating the database, roles and the replication user"
  {
    echo "CREATE DATABASE IF NOT EXISTS \`$DB_NAME\` CHARACTER SET utf8mb4;"
    for pat in localhost $APP_HOSTS; do
      echo "CREATE USER IF NOT EXISTS 'admin'@'$pat' IDENTIFIED BY '$ADMIN_PW';"
      echo "GRANT ALL PRIVILEGES ON \`$DB_NAME\`.* TO 'admin'@'$pat';"
    done
    for pat in $APP_HOSTS; do
      echo "CREATE USER IF NOT EXISTS 'app_rw'@'$pat' IDENTIFIED BY '$RW_PW' WITH MAX_USER_CONNECTIONS 100;"
      echo "GRANT SELECT, INSERT, UPDATE, DELETE ON \`$DB_NAME\`.* TO 'app_rw'@'$pat';"
      echo "CREATE USER IF NOT EXISTS 'app_ro'@'$pat' IDENTIFIED BY '$RO_PW' WITH MAX_USER_CONNECTIONS 20;"
      echo "GRANT SELECT ON \`$DB_NAME\`.* TO 'app_ro'@'$pat';"
    done
    for pat in $DB_HOSTS; do
      echo "CREATE USER IF NOT EXISTS 'repl'@'$pat' IDENTIFIED BY '$REPL_PW';"
      echo "GRANT REPLICATION SLAVE ON *.* TO 'repl'@'$pat';"
    done
  } | mysql

  log "primary: creating the application schema (owned by admin, app_rw has no DDL)"
  mysql "$DB_NAME" <<'SCHEMA'
CREATE TABLE IF NOT EXISTS items (
  id INT NOT NULL AUTO_INCREMENT,
  title VARCHAR(200) NOT NULL,
  description TEXT NOT NULL,
  created_at DATETIME NOT NULL,
  attachment_key VARCHAR(300) NULL,
  attachment_name VARCHAR(200) NULL,
  attachment_type VARCHAR(100) NULL,
  PRIMARY KEY (id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
SCHEMA
else
  log "replica: waiting for the primary at $PRIMARY_IP"
  # --no-defaults: /root/.my.cnf (root password) would otherwise override MYSQL_PWD for user repl.
  retry 120 env MYSQL_PWD="$REPL_PW" mysql --no-defaults -h "$PRIMARY_IP" -u repl -e 'SELECT 1'
  mysql <<SQL
CHANGE REPLICATION SOURCE TO SOURCE_HOST='$PRIMARY_IP', SOURCE_USER='repl', SOURCE_PASSWORD='$REPL_PW', SOURCE_AUTO_POSITION=1, SOURCE_SSL=1, GET_SOURCE_PUBLIC_KEY=1;
START REPLICA;
SQL
  log "replica: waiting for the replication threads"
  retry 30 bash -c "mysql -e 'SHOW REPLICA STATUS\\G' | grep -q 'Replica_SQL_Running: Yes'"
  mysql -e 'SET PERSIST super_read_only = ON; SET PERSIST read_only = ON;'
fi

unit() { # unit NAME DESCRIPTION CALENDAR EXEC
  cat > "/etc/systemd/system/$1.service" <<EOF
[Unit]
Description=$2
[Service]
Type=oneshot
ExecStart=$4
EOF
  cat > "/etc/systemd/system/$1.timer" <<EOF
[Unit]
Description=$2 (timer)
[Timer]
OnCalendar=$3
Persistent=true
[Install]
WantedBy=timers.target
EOF
}
unit mysql-backup "Logical MySQL backup to S3 (RPO $RPO_MINUTES min)" "*:0/$BACKUP_INTERVAL_MIN" /opt/db-ops/backup.sh
unit db-snapshot "EBS snapshot of the MySQL data disk (${SNAPSHOT_RETENTION_DAYS} d retention)" "*-*-* 00/6:17:00" /opt/db-ops/snapshot.sh
unit db-healthcheck "MySQL health check and CloudWatch metrics" "minutely" "/opt/db-ops/healthcheck.sh --push"
systemctl daemon-reload
systemctl enable --now db-healthcheck.timer
systemctl enable --now db-snapshot.timer
if [ "$ROLE" = primary ]; then
  systemctl enable --now mysql-backup.timer
fi

touch /var/lib/db-ops-setup-done
log "setup finished"
