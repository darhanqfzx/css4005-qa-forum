-- Reference of the MySQL roles created on the PRIMARY by deploy/scripts/db/setup-mysql.sh.
-- Passwords are NOT stored here: they live in SSM Parameter Store (SecureString)
-- under /<prefix>/db/*. Replace the placeholders only when running by hand.
-- Variant policy: min length 16, special characters NOT required.

INSTALL COMPONENT 'file://component_validate_password';
SET PERSIST validate_password.length = 16;
SET PERSIST validate_password.policy = 'MEDIUM';
SET PERSIST validate_password.mixed_case_count = 1;
SET PERSIST validate_password.number_count = 1;
SET PERSIST validate_password.special_char_count = 0;

CREATE DATABASE IF NOT EXISTS qa_forum CHARACTER SET utf8mb4;

-- Schema owner (DDL/migrations). Reachable from localhost and the app subnets only.
CREATE USER IF NOT EXISTS 'admin'@'localhost' IDENTIFIED BY '<ADMIN_PASSWORD>';
CREATE USER IF NOT EXISTS 'admin'@'10.102.10.%' IDENTIFIED BY '<ADMIN_PASSWORD>';
CREATE USER IF NOT EXISTS 'admin'@'10.102.11.%' IDENTIFIED BY '<ADMIN_PASSWORD>';
GRANT ALL PRIVILEGES ON qa_forum.* TO 'admin'@'localhost', 'admin'@'10.102.10.%', 'admin'@'10.102.11.%';

-- Application read/write: data changes only, no DDL.
CREATE USER IF NOT EXISTS 'app_rw'@'10.102.10.%' IDENTIFIED BY '<APP_RW_PASSWORD>' WITH MAX_USER_CONNECTIONS 100;
CREATE USER IF NOT EXISTS 'app_rw'@'10.102.11.%' IDENTIFIED BY '<APP_RW_PASSWORD>' WITH MAX_USER_CONNECTIONS 100;
GRANT SELECT, INSERT, UPDATE, DELETE ON qa_forum.* TO 'app_rw'@'10.102.10.%', 'app_rw'@'10.102.11.%';

-- Read-only (reports, replica reads).
CREATE USER IF NOT EXISTS 'app_ro'@'10.102.10.%' IDENTIFIED BY '<APP_RO_PASSWORD>' WITH MAX_USER_CONNECTIONS 20;
CREATE USER IF NOT EXISTS 'app_ro'@'10.102.11.%' IDENTIFIED BY '<APP_RO_PASSWORD>' WITH MAX_USER_CONNECTIONS 20;
GRANT SELECT ON qa_forum.* TO 'app_ro'@'10.102.10.%', 'app_ro'@'10.102.11.%';

-- Replication: only from the DB subnets.
CREATE USER IF NOT EXISTS 'repl'@'10.102.20.%' IDENTIFIED BY '<REPLICATION_PASSWORD>';
CREATE USER IF NOT EXISTS 'repl'@'10.102.21.%' IDENTIFIED BY '<REPLICATION_PASSWORD>';
GRANT REPLICATION SLAVE ON *.* TO 'repl'@'10.102.20.%', 'repl'@'10.102.21.%';
