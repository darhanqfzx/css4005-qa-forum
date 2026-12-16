-- Schema owned by the admin role. The app role (app_rw) has DML only, so tables must exist
-- before the app starts; SQLAlchemy create_all then finds them and issues no DDL.
-- Keep in sync with app/db.py (class Item).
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
