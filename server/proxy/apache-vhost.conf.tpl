# BSI Remote — página de download (proxy para o Nginx do container)
# Gerado por scripts/install-server.sh. Variáveis: __WEB_HOST__, __WEB_LOCAL_PORT__
# O certbot --apache cria o vhost :443 (…-le-ssl.conf) a partir deste.
<VirtualHost *:80>
    ServerName __WEB_HOST__

    ProxyPreserveHost On
    ProxyRequests Off
    ProxyPass        / http://127.0.0.1:__WEB_LOCAL_PORT__/
    ProxyPassReverse / http://127.0.0.1:__WEB_LOCAL_PORT__/
    RequestHeader set X-Forwarded-Proto expr=%{REQUEST_SCHEME}
    Header always set Strict-Transport-Security "max-age=31536000" "expr=%{HTTPS} == 'on'"

    ErrorLog  ${APACHE_LOG_DIR}/bsi-remote-error.log
    CustomLog ${APACHE_LOG_DIR}/bsi-remote-access.log combined
</VirtualHost>
