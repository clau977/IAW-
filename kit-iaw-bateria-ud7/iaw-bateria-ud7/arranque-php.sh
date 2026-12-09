#!/bin/sh
# Arranque del contenedor «php»: la primera vez copia WordPress a www/cumbres y DokuWiki a www/rutas (si están vacías) y
# arranca PHP-FPM. Es lo que harías en un servidor: descargar y descomprimir en la carpeta de la web.
set -e
for par in wordpress:cumbres wiki:rutas; do
    origen=/opt/${par%%:*}; destino=/var/www/${par##*:}
    if [ ! -e "$destino/index.php" ] && [ ! -e "$destino/doku.php" ]; then
        mkdir -p "$destino"; cp -a "$origen/." "$destino/"; echo "Copiado $origen → $destino"
    fi
done
chown 1000:1000 /var/www/cumbres /var/www/rutas
socat TCP-LISTEN:8453,fork,reuseaddr,bind=127.0.0.1 TCP:nginx:8453 &   # WordPress → sí mismo (ver compose.yaml)
exec php-fpm
