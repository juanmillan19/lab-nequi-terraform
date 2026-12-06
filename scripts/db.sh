#!/bin/bash
dnf install -y postgresql15-server
postgresql-setup --initdb
echo "listen_addresses = '*'" >> /var/lib/pgsql/data/postgresql.conf
echo "host all all 10.60.0.0/16 md5" >> /var/lib/pgsql/data/pg_hba.conf
systemctl enable --now postgresql
sudo -u postgres psql <<'SQL'
CREATE USER nequi WITH PASSWORD 'LabNequi2026';
CREATE DATABASE nequidb OWNER nequi;
\c nequidb
CREATE TABLE cuentas (id SERIAL PRIMARY KEY, titular TEXT, saldo NUMERIC);
INSERT INTO cuentas (titular, saldo) VALUES ('Usuario Demo 1', 150000), ('Usuario Demo 2', 320000);
ALTER TABLE cuentas OWNER TO nequi;
SQL
