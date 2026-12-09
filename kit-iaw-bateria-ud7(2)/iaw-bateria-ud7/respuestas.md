# Explícalo con tus palabras

Cuando tengas el comprobador en verde, contesta aquí sin mirar los apuntes (2–4 líneas cada una).
Es lo que te preguntarán en la defensa de la práctica.

1. ¿Por qué WordPress entra en MariaDB con su propio usuario y no con `root`? ¿Qué podría pasar si `cumbres_web` tuviera
   `ON *.*`?

2. ¿Qué guarda `wp-config.php` y qué guarda la base de datos? Si mañana cambias la contraseña de `cumbres_web`, ¿qué dos
   sitios tienes que tocar?

3. Explica por qué `/pico-del-aguila/` da 404 sin la línea `try_files … /index.php?$args` y 200 con ella. ¿Qué fichero
   existe de verdad en el disco?

4. Subes una foto de 14 MB y falla. ¿Cómo sabes si ha sido Nginx o PHP? ¿Qué tres valores tienen que estar de acuerdo?

5. ¿En qué se diferencia DokuWiki de WordPress por dentro? ¿Por qué hay que cerrar `data/` y `conf/` en Nginx y en
   WordPress no hay una carpeta así?
