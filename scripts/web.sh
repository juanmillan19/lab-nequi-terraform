#!/bin/bash
dnf install -y nginx
cat > /etc/nginx/conf.d/api.conf <<'NG'
server {
    listen 80 default_server;
    location / {
        proxy_pass http://${api_ip}:8000;
    }
}
NG
sed -i 's/listen       80;/listen       8080;/; s/listen       \[::\]:80;/listen       [::]:8080;/' /etc/nginx/nginx.conf
systemctl enable --now nginx
