# Batería UD7 · El Club de Montaña Las Cumbres (WordPress + DokuWiki)

Batería **opcional** de la UD7 de IAW: no se entrega y no cuenta para la nota. Las explicaciones y las pistas están en la
página de la batería, en la web de la asignatura («🏋️ Practicar»).

## Antes de empezar

Solo necesitas **Docker** (el de la práctica 1). En tu ordenador no se instala nada más. Todo se hace con `./bateria.sh`:

```bash
unzip kit-iaw-bateria-ud7.zip
cd iaw-bateria-ud7
./bateria.sh arrancar        # la primera vez tarda: descarga y construye las imágenes (las de la UD7, si ya las tienes, no)
./bateria.sh comprobar       # al principio, solo los ejemplos 👀 en verde: 3 de 36
code .
```

| Orden | Para qué |
|---|---|
| `./bateria.sh arrancar` | Levanta la web: https://cumbres.localhost:8453 (certificado de prueba: acepta el aviso) |
| `./bateria.sh comprobar` | Comprueba todos los bloques |
| `./bateria.sh comprobar 3` | Solo el bloque 3, con un 💡 en cada ejercicio y el porqué de cada predicción |
| `./bateria.sh sql` | Aplica `sql/bloque1.sql` como root, dentro del servidor de base de datos |
| `./bateria.sh mariadb` | La consola de MariaDB como root, para mirar (`EXIT;` para salir) |
| `./bateria.sh wp …` | Una orden de wp-cli: `./bateria.sh wp user list`, `./bateria.sh wp option get home`… |
| `./bateria.sh recargar` | Aplica tus cambios de `servidor/`: `nginx -t`, recarga Nginx y reinicia PHP (`comprobar` ya lo hace solo) |
| `./bateria.sh php-ini` | Lo que vale ahora en PHP: `upload_max_filesize`, `post_max_size` y `expose_php` |
| `./bateria.sh logs` | Las últimas líneas de los logs de error de Nginx |
| `./bateria.sh parar` | Lo apaga todo (la base de datos y tus ficheros se conservan) |
| `./bateria.sh desde-cero` | WordPress, DokuWiki y la base como al principio (tus `.conf`, `.ini` y `.sql` no se tocan) |

## Qué tocas tú

| Bloque | Dónde |
|---|---|
| 1 · La base de datos y su usuario | `sql/bloque1.sql` y `predicciones.txt` |
| 2 · `wp-config.php` y la instalación | `www/cumbres/wp-config.php` y el asistente, en el navegador |
| 3 · Nginx y PHP para WordPress | `servidor/nginx/cumbres.conf` y `servidor/php/cumbres.ini` |
| 4 · Usuarios, perfiles y ajustes | El escritorio de WordPress y `predicciones.txt` |
| 5 · La wiki de rutas con DokuWiki | `servidor/nginx/rutas.conf` (desde `rutas.conf.plantilla`) y el instalador de DokuWiki |
| 6 · Integrador: el club, listo para abrir | El escritorio de WordPress |
| ✍️ | `respuestas.md` |

Haz los bloques en orden: el 2 necesita el usuario del 1, y del 3 en adelante necesitan WordPress instalado.
