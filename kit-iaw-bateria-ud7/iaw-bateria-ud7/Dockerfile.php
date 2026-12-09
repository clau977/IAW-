# UD7 (WordPress) — PHP-FPM 8.3 de laboratorio, IAW ASIR 2.º
# Partimos de la imagen oficial wordpress:php8.3-fpm SOLO por su PHP: trae ya las extensiones que pide WordPress
# (mysqli, gd, imagick, intl, zip, exif…). WordPress no lo instala ella: su arranque mágico no se usa (command propio).
FROM wordpress:php8.3-fpm
# PHP-FPM trabaja con tu usuario (1000): lo que crea WordPress (wp-config.php, subidas) sigue siendo tuyo
RUN usermod -u 1000 www-data && groupmod -g 1000 www-data
# socat: WordPress se llama a sí mismo en https://gaceta.localhost:8450 = 127.0.0.1:8450 → reenvío al contenedor nginx
RUN apt-get update && apt-get install -y --no-install-recommends socat nano && apt-get clean && rm -rf /var/lib/apt/lists/*
# Los programas, descargados de su web oficial y guardados aparte (/opt): el arranque los copia a www/ la primera vez
RUN set -eux; mkdir -p /opt/wordpress /opt/wiki; \
    curl -fsSL https://es.wordpress.org/latest-es_ES.tar.gz | tar -xz -C /opt/wordpress --strip-components=1; \
    curl -fsSL https://download.dokuwiki.org/src/dokuwiki/dokuwiki-stable.tgz | tar -xz -C /opt/wiki --strip-components=1; \
    chown -R 1000:1000 /opt/wordpress /opt/wiki
# OPcache, como en la UD4: en el laboratorio mira los .php en cada petición
RUN echo 'opcache.revalidate_freq = 0' > /usr/local/etc/php/conf.d/zz-lab.ini
