#!/usr/bin/env bash
# Batería UD7 · El Club de Montaña Las Cumbres (WordPress + DokuWiki). El mando a distancia: no hace falta escribir órdenes de Docker.
#   ./bateria.sh arrancar          levanta la web y la wiki (la primera vez tarda: descarga y construye las imágenes)
#   ./bateria.sh comprobar [N]     comprueba todo, o solo el bloque N, con pistas
#   ./bateria.sh sql               aplica sql/bloque1.sql como root, dentro del servidor de base de datos (bloque 1)
#   ./bateria.sh mariadb           la consola de MariaDB como root, para mirar (EXIT; para salir)
#   ./bateria.sh wp ORDEN…         una orden de wp-cli sobre la web del club (para mirar: ./bateria.sh wp user list)
#   ./bateria.sh recargar          aplica tus cambios: nginx -t + recarga Nginx (y enlaza los .conf nuevos), y reinicia PHP
#   ./bateria.sh php-ini           lo que vale ahora en PHP: upload_max_filesize, post_max_size y expose_php
#   ./bateria.sh logs              las últimas líneas de los logs de error de Nginx
#   ./bateria.sh parar             lo apaga todo (la base de datos y tus ficheros se conservan)
#   ./bateria.sh desde-cero        borra la base de datos, WordPress y DokuWiki y los deja como al principio (tus .conf y .sql no)
set -uo pipefail
cd "$(dirname "$0")"
# Tu usuario, para que lo que escriben los contenedores siga siendo tuyo. Con Docker Desktop o con Docker sin root,
# dentro del contenedor tú eres root (0:0): con otro usuario, ni Git ni las copias podrían escribir en tus carpetas.
if docker info --format '{{.OperatingSystem}} {{.SecurityOptions}}' 2>/dev/null | grep -qE 'Docker Desktop|rootless'; then
    export YO=0:0
else
    export YO="$(id -u):$(id -g)"
fi
V=$'\e[32m'; R=$'\e[31m'; N=$'\e[1m'; X=$'\e[0m'
ROOTPW=raiz-de-la-bateria      # la de compose.yaml: solo para la batería

command -v docker >/dev/null 2>&1 || { echo "${R}✘ No encuentro Docker.${X} Es el mismo de la práctica 1: instálalo (o arranca Docker Desktop) y vuelve a probar."; exit 1; }
docker compose version >/dev/null 2>&1 || { echo "${R}✘ Docker no responde.${X} ¿Está arrancado? (en Linux: sudo systemctl start docker)"; exit 1; }
esperar_db() { for _ in $(seq 1 60); do docker compose exec -T db healthcheck.sh --connect --innodb_initialized >/dev/null 2>&1 && return 0; sleep 1; done; echo "${R}✘ MariaDB no arranca:${X} docker compose logs db"; exit 1; }
recargar() {
    docker compose exec -T nginx sh -c 'for f in /etc/nginx/sites-available/*.conf; do ln -sf "$f" /etc/nginx/sites-enabled/; done; for l in /etc/nginx/sites-enabled/*; do [ -e "$l" ] || rm -f "$l"; done'
    docker compose exec -T nginx nginx -t || return 1
    # nginx -t ya ha creado los logs de un sitio nuevo: que sean tuyos y no de root (Nginx los abre sin cambiarlos)
    docker compose exec -T nginx sh -c 'chown "$(stat -c %u:%g /var/log/nginx)" /var/log/nginx/*.log 2>/dev/null; nginx -s reload' && echo "${V}✔ Nginx recargado${X}" || return 1
    docker compose restart php >/dev/null && echo "${V}✔ PHP reiniciado${X} (lee otra vez servidor/php)"
}

case "${1:-ayuda}" in
  arrancar)
    mkdir -p www/cumbres www/rutas logs
    docker compose up -d --build || exit 1
    esperar_db
    # Si algo de www/ no es tuyo (un kit anterior, o PHP ya estaba en marcha), PHP lo devuelve a tu nombre al reiniciarse.
    # Antes se espera a que PHP acabe de arrancar: la primera vez copia WordPress y DokuWiki y después los pone a tu nombre.
    for _ in $(seq 1 30); do [ "$(docker compose exec -T php cat /proc/1/comm 2>/dev/null)" = php-fpm ] && break; sleep 1; done
    if [ -n "$(find www ! -user "$(id -u)" -print -quit 2>/dev/null)" ]; then
        echo "Hay ficheros de www/ a nombre de otro usuario: reinicio PHP para devolvértelos…"
        docker compose up -d --force-recreate php >/dev/null 2>&1; sleep 5
        [ -z "$(find www ! -user "$(id -u)" -print -quit 2>/dev/null)" ] && echo "${V}✔ Todo es tuyo otra vez${X}" \
            || echo "${R}✘ Siguen ficheros a nombre de otro:${X} ls -la www/cumbres · avisa al profesor"
    fi
    echo
    echo "${V}✔ En marcha:${X} https://cumbres.localhost:8453 (la web) y, en el bloque 5, https://rutas.localhost:8453 (la wiki)"
    echo "  El certificado es de prueba: acepta el aviso del navegador."
    echo "  Ahora: ${N}./bateria.sh comprobar${X}  (al principio, solo los ejemplos 👀 en verde: 3 de 36)" ;;
  comprobar)
    bash comprobador/comprobar.sh "${2:-}" ;;
  sql)
    echo "Aplicando sql/bloque1.sql como root…"
    if docker compose exec -T db mariadb -uroot -p"$ROOTPW" < sql/bloque1.sql; then
        echo "${V}✔ Aplicado.${X} Ahora: ./bateria.sh comprobar 1"
    else
        echo "${R}✘ MariaDB ha parado en el error de arriba${X} («at line NN»: la línea de sql/bloque1.sql). Lo de antes de esa línea sí se ha aplicado."; exit 1
    fi ;;
  mariadb)
    docker compose exec db mariadb -uroot -p"$ROOTPW" cumbres ;;
  wp)
    shift; docker compose exec admin wp "$@" ;;
  recargar)
    recargar ;;
  php-ini)
    docker compose exec -T php php -i | grep -E '^(upload_max_filesize|post_max_size|expose_php) ' ;;
  logs)
    for f in logs/cumbres_error.log logs/rutas_error.log; do
      [ -s "$f" ] && { echo "${N}── $f${X}"; tail -n 8 "$f"; }
    done ;;
  parar)
    docker compose down ;;
  desde-cero)
    docker compose down -v
    docker run --rm -v "$PWD/www":/w alpine:3.20 sh -c 'rm -rf /w/cumbres/* /w/cumbres/.[!.]* /w/rutas/* /w/rutas/.[!.]*' 2>/dev/null
    touch www/cumbres/.gitkeep www/rutas/.gitkeep
    docker compose up -d && esperar_db && echo "${V}✔ Como al principio:${X} WordPress y DokuWiki sin instalar y la base vacía. Lo tuyo de sql/bloque1.sql: ./bateria.sh sql" ;;
  *)
    sed -n '2,13p' "$0" | sed 's/^# \{0,1\}//' ;;
esac
