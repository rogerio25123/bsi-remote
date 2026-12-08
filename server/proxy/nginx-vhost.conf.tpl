# BSI Remote — página de download (Nginx do host como proxy reverso)
# Usado pelo install-server.sh em VPS sem Apache. Variáveis: __WEB_HOST__, __WEB_LOCAL_PORT__
# O certbot --nginx adiciona o bloco HTTPS a este arquivo.
server {
    listen 80;
    listen [::]:80;
    server_name __WEB_HOST__;
    server_tokens off;

    client_max_body_size 1m;

    location / {
        proxy_pass http://127.0.0.1:__WEB_LOCAL_PORT__;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }

    access_log /var/log/nginx/bsi-remote-access.log;
    error_log  /var/log/nginx/bsi-remote-error.log;
}
