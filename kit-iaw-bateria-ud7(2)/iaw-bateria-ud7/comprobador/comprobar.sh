#!/usr/bin/env bash
# Comprobador de la batería UD7 (el Club de Montaña Las Cumbres). Se lanza con: ./bateria.sh comprobar [N]
# La web y la wiki se miran con curl DESDE «cliente», como un visitante, pasando por Nginx. La base de datos, como root
# DENTRO de su servidor. WordPress por dentro, con wp-cli desde «admin».
# No da la solución: dice qué caso falla, qué ha salido y, si es una trampa conocida, cuál es.
set -u   # sin pipefail: «… | grep -q» corta la tubería al encontrar y daría falsos fallos
cd "$(dirname "$0")/.."
# Si algo de www/ no es tuyo, casi todo lo demás falla: se avisa antes y se dice cómo arreglarlo
if [ -n "$(find www ! -user "$(id -u)" -print -quit 2>/dev/null)" ]; then
    printf '\e[31m✘ Hay ficheros de www/ a nombre de otro usuario\e[0m (%s).\n' "$(find www ! -user "$(id -u)" -print -quit)"
    printf '  Arréglalo con: \e[1m./bateria.sh parar\e[0m y después \e[1m./bateria.sh arrancar\e[0m (no pierdes nada).\n\n'
fi
SOLO=${1:-}
U=https://cumbres.localhost:8453
W=https://rutas.localhost:8453
ROOTPW=raiz-de-la-bateria
WP=www/cumbres
DW=www/rutas

V=$'\e[32m'; R=$'\e[31m'; A=$'\e[33m'; G=$'\e[90m'; N=$'\e[1m'; X=$'\e[0m'

# ── Acceso a los contenedores ────────────────────────────────────────────────
web()    { docker compose exec -T cliente curl -sk --max-time 15 "$@" 2>/dev/null; }      # como un visitante, por Nginx
codigo() { web -o /dev/null -w '%{http_code}' "$@"; }
sql()    { docker compose exec -T db mariadb -uroot -p"$ROOTPW" -N -B -e "$1" 2>/dev/null; }   # como root, dentro de «db»
wp()     { docker compose exec -T admin wp "$@" 2>/dev/null; }
php()    { docker compose exec -T php php -r "$1" 2>/dev/null; }

# ── 0 · Que esté arrancado, y aplicar tus cambios (igual que ./bateria.sh recargar) ──
if ! docker compose ps --status running -q cliente 2>/dev/null | grep -q .; then
    echo "${R}✘ La batería no está arrancada.${X} Primero: ${N}./bateria.sh arrancar${X}"; exit 1
fi
docker compose exec -T nginx sh -c 'for f in /etc/nginx/sites-available/*.conf; do ln -sf "$f" /etc/nginx/sites-enabled/; done; for l in /etc/nginx/sites-enabled/*; do [ -e "$l" ] || rm -f "$l"; done' 2>/dev/null
if ! salida=$(docker compose exec -T nginx nginx -t 2>&1); then
    echo "${R}✘ Un .conf de servidor/nginx tiene un error y Nginx no lo acepta (nginx -t):${X}"
    grep -E 'emerg|error' <<<"$salida" | sed 's/^/    /'
    grep -q '✍️' <<<"$salida" && echo "  ${A}💡 Quedan marcas ✍️ en el fichero: cámbialas por lo que piden (por ejemplo, el server_name de rutas.conf).${X}"
    echo "  ${A}💡 Dice el fichero y la línea («in /etc/nginx/sites-enabled/X.conf:NN»): X.conf es tu servidor/nginx/X.conf.${X}"
    exit 1
fi
docker compose exec -T nginx sh -c 'chown "$(stat -c %u:%g /var/log/nginx)" /var/log/nginx/*.log; nginx -s reload' >/dev/null 2>&1   # logs tuyos, no de root
docker compose restart php >/dev/null 2>&1
for _ in $(seq 1 20); do docker compose exec -T php sh -c 'kill -0 1' >/dev/null 2>&1 && [ "$(codigo "$U/license.txt")" = 200 ] && break; sleep 0.5; done
echo "${G}→ nginx -t ✔ · Nginx recargado · PHP reiniciado (lo mismo que ./bateria.sh recargar)${X}"

# ── Resultados ────────────────────────────────────────────────────────────────
ok=0; total=0; bok=0; btot=0; primero_dado=0
MSG=""; TRAMPA=""
declare -A EMPEZAR=(
  [1.2]="Copia el ejemplo 👀 de cumbres_copias en sql/bloque1.sql: otro nombre, otra contraseña y, en vez de la lista de permisos, ALL PRIVILEGES (apartado 2 de la UD7). Después: ./bateria.sh sql"
  [1.3]="Sale en verde si en el 1.2 el GRANT es ON cumbres.* (la base del club y nada más)."
  [1.4]="DROP USER IF EXISTS y el root que entra desde cualquier sitio: 'root'@'%'."
  [2.2]="./bateria.sh wp config create --dbname=… --dbuser=… --dbpass=… --dbhost=… --dbprefix=… (o copia wp-config-sample.php a wp-config.php y edítalo): apartado 3 de la UD7."
  [2.3]="Las 8 claves y sales: https://api.wordpress.org/secret-key/1.1/salt/ te da unas nuevas (wp config create ya las pone solo)."
  [2.4]="table_prefix en wp-config.php: algo que no sea wp_ (por ejemplo, cum_). Hay que decidirlo ANTES de instalar."
  [2.5]="Abre https://cumbres.localhost:8453 en el navegador: sale el asistente (apartado 5 de la UD7). Título: Club de Montaña Las Cumbres."
  [2.6]="En el asistente, el usuario administrador NO se llama admin. Si ya lo hiciste con admin: crea otro administrador y borra admin (Usuarios)."
  [3.2]="En servidor/nginx/cumbres.conf, location /: lo que no existe, a /index.php?\$args. Y en el escritorio: Ajustes › Enlaces permanentes › Nombre de la entrada."
  [3.3]="Dos sitios: client_max_body_size en cumbres.conf, y upload_max_filesize y post_max_size en servidor/php/cumbres.ini (apartado 8 de la UD7)."
  [3.4]="location = /xmlrpc.php { deny all; }"
  [3.5]="Una location con expresión regular para los .php de wp-content/uploads/, con deny all, ANTES de location ~ \\.php\$."
  [3.6]="location = /wp-config.php y /readme.html con deny all, y location ~ /\\. para los ficheros ocultos."
  [3.7]="expose_php = Off en servidor/php/cumbres.ini."
  [4.1]="Usuarios › Añadir nuevo (o ./bateria.sh wp user create …): secretaria (editor), guia (autor) y socio (colaborador)."
  [4.2]="Ajustes › Generales: «Cualquiera puede registrarse» sin marcar y «Perfil por defecto» Suscriptor."
  [4.3]="Ajustes › Generales › Zona horaria: Madrid (no «UTC+1»: con la ciudad, cambia sola en verano)."
  [4.4]="define( 'DISALLOW_FILE_EDIT', true ); en wp-config.php, y chmod 640 www/cumbres/wp-config.php."
  [5.1]="cp servidor/nginx/rutas.conf.plantilla servidor/nginx/rutas.conf, rellena server_name, root e index y ./bateria.sh recargar."
  [5.2]="En rutas.conf: location ~ ^/(data|conf|bin|inc|vendor)/ { deny all; } y otra para los ficheros ocultos."
  [5.3]="https://rutas.localhost:8453/install.php en el navegador. Después, borra www/rutas/install.php."
  [5.4]="En el instalador, «Política de ACL inicial»: Wiki pública (leer todos, escribir y subir los registrados)."
  [5.5]="Entra en la wiki con tu usuario, busca la página rutas:pico-del-aguila y créala, con un título ====== Pico del Águila ======"
  [6.1]="Entradas › Categorías: crea «Salidas»; tres entradas publicadas en ella. Y en Páginas, «Quiénes somos»."
  [6.2]="Medios › Añadir nuevo: una foto de más de 2 MB (si no tienes, una del móvil). Necesita el 3.3 bien."
  [6.3]="Lo hace el comprobador: 100 peticiones a la portada. Si falla, mira ./bateria.sh logs."
)

bloque() {  # bloque N "título"
    cierre_bloque
    ACTUAL=$1
    if [ -z "$SOLO" ] || [ "$SOLO" = "$1" ]; then echo; echo "${N}Bloque $1 · $2${X}"; fi
}
cierre_bloque() {
    if [ -n "${ACTUAL:-}" ] && { [ -z "$SOLO" ] || [ "$SOLO" = "$ACTUAL" ]; }; then
        echo "  ${G}— bloque $ACTUAL: $bok de $btot${X}"
    fi
    bok=0; btot=0
}
toca() { [ -z "$SOLO" ] || [ "$SOLO" = "$1" ]; }
check() {  # check ID TIPO "nombre" funcion
    local id=$1 tipo=$2 nombre=$3; shift 3
    [ -n "$SOLO" ] && [ "$SOLO" != "$ACTUAL" ] && return 0
    total=$((total+1)); btot=$((btot+1)); MSG=""; TRAMPA=""
    if "$@"; then
        ok=$((ok+1)); bok=$((bok+1)); printf '  %s✔%s %-4s %s %s\n' "$V" "$X" "$id" "$tipo" "$nombre"
    else
        printf '  %s✘%s %-4s %s %s\n' "$R" "$X" "$id" "$tipo" "$nombre"
        [ -n "$MSG" ] && printf '         %s\n' "$MSG"
        [ -n "$TRAMPA" ] && printf '         %s⚠️  Error típico: %s%s\n' "$A" "$TRAMPA" "$X"
        if [ -n "${EMPEZAR[$id]:-}" ] && { [ -n "$SOLO" ] || [ "$primero_dado" = 0 ]; }; then
            printf '         %s💡 Para empezar: %s%s\n' "$A" "${EMPEZAR[$id]}" "$X"
            [ -z "$SOLO" ] && primero_dado=1
        fi
    fi
}
pred() {  # pred ID esperado "por qué"
    local id=$1 esperado=$2 porque=$3 resp norm
    resp=$(sed -n "s/^${id//./\\.}[[:space:]]*=[[:space:]]*//p" predicciones.txt 2>/dev/null | head -1 | tr -d '\r')
    norm=$(tr '[:upper:]' '[:lower:]' <<<"$resp" | tr -d " '\"" | sed 's/^sí$/si/; s/^wp_//; s/^[a-z0-9]*_options$/options/')
    [ "$esperado" = sí ] && esperado=si
    if [ -z "$norm" ]; then MSG="Sin contestar: escribe tu respuesta en predicciones.txt, después de «$id =»."; return 1; fi
    if [ "$norm" = "$esperado" ]; then
        [ -n "$SOLO" ] && MSG_OK="$porque"
        return 0
    fi
    MSG="Has puesto «$resp»: no es eso."
    [ -n "$SOLO" ] && MSG="$MSG $porque"
    return 1
}
check_pred() {  # check_pred ID "pregunta" esperado "por qué"
    local id=$1 nombre=$2 esperado=$3 porque=$4
    MSG_OK=""
    check "$id" "🔮" "$nombre" pred "$id" "$esperado" "$porque"
    [ -n "$MSG_OK" ] && printf '         %s%s%s\n' "$G" "$MSG_OK" "$X"
    return 0
}
existe_usuario() { [ "$(sql "SELECT COUNT(*) FROM mysql.user WHERE User='$1'")" -ge 1 ] 2>/dev/null; }
solo_en_cumbres() {  # ni permisos globales ni en otras bases
    [ "$(sql "SELECT COUNT(*) FROM information_schema.USER_PRIVILEGES WHERE GRANTEE = '''$1''@''%''' AND PRIVILEGE_TYPE<>'USAGE'")" = 0 ] &&
    [ "$(sql "SELECT COUNT(*) FROM information_schema.SCHEMA_PRIVILEGES WHERE GRANTEE = '''$1''@''%''' AND TABLE_SCHEMA<>'cumbres'")" = 0 ]
}
instalado() { [ -f "$WP/wp-config.php" ] && wp core is-installed; }
cfg() { wp config get "$1"; }

# ═════════════ Bloque 1 · La base de datos y su usuario ═════════════
b1_base() { [ "$(sql "SELECT DEFAULT_CHARACTER_SET_NAME FROM information_schema.SCHEMATA WHERE SCHEMA_NAME='cumbres'")" = utf8mb4 ]; }
b1_web() {
    local hosts n
    hosts=$(sql "SELECT GROUP_CONCAT(Host) FROM mysql.user WHERE User='cumbres_web'")
    if [ -z "$hosts" ] || [ "$hosts" = NULL ]; then MSG="No existe el usuario cumbres_web. ¿Has aplicado el fichero? ./bateria.sh sql"; return 1; fi
    if ! grep -qw '%' <<<"$hosts"; then
        MSG="cumbres_web existe, pero solo desde: $hosts."
        TRAMPA="WordPress está en OTRO ordenador (el contenedor php): con 'localhost' no puede entrar. Tiene que ser 'cumbres_web'@'%'."
        return 1
    fi
    n=$(sql "SELECT COUNT(*) FROM information_schema.SCHEMA_PRIVILEGES WHERE GRANTEE = '''cumbres_web''@''%''' AND TABLE_SCHEMA='cumbres'")
    MSG="cumbres_web tiene $n permisos en cumbres."
    [ "${n:-0}" -lt 5 ] && TRAMPA="WordPress necesita crear y cambiar sus tablas (CREATE, ALTER, INDEX…): con solo SELECT, INSERT… el asistente falla al instalar."
    [ "${n:-0}" -ge 15 ] || return 1
    [ "$(docker compose exec -T admin sh -c 'php -r "\$m=@new mysqli(\"db\",\"cumbres_web\",\"Web-Cumbres-2026\",\"cumbres\"); echo \$m->connect_errno ? \"NO\" : \"SI\";"' 2>/dev/null)" = SI ] || {
        MSG="Existe y tiene permisos, pero no entra con la contraseña Web-Cumbres-2026."; return 1; }
}
b1_solo() {
    existe_usuario cumbres_web || { MSG="Todavía no existe cumbres_web (1.2)."; return 1; }
    solo_en_cumbres cumbres_web && return 0
    MSG="cumbres_web tiene permisos fuera de la base cumbres."
    TRAMPA="ON *.* le da permiso en TODAS las bases del servidor (también en mysql, donde están los usuarios). Tiene que ser ON cumbres.*"
    grep -q 'ON \*\.\*' sql/bloque1.sql ||
        TRAMPA="Tu fichero ya no tiene ON *.*, pero lo que diste antes sigue dado: GRANT suma permisos, no los cambia. Añade REVOKE ALL PRIVILEGES ON *.* FROM 'cumbres_web'@'%'; después del GRANT y ./bateria.sh sql"
    return 1
}
b1_root() {
    local h; h=$(sql "SELECT GROUP_CONCAT(Host) FROM mysql.user WHERE User='root' AND Host NOT IN ('localhost','127.0.0.1','::1')")
    MSG="root sigue entrando desde: $h"
    [ -z "$h" ] || [ "$h" = NULL ]
}

bloque 1 "La base de datos y su usuario  (sql/bloque1.sql · apartado 2 de la UD7)"
check 1.1 "👀" "La base cumbres, creada al arrancar, en utf8mb4" b1_base
check 1.2 "✍️" "cumbres_web: entra desde otro ordenador con su contraseña y tiene todos los permisos en cumbres" b1_web
check 1.3 "✍️" "cumbres_web: nada fuera de cumbres (ni ON *.* ni otras bases)" b1_solo
check 1.4 "✍️" "root solo entra desde el propio servidor (sin root@'%')" b1_root
check_pred 1.a "ALL PRIVILEGES ON cumbres.*: ¿puede borrar la base entera?" sí "Sí: ALL en cumbres.* incluye DROP sobre ESA base. Por eso es «todo, pero solo aquí»: lo peor que puede hacer se queda en la base del club."
check_pred 1.b "¿Puede cumbres_copias crear una tabla?" no "No: solo tiene SELECT, LOCK TABLES y SHOW VIEW. Para leer y copiar, nada más."

# ═════════════ Bloque 2 · wp-config.php y la instalación ═════════════
b2_descomprimido() { [ -f "$WP/wp-config-sample.php" ] && [ -f "$WP/wp-includes/version.php" ] && [ "$(codigo "$U/license.txt")" = 200 ]; }
b2_config() {
    [ -f "$WP/wp-config.php" ] || { MSG="No hay www/cumbres/wp-config.php todavía."; return 1; }
    local u h n r
    u=$(cfg DB_USER); h=$(cfg DB_HOST); n=$(cfg DB_NAME)
    MSG="En wp-config.php: DB_NAME=$n · DB_USER=$u · DB_HOST=$h."
    [ "$u" = root ] && { TRAMPA="WordPress entra con SU usuario (cumbres_web), nunca con root."; return 1; }
    [ "$h" = localhost ] && { TRAMPA="localhost es el propio contenedor php, donde no hay ningún MariaDB: el servidor es «db»."; return 1; }
    [ "$n" = cumbres ] && [ "$u" = cumbres_web ] && [ "$h" = db ] || return 1
    r=$(docker compose exec -T admin wp db query 'SELECT 1' --skip-column-names 2>&1 | grep -v '^[[:space:]]*$' | head -2 | tr '\n' ' ')
    MSG="$MSG Al conectar: $(cut -c1-160 <<<"$r")"
    grep -q 'Access denied' <<<"$r" && TRAMPA="la contraseña de wp-config.php no es la del 1.2 (o el usuario es otro)."
    [ "$r" = "1 " ]
}
b2_sales() {
    [ -f "$WP/wp-config.php" ] || { MSG="No hay wp-config.php todavía."; return 1; }
    if grep -q "put your unique phrase here\|pon aquí tu frase aleatoria" "$WP/wp-config.php"; then
        MSG="Siguen las frases de ejemplo de wp-config-sample.php."
        TRAMPA="con las claves de ejemplo, cualquiera que las conozca puede fabricar una cookie de sesión válida."
        return 1
    fi
    local k v vistos=""
    for k in AUTH_KEY SECURE_AUTH_KEY LOGGED_IN_KEY NONCE_KEY AUTH_SALT SECURE_AUTH_SALT LOGGED_IN_SALT NONCE_SALT; do
        v=$(cfg "$k"); [ "${#v}" -ge 32 ] || { MSG="$k falta o es muy corta (${#v} caracteres)."; return 1; }
        grep -qxF -- "$v" <<<"$vistos" && { MSG="$k es igual que otra: tienen que ser las 8 distintas."; return 1; }
        vistos+="$v"$'\n'
    done
}
b2_prefijo() {
    [ -f "$WP/wp-config.php" ] || { MSG="No hay wp-config.php todavía."; return 1; }
    local p; p=$(cfg table_prefix)
    MSG="table_prefix = «$p»."
    [ -n "$p" ] && [ "$p" != wp_ ] || return 1
    if [ "$(sql "SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA='cumbres' AND TABLE_NAME='${p}options'")" != 1 ] &&
       [ "$(sql "SELECT COUNT(*) FROM information_schema.TABLES WHERE TABLE_SCHEMA='cumbres' AND TABLE_NAME='wp_options'")" = 1 ]; then
        MSG="wp-config.php dice «$p», pero las tablas de la base son wp_…"
        TRAMPA="el prefijo se cambió DESPUÉS de instalar: WordPress busca ${p}options, no la encuentra y vuelve a salir el asistente."
        return 1
    fi
}
b2_instalado() {
    instalado || { MSG="WordPress no está instalado todavía (el asistente de https://cumbres.localhost:8453)."; return 1; }
    local t h c
    t=$(wp option get blogname); h=$(wp option get home); c=$(codigo "$U/")
    MSG="Título: «$t» · dirección: $h · la portada da $c."
    [ "$h" = "https://localhost:8453" ] && TRAMPA="lo instalaste desde https://localhost:8453: WordPress se queda con ESA dirección. Tiene que ser cumbres.localhost."
    [ "$t" = "Club de Montaña Las Cumbres" ] && [ "$h" = "$U" ] && [ "$c" = 200 ]
}
b2_admin() {
    instalado || { MSG="WordPress no está instalado todavía."; return 1; }
    local n; n=$(wp user list --role=administrator --format=count)
    if wp user get admin --field=ID >/dev/null; then MSG="Hay un usuario «admin»."; TRAMPA="es el primer nombre que prueban los ataques de contraseñas: ya tienen la mitad."; return 1; fi
    MSG="Hay $n administradores (tiene que haber uno)."
    [ "$n" = 1 ]
}

bloque 2 "wp-config.php y la instalación  (www/cumbres/wp-config.php · apartados 3 y 5)"
check 2.1 "👀" "WordPress, descomprimido en www/cumbres y servido por Nginx" b2_descomprimido
check 2.2 "✍️" "wp-config.php: base cumbres, usuario cumbres_web, servidor db, y conecta" b2_config
check 2.3 "✍️" "Las 8 claves y sales, únicas (no las de ejemplo)" b2_sales
check 2.4 "✍️" "Prefijo de las tablas distinto de wp_ (y las tablas lo tienen)" b2_prefijo
check 2.5 "✍️" "Instalado: «Club de Montaña Las Cumbres» en https://cumbres.localhost:8453" b2_instalado
check 2.6 "✍️" "Un solo administrador, y no se llama admin" b2_admin
check_pred 2.a "Borras wp-config.php: ¿se pierden las entradas?" no "No: las entradas están en la base de datos. wp-config.php solo dice CÓMO llegar a ella; sin él sale el asistente, pero los datos siguen ahí."
check_pred 2.b "¿En qué tabla está el título del sitio?" options "En <prefijo>options (opción blogname): ahí van casi todos los ajustes del escritorio, también home y siteurl."

# ═════════════ Bloque 3 · Nginx y PHP para WordPress ═════════════
b3_https() { local l; l=$(docker compose exec -T cliente curl -s -o /dev/null -w '%{http_code} %{redirect_url}' http://nginx/ 2>/dev/null); [ "$l" = "301 https://nginx:8453/" ]; }
b3_enlaces() {
    instalado || { MSG="Primero, WordPress instalado (bloque 2)."; return 1; }
    local e c; e=$(wp option get permalink_structure); c=$(codigo "$U/hola-mundo/")
    MSG="Estructura: «${e:-la de por defecto, ?p=123}» · /hola-mundo/ da $c."
    [ "$e" = "/%postname%/" ] || return 1
    [ "$c" = 404 ] && TRAMPA="WordPress ya genera /hola-mundo/, pero Nginx busca ese fichero, no lo encuentra y da 404: falta mandarlo a /index.php?\$args."
    [ "$c" = 200 ]
}
mb() { php '$v=ini_get("'"$1"'");$n=(int)$v;$u=strtoupper(substr($v,-1));echo $u=="G"?$n*1024:($u=="M"?$n:intdiv($n,1048576));'; }
b3_subidas() {
    local up post c
    up=$(mb upload_max_filesize); post=$(mb post_max_size)
    docker compose exec -T cliente sh -c '[ -f /tmp/12m ] || head -c 12582912 /dev/zero > /tmp/12m' >/dev/null 2>&1
    c=$(codigo -F async-upload=@/tmp/12m "$U/wp-admin/async-upload.php")
    MSG="PHP: upload_max_filesize=${up} MB · post_max_size=${post} MB · Nginx con 12 MB da $c."
    [ "$c" = 413 ] && { TRAMPA="413 lo da Nginx: client_max_body_size en cumbres.conf (por defecto, 1 MB)."; return 1; }
    [ "${up:-0}" -ge 12 ] || { TRAMPA="PHP sigue cortando: upload_max_filesize en servidor/php/cumbres.ini (y ./bateria.sh php-ini para ver lo que vale)."; return 1; }
    [ "${post:-0}" -gt "${up:-0}" ] || { TRAMPA="post_max_size tiene que ser MAYOR que upload_max_filesize: el formulario lleva el fichero y más campos."; return 1; }
}
b3_xmlrpc() { local c; c=$(codigo -X POST -d '<methodCall><methodName>system.listMethods</methodName></methodCall>' "$U/xmlrpc.php"); MSG="xmlrpc.php da $c."; [ "$c" = 403 ]; }
b3_uploads() {
    [ -f "$WP/index.php" ] || return 1
    mkdir -p "$WP/wp-content/uploads" 2>/dev/null
    echo '<?php echo "SE-EJECUTA";' > "$WP/wp-content/uploads/prueba-b7.php" 2>/dev/null || { MSG="No puedo escribir en wp-content/uploads."; return 1; }
    local r c; r=$(web "$U/wp-content/uploads/prueba-b7.php"); c=$(codigo "$U/wp-content/uploads/prueba-b7.php")
    rm -f "$WP/wp-content/uploads/prueba-b7.php"
    MSG="Un .php dentro de uploads da $c."
    if grep -q SE-EJECUTA <<<"$r"; then
        MSG="$MSG ¡Y se EJECUTA!"
        grep -v '^[[:space:]]*#' servidor/nginx/cumbres.conf | grep -q 'uploads' && TRAMPA="la regla de uploads va DESPUÉS de location ~ \\.php\$: Nginx usa la primera expresión regular que encaja. Ponla antes."
        return 1
    fi
}
b3_ficheros() {
    local a b c
    echo 'DB_PASS=ESTO-NO-SE-VE' > "$WP/.env" 2>/dev/null
    a=$(codigo "$U/wp-config.php"); b=$(codigo "$U/readme.html"); c=$(web "$U/.env")
    rm -f "$WP/.env"
    MSG="wp-config.php da $a · readme.html da $b · un .env de prueba $(grep -q ESTO-NO-SE-VE <<<"$c" && echo 'SE VE' || echo 'no se ve')."
    [ "$a" = 200 ] && TRAMPA="un 200 vacío no basta: si un día PHP falla, Nginx serviría el fichero tal cual, con las claves. deny all."
    case "$a" in 403|404) ;; *) return 1;; esac
    case "$b" in 403|404) ;; *) return 1;; esac
    ! grep -q ESTO-NO-SE-VE <<<"$c"
}
b3_powered() { local h; h=$(web -D - -o /dev/null "$U/"); MSG="La portada responde con: $(grep -i '^x-powered-by' <<<"$h" | head -1 | tr -d '\r')"; ! grep -qi '^x-powered-by: *php' <<<"$h"; }

bloque 3 "Nginx y PHP para WordPress  (servidor/nginx/cumbres.conf y servidor/php/cumbres.ini · apartados 4, 7, 8 y 11)"
check 3.1 "👀" "Por HTTP, todo a HTTPS (301)" b3_https
check 3.2 "✍️" "Enlaces permanentes con el nombre de la entrada: /hola-mundo/ da 200" b3_enlaces
check 3.3 "✍️" "Fotos de 12 MB: Nginx y PHP de acuerdo" b3_subidas
check 3.4 "✍️" "xmlrpc.php cerrado (403)" b3_xmlrpc
check 3.5 "✍️" "Un .php en uploads no se ejecuta" b3_uploads
check 3.6 "✍️" "wp-config.php, readme.html y los ficheros ocultos, cerrados" b3_ficheros
check 3.7 "✍️" "PHP no anuncia su versión (sin X-Powered-By)" b3_powered

# ═════════════ Bloque 4 · Usuarios, perfiles y ajustes ═════════════
rol() { wp user get "$1" --field=roles; }
b4_usuarios() {
    instalado || { MSG="Primero, WordPress instalado (bloque 2)."; return 1; }
    local s g o; s=$(rol secretaria); g=$(rol guia); o=$(rol socio)
    MSG="secretaria: ${s:-no existe} · guia: ${g:-no existe} · socio: ${o:-no existe}."
    [ "$s" = editor ] && [ "$g" = author ] && [ "$o" = contributor ]
}
b4_registro() {
    instalado || return 1
    local r d; r=$(wp option get users_can_register); d=$(wp option get default_role)
    MSG="Registro abierto: $([ "$r" = 1 ] && echo sí || echo no) · perfil por defecto: $d."
    [ "$r" = 1 ] && [ "$d" != subscriber ] && TRAMPA="registro abierto y perfil «$d»: cualquiera de internet se da de alta con ese perfil."
    [ "$r" != 1 ] && [ "$d" = subscriber ]
}
b4_hora() { instalado || return 1; local z; z=$(wp option get timezone_string); MSG="Zona horaria: «${z:-$(wp option get gmt_offset) (desfase fijo)}»."; [ "$z" = Europe/Madrid ]; }
b4_editor() {
    [ -f "$WP/wp-config.php" ] || return 1
    local d m; d=$(cfg DISALLOW_FILE_EDIT); m=$(stat -c %a "$WP/wp-config.php")
    MSG="DISALLOW_FILE_EDIT = ${d:-no está} · permisos de wp-config.php: $m."
    [ "$d" = 1 ] || return 1
    [ $(( 8#$m & 8#007 )) = 0 ] || { TRAMPA="«otros» pueden leer wp-config.php (con su contraseña): 640."; return 1; }
}

bloque 4 "Usuarios, perfiles y ajustes  (en el escritorio · apartados 9 y 10)"
check 4.1 "✍️" "secretaria (editor), guia (autor) y socio (colaborador)" b4_usuarios
check 4.2 "✍️" "Nadie se registra solo, y el perfil por defecto es suscriptor" b4_registro
check 4.3 "✍️" "Zona horaria Europe/Madrid (con la ciudad, no un desfase)" b4_hora
check 4.4 "✍️" "Sin editor de ficheros en el escritorio y wp-config.php en 640" b4_editor
check_pred 4.a "¿Publica «guia» (autor) sin revisión?" sí "Sí: un autor publica (y borra) SUS entradas. Lo que no puede es tocar las de otros."
check_pred 4.b "¿Publica «socio» (colaborador)?" no "No: un colaborador escribe y manda a revisión; publica un editor o un administrador."
check_pred 4.c "¿Instala plugins «secretaria» (editora)?" no "No: el editor manda en el CONTENIDO (todas las entradas y páginas). Plugins, temas y usuarios, solo el administrador."

# ═════════════ Bloque 5 · Otro CMS: la wiki de rutas con DokuWiki ═════════════
b5_sitio() {
    [ -f servidor/nginx/rutas.conf ] || { MSG="No hay servidor/nginx/rutas.conf todavía."; return 1; }
    local r; r=$(web "$W/doku.php")
    grep -qi 'dokuwiki' <<<"$r" && return 0
    MSG="https://rutas.localhost:8453/doku.php no da DokuWiki."
    grep -qi 'wordpress\|wp-' <<<"$r" && TRAMPA="sale la web del club: el server_name no es rutas.localhost y Nginx usa el sitio por defecto (cumbres)."
    return 1
}
b5_cerrado() {
    [ -f servidor/nginx/rutas.conf ] || return 1
    local a b; a=$(codigo "$W/data/pages/wiki/dokuwiki.txt"); b=$(codigo "$W/conf/dokuwiki.php")
    MSG="data/pages/… da $a · conf/dokuwiki.php da $b."
    case "$a" in 403|404) ;; *) TRAMPA="data/ tiene las páginas (y, en data/attic, todas sus versiones): por la web, nunca."; return 1;; esac
    case "$b" in 403|404) ;; *) return 1;; esac
    [ "$(codigo "$W/conf/users.auth.php")" != 200 ]
}
b5_instalada() {
    [ -f "$DW/conf/local.php" ] || { MSG="DokuWiki no está instalada (no hay www/rutas/conf/local.php)."; return 1; }
    [ ! -e "$DW/install.php" ] || { MSG="Instalada, pero install.php sigue ahí."; TRAMPA="install.php permite volver a instalar: alguien podría crearse su propio superusuario. Bórralo."; return 1; }
    local t; t=$(sed -n "s/^\$conf\['title'\] *= *'\(.*\)';/\1/p" "$DW/conf/local.php")
    MSG="Título de la wiki: «$t»."
    [ "$t" = "Rutas de Las Cumbres" ]
}
b5_acl() {
    [ -f "$DW/conf/acl.auth.php" ] || { MSG="No hay conf/acl.auth.php: ¿marcaste «Habilitar ACL» al instalar?"; return 1; }
    local todos user
    todos=$(awk '$1=="*" && $2=="@ALL" {print $3}' "$DW/conf/acl.auth.php" | tail -1)
    user=$(awk '$1=="*" && $2=="@user" {print $3}' "$DW/conf/acl.auth.php" | tail -1)
    MSG="Todos (@ALL): ${todos:-nada} · registrados (@user): ${user:-nada}  (1 = leer · 8 = subir ficheros · 16 = borrar)."
    [ "$todos" = 8 ] && TRAMPA="wiki abierta: cualquiera de internet puede cambiar las rutas."
    [ "$todos" = 1 ] && [ "${user:-0}" -ge 8 ]
}
b5_pagina() {
    local f="$DW/data/pages/rutas/pico-del-aguila.txt"
    [ -f "$f" ] || { MSG="No existe la página rutas:pico-del-aguila (data/pages/rutas/pico-del-aguila.txt)."; [ -f "$DW/data/pages/pico-del-aguila.txt" ] && TRAMPA="la has creado fuera del espacio de nombres: es rutas:pico-del-aguila (con «rutas:» delante)."; return 1; }
    grep -qE '^====== *Pico del Águila *======' "$f" || { MSG="Existe, pero sin el título ====== Pico del Águila ====== (seis = a cada lado)."; return 1; }
    web "$W/doku.php?id=rutas:pico-del-aguila" | grep -q 'Pico del Águila'
}

bloque 5 "Otro CMS: la wiki de rutas con DokuWiki  (servidor/nginx/rutas.conf · apartado 12)"
check 5.1 "✍️" "rutas.conf: https://rutas.localhost:8453 da DokuWiki" b5_sitio
check 5.2 "✍️" "data/ y conf/ no se sirven por la web" b5_cerrado
check 5.3 "✍️" "Instalada como «Rutas de Las Cumbres» y sin install.php" b5_instalada
check 5.4 "✍️" "Wiki pública: leen todos, escriben solo los registrados" b5_acl
check 5.5 "✍️" "La página rutas:pico-del-aguila, con su título" b5_pagina

# ═════════════ Bloque 6 · Integrador: el club, listo para abrir ═════════════
b6_contenido() {
    instalado || { MSG="Primero, WordPress instalado (bloque 2)."; return 1; }
    local n p; n=$(wp post list --post_type=post --post_status=publish --category_name=salidas --format=count)
    p=$(wp post list --post_type=page --post_status=publish --title="Quiénes somos" --format=count)
    MSG="Entradas publicadas en «Salidas»: ${n:-0} · página «Quiénes somos»: $([ "${p:-0}" -ge 1 ] && echo sí || echo no)."
    [ "${n:-0}" -ge 3 ] && [ "${p:-0}" -ge 1 ] || return 1
    [ "$(codigo "$U/category/salidas/")" = 200 ] || { MSG="$MSG Pero /category/salidas/ no da 200."; return 1; }
}
b6_foto() {
    instalado || return 1
    local f=""; f=$(find "$WP/wp-content/uploads" -type f \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) -size +2M 2>/dev/null | grep -vE -- '-[0-9]+x[0-9]+\.' | head -1)
    [ -n "$f" ] || { MSG="No hay ninguna foto de más de 2 MB en la biblioteca de medios."; return 1; }
    local url c; url="$U/${f#"$WP"/}"; c=$(codigo "$url")
    MSG="$(basename "$f") ($(du -h "$f" | cut -f1)) da $c por la web."
    [ "$c" = 200 ]
}
b6_carga() {
    instalado || return 1
    local r f n; r=$(docker compose exec -T cliente ab -q -n 100 -c 10 "$U/" 2>&1)
    f=$(sed -n 's/^Failed requests: *//p' <<<"$r"); n=$(sed -n 's/^Non-2xx responses: *//p' <<<"$r")
    MSG="100 peticiones a la portada: fallos ${f:-?} · respuestas que no son 200: ${n:-0} · $(sed -n 's/^Requests per second: *\([0-9.]*\).*/\1 por segundo/p' <<<"$r")."
    [ "$f" = 0 ] && [ -z "$n" ]
}

bloque 6 "Integrador: el club, listo para abrir"
check 6.1 "✍️" "Categoría «Salidas» con 3 entradas publicadas y la página «Quiénes somos»" b6_contenido
check 6.2 "✍️" "Una foto de más de 2 MB subida, y se ve por HTTPS" b6_foto
check 6.3 "✍️" "La portada aguanta 100 peticiones (10 a la vez) sin un fallo" b6_carga
cierre_bloque

echo
if [ -n "$SOLO" ]; then
    echo "${N}Bloque $SOLO: $ok de $total${X}"
else
    echo "${N}Resultado: $ok de $total${X}  ${G}(los 👀 son ejemplos ya resueltos)${X}"
    [ "$ok" -lt "$total" ] && echo "${G}Para ver un bloque con más detalle: ./bateria.sh comprobar N · Pistas: «🆘 ¿Atascado?» en la página de la batería.${X}"
fi
[ "$ok" -eq "$total" ]
