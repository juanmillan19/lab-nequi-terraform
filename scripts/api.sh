#!/bin/bash
dnf install -y python3-pip
pip3 install fastapi uvicorn psycopg2-binary
mkdir -p /opt/api
cat > /opt/api/main.py <<'PY'
import urllib.request, psycopg2
from fastapi import FastAPI

DB_HOST = "${db_ip}"
app = FastAPI()

def zona():
    req = urllib.request.Request("http://169.254.169.254/latest/api/token", method="PUT",
                                 headers={"X-aws-ec2-metadata-token-ttl-seconds": "60"})
    token = urllib.request.urlopen(req, timeout=2).read().decode()
    req = urllib.request.Request("http://169.254.169.254/latest/meta-data/placement/availability-zone",
                                 headers={"X-aws-ec2-metadata-token": token})
    return urllib.request.urlopen(req, timeout=2).read().decode()

@app.get("/health")
def health():
    return {"status": "ok", "servicio": "api", "zona": zona()}

@app.get("/cuentas")
def cuentas():
    con = psycopg2.connect(host=DB_HOST, dbname="nequidb", user="nequi", password="LabNequi2026")
    cur = con.cursor()
    cur.execute("SELECT id, titular, saldo FROM cuentas ORDER BY id")
    filas = [{"id": r[0], "titular": r[1], "saldo": float(r[2])} for r in cur.fetchall()]
    con.close()
    return {"db_host": DB_HOST, "cuentas": filas}
PY
cat > /etc/systemd/system/api.service <<'SVC'
[Unit]
Description=API FastAPI
After=network.target
[Service]
WorkingDirectory=/opt/api
ExecStart=/usr/local/bin/uvicorn main:app --host 0.0.0.0 --port 8000
Restart=always
[Install]
WantedBy=multi-user.target
SVC
systemctl daemon-reload
systemctl enable --now api
