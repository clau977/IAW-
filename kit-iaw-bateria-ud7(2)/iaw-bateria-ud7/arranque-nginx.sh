#!/bin/sh
# Arranque del contenedor «nginx»: enlaza TODOS los sitios de servidor/nginx (*.conf) y arranca Nginx.
# Un sitio nuevo con Nginx ya en marcha: ln -s … en sites-enabled y nginx -s reload (o docker compose restart nginx).
set -e
for f in /etc/nginx/sites-available/*.conf; do [ -e "$f" ] && ln -sf "$f" /etc/nginx/sites-enabled/; done
# Los logs de logs/, a nombre del dueño de la carpeta (tu usuario) y no de root: nginx -t los crea y se los pasamos
nginx -t -q || true
chown "$(stat -c %u:%g /var/log/nginx)" /var/log/nginx/*.log 2>/dev/null || true
exec nginx -g 'daemon off;'
