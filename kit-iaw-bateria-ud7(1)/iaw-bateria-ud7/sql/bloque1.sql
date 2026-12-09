-- Batería UD7 · bloque 1 · El usuario de la base de datos del club (apartado 2 de la UD7)
-- La base «cumbres» ya existe (la crea MariaDB al arrancar: 👀 1.1). Aquí van sus usuarios.
-- Se aplica con:  ./bateria.sh sql   (como root, dentro del servidor de MariaDB). Lo puedes aplicar las veces que quieras:
-- por eso todo lleva IF NOT EXISTS / IF EXISTS.

-- 👀 Ejemplo resuelto: un usuario para las copias de seguridad, que solo LEE la base del club.
--    '%' = puede entrar desde otro ordenador de la red (aquí, desde cualquier contenedor).
CREATE USER IF NOT EXISTS 'cumbres_copias'@'%' IDENTIFIED BY 'Copias-Cumbres-2026';
GRANT SELECT, LOCK TABLES, SHOW VIEW ON cumbres.* TO 'cumbres_copias'@'%';

-- ✍️ 1.2 · El usuario de WordPress: cumbres_web, con la contraseña Web-Cumbres-2026, que entra desde el contenedor «php»
--          (otro ordenador), con TODOS los permisos pero SOLO en la base cumbres: WordPress crea y cambia sus propias
--          tablas al instalarse y al actualizarse.

CREATE USER IF NOT EXISTS 'cumbres_web'@'%' IDENTIFIED BY 'Web-Cumbres-2026';
GRANT ALL PRIVILEGES ON cumbres.* TO 'cumbres_web'@'%';


-- ✍️ 1.4 · root solo desde el propio servidor de MariaDB: la imagen oficial crea también 'root'@'%' (root desde
--          cualquier ordenador de la red). Bórralo. (El comprobador entra como root DENTRO de «db»: sigue funcionando.)
DROP USER IF EXISTS 'root'@'%';
