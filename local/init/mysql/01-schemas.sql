-- One schema + least-privilege user per MySQL-backed service (dev passwords only).
CREATE DATABASE IF NOT EXISTS identity;
CREATE USER IF NOT EXISTS 'identity'@'%' IDENTIFIED BY 'identity';
GRANT ALL PRIVILEGES ON identity.* TO 'identity'@'%';
CREATE DATABASE IF NOT EXISTS inventory;
CREATE USER IF NOT EXISTS 'inventory'@'%' IDENTIFIED BY 'inventory';
GRANT ALL PRIVILEGES ON inventory.* TO 'inventory'@'%';
FLUSH PRIVILEGES;
