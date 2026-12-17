# Proyecto

Nombres:
Jhon Esteban Acosta Gutierrez 25183888
Andres Mauricio Lopez Garcia 2418048
Joan Nicolás Cárdenas Bastidas 2540684
Jonathan David Borrero Viveros  2520360

**Presentación final:** [`presentacion_final.pptx`](presentacion_final.pptx) (en la raíz del repositorio).

## Inicio rápido: correr el proyecto

### Requisitos

- Docker Desktop abierto (incluye `docker compose`).
- Git, para clonar el repositorio.
- Los puertos `5432` (PostgreSQL), `3000` (API y GUI) y `5050` (pgAdmin) libres.

### 1. Clonar y levantar la base de datos

```bash
git clone https://github.com/jonicardenas/postgres.git
cd postgres
cp .env.example .env            # opcional: sin .env se usan los valores por defecto (usuario/clave/base: curso)
docker compose up -d postgres
docker compose ps               # esperar a que postgres aparezca como "healthy"
```

### 2. Datos semilla (se importan solos)

La primera vez que se levanta `postgres` con la carpeta `data/` vacía, Docker ejecuta en orden todos los scripts de `init/`, así que **no hay que importar nada a mano**:

| Orden | Script | Qué carga |
|---|---|---|
| 1 | `init/01_esquema.sql` | Esquema `biblioteca` (6 tablas normalizadas) y vistas de verificación |
| 2 | `init/02_carga_libros.sql` | Libros y ejemplares desde `scripts/datos/` (CSV semilla) |
| 3 | `init/03_carga_lectores.sql` | Lectores desde CSV, con contraseñas en bcrypt |
| 4 | `init/04_datos_prueba.sql` | Préstamos y devoluciones históricos (incluye lectores en mora) |
| 5 | `init/05_programacion.sql` | Funciones, procedimientos y triggers (Hito 4) |
| 6 | `init/06_vistas_reportes.sql` | Vistas de los 4 reportes |
| 7 | `init/07_roles.sql` | Roles `biblio_*`, permisos y cuentas de prueba (Hito 5) |

Para comprobar que la carga quedó bien:

```bash
docker compose logs postgres    # si algún script falla, el error aparece aquí
docker compose exec postgres psql -U curso -d curso -c "SELECT count(*) AS libros FROM biblioteca.libro;"
```

Para **reiniciar la base desde cero** (por ejemplo, después de cambiar algo en `init/`) hay que borrar los datos y volver a levantar; los scripts de `init/` se vuelven a ejecutar:

```bash
docker compose down
rm -rf data/pgdata              # PowerShell: Remove-Item -Recurse -Force data\pgdata
docker compose up -d postgres
```

Si la base ya existía y solo se quieren recargar los roles y las cuentas de prueba:

```bash
docker compose exec postgres psql -U curso -d curso -f /scripts/roles.sql
```

### 3. Levantar la API y la interfaz web

```bash
docker compose up -d node       # instala dependencias (npm install) y arranca la API
docker compose logs -f node     # esperar el mensaje "API en http://localhost:3000" (Ctrl+C para salir del log)
```

- **Interfaz web (GUI):** http://localhost:3000/
- **Documentación de la API (OpenAPI / Scalar):** http://localhost:3000/docs
- **pgAdmin (opcional):** `docker compose up -d pgadmin` y abrir http://localhost:5050 (contraseña del servidor: `curso`)

### 4. Perfiles para entrar y probar

| Perfil | Correo | Contraseña | Qué puedes probar |
| --- | --- | --- | --- |
| Bibliotecario | bibliotecario@biblioteca.edu.co | biblioteca2026 | Catálogo (Estantería/Tabla, CRUD y baja), Lectores (Maestro-Detalle, CRUD y baja) y Mostrador de Préstamos/Devoluciones |
| Lector (activo) | valentina.lopez@correo-ejemplo.edu.co | 1000000003 | Catálogo (consulta y ficha) y Mi bitácora de préstamos |
| Lector (en mora) | mariana.gomez@correo-ejemplo.edu.co | 1000000001 | Igual que lector, con préstamos vencidos/en mora visibles en su historial |
| Auditor | auditor@biblioteca.edu.co | biblioteca2026 | Dossier con los 4 reportes (top-libros, lectores-que-mas-leen, morosos, avisos-mora) |
| Administrador | admin@biblioteca.edu.co | biblioteca2026 | Directorio de cuentas, creación de cuentas de bibliotecario/lector y cambio de estado (activo, inactivo, suspendido) |

### 5. Apagar

```bash
docker compose down             # detiene los contenedores; los datos se conservan en data/
```

## Qué hay en el repositorio

```
presentacion_final.pptx         presentación final del proyecto
docker-compose.yml              PostgreSQL 16, pgAdmin y Node.js 26
.env.example                    variables de entorno (se puede copiar a .env, pero no es obligatorio)
init/01_esquema.sql             esquema `biblioteca` normalizado (3FN / FNBC) y vistas de verificación
init/02_carga_libros.sql        carga inicial de libros y ejemplares
init/03_carga_lectores.sql      carga inicial de lectores (hashes bcrypt)
init/04_datos_prueba.sql        carga de préstamos y devoluciones históricos
init/05_programacion.sql        funciones, procedimientos y triggers del esquema `biblioteca` (Hito 4)
init/06_vistas_reportes.sql     vistas de los 4 reportes del proyecto
init/07_roles.sql               creación y permisos de los 6 roles `biblio_*` (Hito 5)
scripts/carga-libros.sql        carga y validación de libros y ejemplares
scripts/carga-lectores.sql      carga y validación de lectores
scripts/datos-prueba.sql        31 préstamos y 14 devoluciones de prueba (S16 / S20)
scripts/reportes.sql            los 4 reportes del proyecto sobre `biblioteca` (S16 / S20)
scripts/vistas-reportes.sql     definición de las 4 vistas de reportes para `biblio_auditor` (S25)
scripts/normalizacion.sql       migración y verificación del esquema para el Hito 3 (S20)
scripts/programacion.sql        funciones, procedimientos y triggers para el Hito 4 (S22)
scripts/pruebas-programacion.sql batería de pruebas de procedimientos y triggers (S22)
scripts/S25-salas.sql           esquema `salas` del laboratorio S25 Parte A
scripts/S25-roles.sql           roles y permisos `s25_*` de S25 Parte A (A1–A3)
scripts/S25-pruebas.sql         batería completa de pruebas S25 Parte A (A4)
scripts/roles.sql               roles `biblio_*`, funciones controladas y permisos del Hito 5 (S25/S26)
scripts/matriz-permisos.md      matriz de permisos por rol y objeto de `biblioteca` (S25 Parte B)
scripts/pruebas-permisos.sql    batería automatizada de 39 pruebas de permisos en `biblioteca` (S25 Parte B)
scripts/datos/                  CSV semilla, CSV con errores y nuestros CSV propios
node/proyecto/                  scripts Node.js de S24 y S25 (montados en `/usr/src/s25` del contenedor `node`)
S20/documento_s20.md            documento de normalización del Hito 3 (antes y después)
s22/documento_s22Hito4.md       documento de selección y diseño de procedimientos y triggers (Hito 4)
S25/S25-respuestas.md           respuestas de S25 Parte A (A4–A6) y resumen del Hito 5
assets/                         evidencias y salidas de verificación de los reportes y del Hito 4
api/                            API REST del proyecto (Hito 5 / S26) montada en `/usr/src/app` con OpenAPI y `pruebas.http`
```

## Cómo levantar el contenedor

Hay que tener Docker Desktop abierto y correr los comandos desde la raíz del repositorio.

```bash
cp .env.example .env            # opcional
docker compose up -d postgres   # primera vez: crea la base y ejecuta init/01 a init/07 en orden
docker compose ps               # esperar a que postgres esté "healthy"
docker compose logs postgres    # si el esquema tuviera un error, se ve aquí
docker compose exec postgres psql -U curso -d curso -c '\dt biblioteca.*'
```

El último comando debe listar las tablas `rol`, `usuario`, `libro`, `ejemplares`, `prestamo` y `devolucion`.
Si se quiere usar pgAdmin: `docker compose up -d pgadmin` y abrir http://localhost:5050.

Lo que hay en `init/` solo se ejecuta cuando la carpeta `data/` está vacía, así que cada vez que cambiemos `01_esquema.sql` toca borrar los datos y volver a levantar:

```bash
docker compose down
rm -rf data/pgdata          # PowerShell: Remove-Item -Recurse -Force data\pgdata
docker compose up -d postgres
```

## Cómo probar las cargas

Corrimos los scripts en este orden. Cada uno muestra cuántas filas se cargaron, cuántas se rechazaron, el conteo por motivo y el detalle de cada fila rechazada:

```bash
# 1. libros limpio (32 cargadas)
docker compose exec postgres psql -U curso -d curso -f /scripts/carga-libros.sql
# 2. libros con errores (0 cargadas, 8 rechazadas)
docker compose exec postgres psql -U curso -d curso \
  -v archivo=/scripts/datos/libros_semilla_con_errores.csv -f /scripts/carga-libros.sql
# 3. lectores limpio (20 cargados)
docker compose exec postgres psql -U curso -d curso -f /scripts/carga-lectores.sql
# 4. lectores con errores (0 cargados, 6 rechazados)
docker compose exec postgres psql -U curso -d curso \
  -v archivo=/scripts/datos/lectores_semilla_con_errores.csv -f /scripts/carga-lectores.sql
# 5. CSV propios (5 válidas y 3 rechazadas en cada uno)
docker compose exec postgres psql -U curso -d curso \
  -v archivo=/scripts/datos/libros_propio.txt -f /scripts/carga-libros.sql
docker compose exec postgres psql -U curso -d curso \
  -v archivo=/scripts/datos/lectores_propio.txt -f /scripts/carga-lectores.sql
# Bitácora de rechazos
docker compose exec postgres psql -U curso -d curso \
  -c 'SELECT archivo, linea, motivo, contenido FROM carga_libros.rechazo_carga ORDER BY fecha_rechazo, linea'
```

La bitácora de lectores se consulta de la misma forma en
`carga_lectores.rechazo_carga`.

Los `\` al final de línea son de bash. En PowerShell hay que escribir cada comando en una sola línea (o usar el acento grave `` ` `` en lugar de `\`).

Si se repite una carga, los registros existentes no se duplican: los libros se rechazan por «isbn ya existe en el catálogo» y los lectores por «documento ya existe». Comprobamos este comportamiento repitiendo la carga de `lectores_semilla.csv`: en la primera ejecución se insertaron 20 lectores y no hubo rechazos; en la segunda se insertaron 0 y se rechazaron los 20 registros por documento ya existente.

Los CSV de lectores no traen contraseña. Como el esquema la exige, el script usa el documento como clave inicial y guarda solo el hash bcrypt que genera `pgcrypto` (`crypt(documento, gen_salt('bf'))`), así que la clave nunca queda en texto plano.

## Mapeo CSV → esquema

Cada script lee el archivo completo como texto en tablas de staging y ahí marca cada fila con un motivo de rechazo usando un `UPDATE … SET motivo = CASE …` (gana la primera regla que falla). Las cargas crean sus propios esquemas (`carga_lectores` y `carga_libros`) dentro de los scripts, como en el demo, para que sus tablas de paso y `rechazo_carga` no aparezcan en `public` ni en `biblioteca`. Antes de cada ejecución vacían y reutilizan las tablas de staging. Después pasan a las tablas finales de `biblioteca` las filas sin motivo con un `INSERT … SELECT`. Todo va dentro de un `BEGIN … COMMIT`. A todos los campos se les aplica `trim()`.

### Libros (`isbn,titulo,autor,categoria,anio_publicacion,ejemplares_disponibles`)

| Columna del CSV | Tabla.columna destino | Transformación | Regla de validación (motivo) |
|---|---|---|---|
| (línea completa) | — | — | exactamente 6 campos (`tiene N columnas, se esperaban 6`) |
| `isbn` | `libro.isbn` | — | no vacío (`isbn vacío`); 13 dígitos (`isbn no tiene 13 dígitos`); no existe en el catálogo (`isbn ya existe en el catálogo`); no repetido antes en el archivo (`isbn repetido en el archivo`) |
| `titulo` | `libro.titulo` | — | no vacío (`título vacío`); ≤ 200 (`título supera 200 caracteres`) |
| `autor` | `libro.autor` | — | no vacío (`autor vacío`); ≤ 150 (`autor supera 150 caracteres`) |
| `categoria` | `libro.categoria` | — | no vacía (`categoría vacía`); ≤ 100 (`categoría supera 100 caracteres`) |
| `anio_publicacion` | `libro.anio_publicacion` | `::integer` | 1–4 dígitos (`año no numérico`); entre 1400 y 2100, igual que `ck_libro_anio` (`año fuera de rango`) |
| `ejemplares_disponibles` | `libro.ejemplares_disponibles` | `::integer` | no negativo (`ejemplares negativo`); solo dígitos (`ejemplares no numérico`); ≤ 9 dígitos (`ejemplares demasiado grande`) |

Cada libro válido también crea en `ejemplares` una fila por cada unidad indicada
en `ejemplares_disponibles`, asociada mediante `FK_id_libro` y con estado inicial
`disponible`. Las filas rechazadas no crean libros ni ejemplares.

### Lectores (`documento,nombres,apellidos,correo,telefono`)

| Columna del CSV | Tabla.columna destino | Transformación | Regla de validación (motivo) |
|---|---|---|---|
| (línea completa) | — | — | exactamente 5 campos (`tiene N columnas, se esperaban 5`) |
| `documento` | `usuario.documento` | — | no vacío (`documento vacío`); 6–15 dígitos (`documento no numérico o de longitud inválida`); no existe (`documento ya existe`); no repetido en el archivo (`documento repetido en el archivo`) |
| `nombres` | `usuario.nombres` | — | no vacío (`nombres vacío`); ≤ 100 (`nombres supera 100 caracteres`) |
| `apellidos` | `usuario.apellidos` | — | no vacío (`apellidos vacío`); ≤ 100 (`apellidos supera 100 caracteres`) |
| `correo` | `usuario.correo` | `lower()` | no vacío (`correo vacío`); ≤ 150 (`correo supera 150 caracteres`); formato `a@b.c` (`correo mal formado`); no existe, sin distinguir mayúsculas (`correo ya registrado por otro lector`); no repetido en el archivo (`correo repetido en el archivo`) |
| `telefono` | `usuario.telefono` | vacío → `NULL` | si viene, 7–15 dígitos (`teléfono no numérico o de longitud inválida`) |
| (no viene en el CSV) | `usuario.FK_id_rol` | rol `lector` | — |
| (no viene en el CSV) | `usuario.contrasena` | `crypt(documento, gen_salt('bf'))` | — |

## Criterios por tipo de error

El criterio que seguimos fue el mismo para todos los casos. Corregimos solo lo que es mecánico y no cambia el significado del dato (quitar espacios con `trim` y pasar el correo a minúsculas). Todo lo demás se rechaza y queda en la bitácora, porque el dato falta o no hay forma de saber cuál era el valor correcto. Tampoco actualizamos registros que ya existen: un duplicado se rechaza para no cambiar el inventario ni los datos de un lector sin que nadie lo haya pedido.

| # | Archivo, línea | Problema | Decisión | Motivo registrado | Por qué |
|---|---|---|---|---|---|
| 1 | libros, 2 | ISBN que ya está en el catálogo | Rechazar | isbn ya existe en el catálogo | Sumar ejemplares sin confirmación alteraría el inventario; permite repetir la carga sin duplicar |
| 2 | libros, 3 | Título vacío | Rechazar | título vacío | No se puede inventar |
| 3 | libros, 4 | Texto «dos» donde van los ejemplares disponibles | Rechazar | ejemplares no numérico | No se puede interpretar como una cantidad numérica |
| 4 | libros, 5 | Año en números romanos (MCMXLIX) | Rechazar | año no numérico | Convertirlo sería adivinar |
| 5 | libros, 6 | 7 columnas en vez de 6 | Rechazar | tiene 7 columnas, se esperaban 6 | No se sabe qué campo sobra |
| 6 | libros, 7 | Autor vacío | Rechazar | autor vacío | Obligatorio en el esquema |
| 7 | libros, 8 | ISBN vacío | Rechazar | isbn vacío | Es la clave natural del libro |
| 8 | libros, 9 | Ejemplares negativos | Rechazar | ejemplares negativo | No se corrige el signo |
| 9 | lectores, 2 | Documento ya registrado | Rechazar | documento ya existe | Es el identificador único de la persona |
| 10 | lectores, 3 | Correo vacío | Rechazar | correo vacío | Obligatorio y único |
| 11 | lectores, 4 | Correo sin `@` | Rechazar | correo mal formado | No se puede adivinar el correo real |
| 12 | lectores, 5 | Teléfono «tres-cero-cero» | Rechazar | teléfono no numérico o de longitud inválida | Aunque el teléfono es opcional, un valor inválido no se borra en silencio |
| 13 | lectores, 6 | Documento vacío | Rechazar | documento vacío | Obligatorio y único |
| 14 | lectores, 7 | Nombres vacío | Rechazar | nombres vacío | Obligatorio |
| extra | cualquiera | Espacios sobrantes; correo en mayúsculas | Corregir | — | Cambio mecánico (`trim`, `lower`) |
| extra | libros propio, 9 | ISBN con guiones (`978-958-…`) | Rechazar | isbn no tiene 13 dígitos | Se podría normalizar, pero el grupo decidió exigir el formato exacto para ser consistente |

## CSV propios

Armamos `scripts/datos/libros_propio.txt` y `scripts/datos/lectores_propio.txt`. Cada uno tiene 5 filas válidas que no están en la semilla y 3 filas con errores que no aparecen en los archivos del curso:

| Archivo | Línea | Error nuevo | Motivo registrado |
|---|---|---|---|
| libros | 7 | El mismo ISBN dos veces en el archivo | isbn repetido en el archivo |
| libros | 8 | Año en el futuro (2150) | año fuera de rango |
| libros | 9 | ISBN con guiones | isbn no tiene 13 dígitos |
| lectores | 7 | Mismo documento dos veces en el archivo | documento repetido en el archivo |
| lectores | 8 | Mismo correo con otras mayúsculas (`CARLOS.PEREZ@EMAIL.COM`) | correo repetido en el archivo |
| lectores | 9 | Documento con una letra (`70A7070707`) | documento no numérico o de longitud inválida |

## Salidas de psql de las cargas

Salidas de `psql` de las cargas, corridas sobre una base recién creada y en el orden de arriba. Para no alargar el informe dejamos solo el resumen `cargadas | rechazadas` y las filas rechazadas con su motivo; el resto de la salida son los conteos de `COPY`, `UPDATE` e `INSERT`.

### Carga 1: libros_semilla.csv (limpio)

```
 cargadas | rechazadas
----------+------------
       32 |          0
(1 row)
```

### Carga 2: libros_semilla_con_errores.csv

```
 cargadas | rechazadas
----------+------------
        0 |          8
(1 row)
 linea |              motivo              |                                          contenido
-------+----------------------------------+---------------------------------------------------------------------------------------------
     2 | isbn ya existe en el catálogo    | 9780000000001,Cien años de soledad (edición duplicada),Gabriel García Márquez,Novela,1967,2
     3 | título vacío                     | 9780000000033,,Julio Cortázar,Novela,1963,3
     4 | ejemplares no numérico | 9780000000034,Relato sin ejemplares numéricos,Autor de Prueba,Novela,2003,dos
     5 | año no numérico                  | 9780000000035,Relato con año inválido,Autor de Prueba,Novela,MCMXLIX,2
     6 | tiene 7 columnas, se esperaban 6 | 9780000000036,Relato con columna de más,Autor de Prueba,Novela,1999,2,columna_sobrante
     7 | autor vacío                      | 9780000000037,Relato sin autor,,Novela,2005,1
     8 | isbn vacío                       | ,Relato sin ISBN,Autor de Prueba,Novela,2010,1
     9 | ejemplares negativo              | 9780000000038,Relato con ejemplares negativos,Autor de Prueba,Novela,2015,-3
(8 rows)
```

### Carga 3: lectores_semilla.csv (limpio)

```
 cargadas | rechazadas
----------+------------
       20 |          0
(1 row)
```

### Carga 4: lectores_semilla_con_errores.csv

```
 cargadas | rechazadas
----------+------------
        0 |          6
(1 row)
 linea |                   motivo                    |                                         contenido
-------+---------------------------------------------+-------------------------------------------------------------------------------------------
     2 | documento ya existe                         | 1000000001,Mariana,Gómez Rojas (duplicado),mariana.gomez@correo-ejemplo.edu.co,3001000001
     3 | correo vacío                                | 1000000021,Carlos,Peña Londoño,,3001000021
     4 | correo mal formado                          | 1000000022,Diana,Salgado Cuervo,diana.salgado-arroba-correo-ejemplo.edu.co,3001000022
     5 | teléfono no numérico o de longitud inválida | 1000000023,Jorge,Restrepo Vélez,jorge.restrepo@correo-ejemplo.edu.co,tres-cero-cero
     6 | documento vacío                             | ,Sin Documento,Prueba Prueba,sin.documento@correo-ejemplo.edu.co,3001000024
     7 | nombres vacío                               | 1000000025,,Sin Nombre,sin.nombre@correo-ejemplo.edu.co,3001000025
(6 rows)
```

### Carga 5: libros_propio.txt (CSV propio)

```
 cargadas | rechazadas
----------+------------
        5 |          3
(1 row)
 linea |           motivo            |                                                contenido
-------+-----------------------------+---------------------------------------------------------------------------------------------------------
     7 | isbn repetido en el archivo | 9789580400011,El amor en los tiempos del cólera (Duplicado en CSV),Gabriel García Márquez,Novela,1985,2
     8 | año fuera de rango          | 9789580400066,Libro del Futuro,Autor Viajero,Ciencia Ficción,2150,1
     9 | isbn no tiene 13 dígitos    | 978-958-04-0007-3,Libro con ISBN con guiones,Autor Desconocido,Ensayo,2020,3
(3 rows)
```

### Carga 6: lectores_propio.txt (CSV propio)

```
 cargadas | rechazadas
----------+------------
        5 |          3
(1 row)
 linea |                    motivo                    |                                contenido
-------+----------------------------------------------+-------------------------------------------------------------------------
     7 | documento repetido en el archivo             | 1010101010,Carlos Duplicado,Pérez,carlos.duplicado@email.com,3001234567
     8 | correo repetido en el archivo                | 3030303031,Correo Repetido,Prueba,CARLOS.PEREZ@EMAIL.COM,3001234567
     9 | documento no numérico o de longitud inválida | 70A7070707,Documento Con Letras,Prueba,doc.letras@email.com,3001234567
(3 rows)
```

## Prueba de la última línea de defensa

Para comprobar que las restricciones `CHECK` del esquema funcionan como última línea de defensa, realizamos una prueba controlada con un archivo temporal llamado `libro_check_prueba.csv`.

El archivo contenía un libro con el valor `-1` en el campo `ejemplares_disponibles`, que normalmente debe ser rechazado por la validación del script.

Primero intentamos desactivar la regla `ejemplares negativo` del `CASE`, pero la expresión regular de validación seguía rechazando el valor negativo. Por eso, para la segunda prueba modificamos temporalmente la expresión regular para permitir números negativos y desactivamos la regla correspondiente del `CASE`.

De esta manera, el registro llegó al `INSERT` y PostgreSQL lo rechazó mediante la restricción:

```text
ERROR: new row for relation "libro" violates check constraint "ck_libro_ejemplares"
```

**¿Qué pasa con las demás filas?**

El `INSERT ... SELECT` es una sola sentencia. Si una fila incumple una restricción, la sentencia completa falla. Como el script utiliza `ON_ERROR_STOP` y una transacción, se revierte la operación y no se insertan parcialmente los registros.

**¿Qué pasa con la bitácora?**

La ejecución que provoca el error de `CHECK` también se revierte. Por tanto, no se guarda un nuevo rechazo correspondiente a esa ejecución. El rechazo que encontramos después corresponde al primer intento, en el que la validación del script todavía detectaba el valor negativo.

**Comprobación posterior**

Después de la prueba restauramos el script original y verificamos que:

- El catálogo conserva sus 37 libros.
- El libro temporal de prueba no fue insertado.
- La bitácora conserva un rechazo correspondiente al primer intento.

Con esta prueba comprobamos que las restricciones `CHECK` protegen la tabla incluso si una validación del script falla o se desactiva accidentalmente. Sin embargo, también observamos que un error en una sola fila puede cancelar toda la sentencia de inserción y provocar que no se registre la bitácora de esa ejecución.

Por eso es importante mantener las validaciones del `CASE` en los scripts de carga y las restricciones del esquema como última defensa.

## Hito 3 (S20): normalización, migración y reportes

El análisis completo de formas normales, dependencias funcionales, cambios aplicados y desnormalizaciones justificadas está en `S20/documento_s20.md`.

### 1. Probar `init/01_esquema.sql` en una base limpia aparte

Para verificar que el esquema inicial actualizado corre limpio sin borrar la base `curso`:

```bash
docker compose exec postgres psql -U curso -d curso -c "CREATE DATABASE prueba_init;"
docker compose exec postgres psql -U curso -d prueba_init -f /docker-entrypoint-initdb.d/01_esquema.sql
docker compose exec postgres psql -U curso -d curso -c "DROP DATABASE prueba_init;"
```

### 2. Cargar datos de prueba, correr la migración y verificar los reportes

Con los libros y lectores ya cargados en `biblioteca`:

```bash
# 1. Cargar los 31 préstamos y 14 devoluciones de prueba
docker compose exec postgres psql -U curso -d curso -f /scripts/datos-prueba.sql

# 2. Aplicar/verificar la migración del Hito 3 y las vistas de descuadre (0 filas)
docker compose exec postgres psql -U curso -d curso -f /scripts/normalizacion.sql

# 3. Correr los 4 reportes de S16 sobre el esquema normalizado
docker compose exec postgres psql -U curso -d curso -f /scripts/reportes.sql
```

## Lógica en la base de datos (Hito 4 — S22)

La justificación detallada de cada mecanismo está en `s22/documento_s22Hito4.md`. En la tabla siguiente resumimos las funciones, procedimientos y triggers creados en `scripts/programacion.sql` (y en `init/05_programacion.sql` para cuando la base se levanta desde cero):

| Objeto | Tipo | Tabla y evento (para triggers) | Regla que implementa |
|---|---|---|---|
| `en_mora(p_id_usuario)` | Función (`SQL STABLE`) | — | Devuelve `true` si el usuario tiene al menos un préstamo abierto cuya `fecha_vencimiento < CURRENT_DATE` y sin registro en `devolucion`. |
| `registrar_prestamo(p_id_usuario, p_id_libro, p_fecha_vencimiento)` | Procedimiento (`PL/pgSQL`) | — | Verifica que el usuario exista, esté `activo` y no esté en mora (`en_mora`), que el libro exista y tenga `ejemplares_disponibles > 0`, y que la fecha de vencimiento sea `>= CURRENT_DATE` (por defecto `CURRENT_DATE + 14`), e inserta el préstamo. |
| `registrar_devolucion(p_id_prestamo, p_id_ejemplar, p_estado_devolucion)` | Procedimiento (`PL/pgSQL`) | — | Verifica que el préstamo exista y no tenga devolución previa, valida que el ejemplar pertenezca al libro (o toma uno del libro si se omite), calcula `'a_tiempo'` o `'tardia'` frente a `fecha_vencimiento` (o marca el ejemplar como `'danado'` si se indica) e inserta la devolución. |
| `validar_prestamo()` / `trg_prestamo_validar` | Trigger `BEFORE` por fila | `prestamo` (`BEFORE INSERT OR UPDATE OF "FK_id_usuario", "FK_id_libro"`) | Impide que un `INSERT` o `UPDATE` directo cree préstamos para usuarios inactivos o en mora, o para libros sin ejemplares disponibles; si `fecha_vencimiento` viene en `NULL`, asigna `fecha_prestamo + 14`. |
| `fn_recalcular_disponibles(p_id_libro)` / `fn_trg_recalcular_disponibles()` | Funciones de soporte y trigger | — | Recalcula `libro.ejemplares_disponibles` con la fórmula del Hito 3 (copias en `ejemplares` menos préstamos sin devolución). |
| `trg_01_disponibles_ejemplares` | Trigger `AFTER` por fila | `ejemplares` (`AFTER INSERT OR UPDATE OF "FK_id_libro" OR DELETE`) | Recalcula `libro.ejemplares_disponibles` cuando se insertan, cambian de libro o eliminan ejemplares físicos. |
| `trg_02_disponibles_prestamo` | Trigger `AFTER` por fila | `prestamo` (`AFTER INSERT OR UPDATE OF "FK_id_libro" OR DELETE`) | Recalcula `libro.ejemplares_disponibles` cuando se registra, cambia de libro o elimina un préstamo. |
| `trg_03_disponibles_devolucion` | Trigger `AFTER` por fila | `devolucion` (`AFTER INSERT OR UPDATE OF "FK_id_prestamo" OR DELETE`) | Recalcula `libro.ejemplares_disponibles` cuando se registra, modifica o elimina una devolución. |
| `fn_actualizar_estado_prestamo(p_id_prestamo)` / `fn_trg_sincronizar_estado()` | Funciones de soporte y trigger | — | Sincroniza `prestamo.estado_prestamo` (`'devuelto'`, `'vencido'` o `'activo'`) según la existencia de devolución y `fecha_vencimiento`. |
| `trg_estado_prestamo_insert` | Trigger `AFTER` por fila | `prestamo` (`AFTER INSERT`) | Calcula `estado_prestamo` al insertar un préstamo. |
| `trg_estado_prestamo_vencimiento` | Trigger `AFTER` por fila | `prestamo` (`AFTER UPDATE OF "fecha_vencimiento"`) | Recalcula `estado_prestamo` cuando se actualiza la fecha de vencimiento. |
| `trg_estado_prestamo_devolucion` | Trigger `AFTER` por fila | `devolucion` (`AFTER INSERT OR UPDATE OF "FK_id_prestamo" OR DELETE`) | Actualiza `estado_prestamo` a `'devuelto'` al registrar una devolución (o lo recalcula si se modifica o elimina). |

> **Nota sobre el límite de préstamos y el paso del tiempo:** no se restringe a 3 el número de préstamos abiertos por lector porque en `scripts/datos-prueba.sql` el usuario 3 tiene 9 préstamos abiertos para probar el empate en el límite del top 20 (S16). Asimismo, como un trigger no se dispara solo por el paso del tiempo (S21, sección 6.5), los reportes de mora de `scripts/reportes.sql` siguen consultando `fecha_vencimiento < CURRENT_DATE` y el estado guardado se verifica con `v_descuadre_estado_prestamo`.

### Cómo probar la programación y los archivos de `init/`

```bash
# 1. Probar que 01_esquema.sql y 05_programacion.sql corren limpios en una base vacía aparte
docker compose exec postgres psql -U curso -d curso -c "CREATE DATABASE prueba_init;"
docker compose exec postgres psql -U curso -d prueba_init -f /docker-entrypoint-initdb.d/01_esquema.sql
docker compose exec postgres psql -U curso -d prueba_init -f /docker-entrypoint-initdb.d/05_programacion.sql
docker compose exec postgres psql -U curso -d curso -c "DROP DATABASE prueba_init;"

# 2. Crear/actualizar las funciones, procedimientos y triggers en la base curso
docker compose exec postgres psql -U curso -d curso -f /scripts/programacion.sql

# 3. Correr la batería de pruebas (casos válidos, casos que deben fallar y vistas de descuadre)
docker compose exec postgres psql -U curso -d curso -f /scripts/pruebas-programacion.sql
```
## S25 - Parte A: roles, permisos, Node.js y respaldos (salas)

El laboratorio S25 utiliza el esquema independiente `salas`, basado en las
reservas de espacios de estudio. No reemplaza el esquema `biblioteca` ni el
esquema `reservas` de S22.

### Archivos

- `scripts/S25-salas.sql`: esquema, datos, funciones, procedimientos, triggers y vistas.
- `scripts/S25-roles.sql`: creación idempotente de roles y asignación de permisos.
- `scripts/S25-pruebas.sql`: pruebas de permisos y comportamiento de los roles.
- `node/proyecto/probar-roles.js`: pruebas de conexión desde Node.js con tres perfiles.
- `S25/S25-respuestas.md`: respuestas a las preguntas de análisis A4(a–c), A5(a–c) y A6(a–c).
- `respaldos/`: respaldos locales, excluidos del repositorio.

### Orden de ejecución

Desde la raíz del proyecto, ejecutar los scripts en este orden:

1. `scripts/S25-salas.sql`: crea el esquema y sus objetos.
2. `scripts/S25-roles.sql`: crea los roles y asigna los permisos.
3. `scripts/S25-pruebas.sql`: comprueba permisos y triggers.
4. Ejecutar las pruebas de Node.js.

**Advertencia:** `S25-salas.sql` elimina y recrea el esquema `salas` mediante `DROP SCHEMA ... CASCADE`. No volver a ejecutarlo si se desea conservar su información.

Comandos SQL:

```bash
docker compose exec -T postgres psql -U curso -d curso -v ON_ERROR_STOP=1 -P pager=off -f /scripts/S25-salas.sql
docker compose exec -T postgres psql -U curso -d curso -v ON_ERROR_STOP=1 -P pager=off -f /scripts/S25-roles.sql
docker compose exec -T postgres psql -U curso -d curso -v ON_ERROR_STOP=1 -P pager=off -f /scripts/S25-pruebas.sql
```

### Roles

- `s25_estudiante`: consulta la agenda y gestiona reservas mediante procedimientos.
- `s25_coordinacion`: administra salas y recursos, y actualiza estados de reservas con permisos limitados.
- `s25_auditor`: consulta la vista agregada `uso_salas`.
- `s25_monitores`: rol grupal sin inicio de sesión, heredado por `s25_juan` y `s25_sofia`.

Las contraseñas creadas para el laboratorio son contraseñas de desarrollo.
No deben reutilizarse en producción.

### Ejecutar las pruebas de Node.js

El programa `node/proyecto/probar-roles.js` (montado en `/usr/src/s25/probar-roles.js`
dentro del contenedor `node`) se conecta explícitamente con las credenciales de cada
perfil. No utiliza el superusuario `curso` para las conexiones de prueba.

```bash
docker compose exec node node /usr/src/s25/probar-roles.js
```

Con la base recién cargada reproduce el comportamiento esperado de A5:
`s25_estudiante` crea la reserva del viernes 15:00–16:00 (la agenda pasa de 9 a 10 filas),
`s25_coordinacion` recibe `[P0001]` por el cruce en el mismo horario y `s25_auditor` solo
accede a `uso_salas`. Para repetir la corrida desde cero, recargar `S25-salas.sql` y `S25-roles.sql`.

### Respaldo y restauración del esquema salas

Crear un respaldo en formato personalizado:

```bash
docker compose exec -T postgres pg_dump -U curso -d curso -n salas -Fc -f /tmp/salas_s25.dump
docker compose cp postgres:/tmp/salas_s25.dump ./respaldos/salas_s25.dump
```

Inspeccionar el contenido:

```bash
docker compose exec -T postgres pg_restore -l /tmp/salas_s25.dump
```

Restaurar en una base temporal previamente creada:

```bash
docker compose exec -T postgres pg_restore -U curso -d copia --exit-on-error /tmp/salas_s25.dump
```

Verificar los conteos de las tablas:

```sql
SELECT 'sala' AS tabla, COUNT(*) AS registros FROM salas.sala
UNION ALL
SELECT 'sala_recurso', COUNT(*) FROM salas.sala_recurso
UNION ALL
SELECT 'estudiante', COUNT(*) FROM salas.estudiante
UNION ALL
SELECT 'reserva', COUNT(*) FROM salas.reserva;
```

El respaldo del esquema conserva sus objetos, datos y ACL, pero no crea
los roles globales del servidor. Para conservarlos por separado:

```bash
docker compose exec -T postgres pg_dumpall -U curso --roles-only -f /tmp/roles_s25.sql
docker compose cp postgres:/tmp/roles_s25.sql ./respaldos/roles_s25.sql
```

Los archivos de respaldo pueden contener información sensible y no deben
subirse al repositorio.

## S25 - Parte B (Hito 5): seguridad e integración de biblioteca

### Objetivo

Integrar los hitos anteriores del proyecto de biblioteca mediante
roles de PostgreSQL, permisos mínimos, autenticación, consultas
parametrizadas, una API en Node.js y procedimientos de respaldo
y restauración.

El esquema `salas` desarrollado en la Parte A permanece independiente
del esquema `biblioteca`.

### 1. Archivos principales

| Archivo | Responsabilidad |
|---|---|
| `init/01_esquema.sql` | Esquema relacional de biblioteca |
| `init/02_carga_libros.sql` | Carga inicial de libros y ejemplares |
| `init/03_carga_lectores.sql` | Carga inicial de lectores |
| `init/04_datos_prueba.sql` | Préstamos y devoluciones históricos |
| `init/05_programacion.sql` | Funciones, procedimientos y triggers |
| `init/06_vistas_reportes.sql` | Vistas de reportes |
| `init/07_roles.sql` | Inicialización de roles y permisos |
| `scripts/roles.sql` | Roles, permisos y funciones de acceso |
| `scripts/vistas-reportes.sql` | Vistas de consulta para reportes |
| `node/proyecto/biblioteca-db.js` | Pool de conexiones PostgreSQL |
| `node/proyecto/biblioteca-api.js` | API HTTP de biblioteca |
| `node/proyecto/prueba-conexion-s25.js` | Prueba de conexión |
| `node/proyecto/prueba-crypto-s25.js` | Prueba criptográfica |
| `node/proyecto/prueba-permisos-s25.js` | Prueba de permisos y consultas |
| `respaldos/` | Respaldos locales excluidos de Git |
| `scripts/matriz-permisos.md` | Matriz de privilegios por perfil y objeto de base de datos, con decisiones de seguridad. |
| `scripts/pruebas-permisos.sql` | Batería automatizada de 39 casos de prueba de permisos, triggers y operaciones autorizadas y denegadas. |

### 2. Inicialización del proyecto

Desde la raíz del repositorio, levantar los servicios:

```powershell
docker compose up -d
docker compose ps
```

El entorno utiliza tres servicios:

- PostgreSQL.
- Node.js.
- pgAdmin.

PostgreSQL ejecuta automáticamente los archivos de `init/` en
orden alfabético cuando inicializa un directorio de datos vacío.

El orden de ejecución es:

1. Crear el esquema relacional.
2. Cargar los libros y ejemplares.
3. Cargar los lectores.
4. Cargar los préstamos y devoluciones históricos.
5. Crear las funciones, procedimientos y triggers.
6. Crear las vistas de reportes.
7. Configurar los roles y permisos.

Este orden permite conservar los escenarios históricos de prueba,
incluidos los préstamos vencidos y las devoluciones tardías,
antes de activar las reglas que protegen las operaciones nuevas.

**Importante:** si el directorio `data/` ya contiene una base de
datos inicializada, los archivos de `init/` no se ejecutan
automáticamente de nuevo.

No eliminar el directorio `data/` para actualizar una instalación
existente.

#### Datos iniciales verificados

| Entidad | Cantidad |
|---|---:|
| Libros | 32 |
| Ejemplares | 94 |
| Lectores | 20 |
| Préstamos | 31 |
| Devoluciones | 14 |

Distribución de los préstamos durante la validación inicial:

| Estado | Cantidad |
|---|---:|
| Activos | 12 |
| Devueltos | 14 |
| Vencidos | 5 |
| Total | 31 |

También se verificaron dos devoluciones tardías y tres lectores
en mora durante la validación inicial.

Estos resultados corresponden al momento de las pruebas.
Los resultados relacionados con fechas pueden variar con el tiempo.

### 3. Reproducción en una base independiente

Para evitar modificar la base principal `curso`, se recomienda
reproducir el laboratorio en una base de datos independiente.

Crear una base nueva:

```powershell
docker compose exec -T postgres psql `
    -U curso `
    -d postgres `
    -v ON_ERROR_STOP=1 `
    -P pager=off `
    -c "CREATE DATABASE curso_s25_pruebas TEMPLATE template0 ENCODING 'UTF8';"
```

Si la base ya existe, detener el procedimiento y utilizar otro
nombre. No eliminar automáticamente una base existente.

Solo después de crear correctamente la base, ejecutar los
inicializadores en orden:

```powershell
$archivos = Get-ChildItem .\init -Filter *.sql |
    Sort-Object Name

foreach ($archivo in $archivos) {
    docker compose exec -T postgres psql `
        -U curso `
        -d curso_s25_pruebas `
        -v ON_ERROR_STOP=1 `
        -P pager=off `
        -f "/docker-entrypoint-initdb.d/$($archivo.Name)"

    if ($LASTEXITCODE -ne 0) {
        throw "Fallo la inicializacion: $($archivo.Name)"
    }
}
```

Si se utiliza un nombre diferente para la base de pruebas,
reemplazar `curso_s25_pruebas` en los comandos correspondientes.

#### Consideraciones sobre los roles globales

Los roles de PostgreSQL pertenecen al servidor completo y no
exclusivamente a una base de datos.

La ejecución normal de `scripts/roles.sql` crea los roles
necesarios si todavía no existen y configura sus atributos
y contraseñas de desarrollo.

Esto significa que volver a ejecutar la configuración global
puede modificar las credenciales de roles utilizados por otras
bases de datos del mismo servidor.

Cuando los roles globales ya existen y solamente se desea
actualizar los permisos y funciones de una base compatible,
utilizar:

```powershell
docker compose exec -T postgres psql `
    -U curso `
    -d curso_s25_pruebas `
    -v ON_ERROR_STOP=1 `
    -v configurar_roles_globales=off `
    -P pager=off `
    --single-transaction `
    -f /scripts/roles.sql
```

La variable `configurar_roles_globales=off` evita ejecutar
la configuración global de los roles.

Esta opción requiere que los roles necesarios ya existan.

### 4. Roles y permisos

La matriz detallada de permisos se encuentra en
[`scripts/matriz-permisos.md`](scripts/matriz-permisos.md).

Este documento relaciona los perfiles funcionales, el login de la API
y el propietario técnico con las tablas, columnas, vistas, funciones
y procedimientos del esquema `biblioteca`.

Los bloques de `scripts/roles.sql` incluyen referencias a las
secciones correspondientes de la matriz.

La matriz documenta los privilegios de la implementación final
y las decisiones adoptadas durante el desarrollo del Hito 5.

Se implementaron seis roles PostgreSQL para separar las
responsabilidades y aplicar el principio de privilegios mínimos.

| Rol | Responsabilidad |
|---|---|
| `biblio_owner` | Propietario técnico de rutinas y vistas, sin inicio de sesión |
| `biblio_lector` | Consulta de las columnas autorizadas del catálogo y de su propio historial (`historial_lector`) |
| `biblio_bibliotecario` | Gestión de libros, ejemplares, lectores (vía funciones controladas), préstamos y devoluciones |
| `biblio_administrador` | Creación y cambio de estado de cuentas y consultas de diagnóstico |
| `biblio_auditor` | Consulta de las vistas de reportes autorizadas |
| `biblio_api` | Conexión de Node.js para autenticación (`obtener_cuenta_login`) y pruebas S25 con privilegios mínimos |

Los roles funcionales no son superusuarios.

El rol `biblio_owner` no puede iniciar sesión y se utiliza
como propietario técnico de las rutinas y vistas autorizadas.

Los roles de PostgreSQL son diferentes de los roles funcionales
de las cuentas almacenadas en `biblioteca.rol`.

#### Rol lector

Puede consultar las columnas autorizadas del catálogo y ejecutar
`biblioteca.historial_lector(integer)` (en la API REST el identificador
sale siempre de la sesión autenticada en `GET /mis-prestamos`).

No puede insertar directamente préstamos, consultar contraseñas
almacenadas, ejecutar `obtener_cuenta_login` ni modificar las tablas del proyecto.

#### Rol bibliotecario

Puede gestionar la información autorizada de libros y ejemplares,
consultar los datos necesarios para la operación, administrar lectores
mediante las funciones controladas (`registrar_lector`, `actualizar_lector`,
`inactivar_lector`, `en_mora`) y ejecutar los procedimientos de préstamos
y devoluciones.

No puede insertar directamente registros en las tablas de
préstamos, devoluciones ni usuarios, ni leer hashes de contraseñas.

Las operaciones deben realizarse mediante los procedimientos y funciones
que aplican las reglas de negocio.

#### Rol administrador

Puede crear cuentas de lectores y bibliotecarios, cambiar
sus estados y consultar las vistas de diagnóstico autorizadas.

No necesita acceso a las contraseñas almacenadas.

#### Rol auditor

Puede consultar las vistas de reportes autorizadas.

No dispone de acceso directo general a las tablas operativas
del proyecto.

#### Rol de la API

El rol `biblio_api` puede consultar las siguientes ocho columnas
de `biblioteca.libro`:

- `PK_id_libro`.
- `isbn`.
- `titulo`.
- `autor`.
- `categoria`.
- `editorial`.
- `anio_publicacion`.
- `ejemplares_disponibles`.

También puede ejecutar las funciones:

```sql
biblioteca.obtener_cuenta_login(varchar)
biblioteca.autenticar_lector(varchar, varchar)
biblioteca.lector_activo(integer)
biblioteca.historial_lector(integer)
```

No dispone de acceso directo (`SELECT`) a las tablas `usuario`, `prestamo`
ni `devolucion`, ni a la columna `usuario.contrasena`.

Las funciones privilegiadas utilizan `SECURITY DEFINER`, propiedad de
`biblio_owner`, un `search_path` controlado y permisos de ejecución restringidos.

### 5. Funciones, procedimientos y triggers

La programación del Hito 4 se conserva y se integra con
los permisos del Hito 5.

Las operaciones de préstamos y devoluciones se realizan mediante:

```sql
biblioteca.registrar_prestamo
biblioteca.registrar_devolucion
```

Las operaciones administrativas sobre las cuentas se realizan
mediante:

```sql
biblioteca.crear_cuenta
biblioteca.cambiar_estado_cuenta
```

Las funciones y triggers mantienen las reglas relacionadas con:

- Validación de préstamos.
- Disponibilidad de ejemplares.
- Restricciones asociadas a la mora.
- Registro de devoluciones.
- Sincronización de estados.
- Actualización de ejemplares disponibles.

Se incorporaron bloqueos de filas en las operaciones de
préstamos y devoluciones para reducir conflictos concurrentes.

No se ha realizado una prueba exhaustiva de concurrencia.

#### Zona horaria

Las operaciones y consultas relacionadas con fechas de negocio
deben utilizar la zona horaria de Colombia:

```sql
SET TIME ZONE 'America/Bogota';
```

Durante las verificaciones iniciales, las vistas de diagnóstico
de descuadres devolvieron cero registros utilizando esta zona
horaria.

El paso del tiempo por sí solo no ejecuta un trigger. Los estados
almacenados que dependen de fechas pueden requerir mecanismos
adicionales de actualización.

### 6. Autenticación y seguridad

Ningún perfil funcional (`biblio_lector`, `biblio_bibliotecario`,
`biblio_administrador`, `biblio_auditor`) ni `biblio_api` tiene permiso
`SELECT` directo sobre `biblioteca.usuario.contrasena`.

Para el inicio de sesión de los cuatro perfiles en la API del Hito 5 (`api/src/auth.js`),
el pool del rol autenticador `biblio_api` ejecuta la función `SECURITY DEFINER`:

```sql
biblioteca.obtener_cuenta_login(varchar)
```

y verifica la contraseña con `bcrypt.compare` en Node.js (los perfiles funcionales
tienen denegada su ejecución con `42501`). Adicionalmente se conserva:

```sql
biblioteca.autenticar_lector(varchar, varchar)
```

para validación directa con `pgcrypto` dentro de PostgreSQL en los scripts de
verificación de S25. La función obsoleta `cuenta_para_login` permanece eliminada.

La función:

```sql
biblioteca.lector_activo(integer)
```

permite comprobar el estado actual de una cuenta antes de
autorizar la consulta de su historial.

La función:

```sql
biblioteca.historial_lector(integer)
```

devuelve el historial correspondiente a un lector activo.

Las cuentas pueden encontrarse en los siguientes estados:

- `activo`.
- `inactivo`.
- `suspendido`.

Las cuentas inactivas o suspendidas no pueden iniciar sesión
ni consultar su historial a través de la API.

### 7. API de biblioteca en Node.js

La API se implementó utilizando:

- Node.js.
- Express.
- El paquete `pg`.
- Un pool de conexiones PostgreSQL.
- Consultas parametrizadas.
- Tokens de sesión firmados mediante HMAC-SHA256.

Durante el laboratorio se utilizaron las siguientes versiones:

| Componente | Versión |
|---|---|
| PostgreSQL | 16.15 |
| Node.js | 26.15.0 |
| Express | 5.1.0 |
| pg | 8.16.3 |

El archivo `biblioteca-db.js` configura el pool de conexiones.

El archivo `biblioteca-api.js` implementa los endpoints,
la autenticación y el control de acceso.

#### Endpoints disponibles

| Método | Endpoint | Acceso |
|---|---|---|
| GET | `/api/salud` | Público |
| GET | `/api/libros` | Público |
| GET | `/api/libros?q=Rayuela` | Público |
| GET | `/api/libros/:isbn` | Público |
| POST | `/api/login` | Credenciales del lector |
| GET | `/api/me/historial` | Token Bearer y cuenta activa |

#### Consulta del catálogo

El endpoint `/api/libros` permite consultar el catálogo
y buscar por título, autor o ISBN.

Ejemplo:

```text
GET /api/libros?q=Rayuela
```

También se puede consultar un libro por su ISBN:

```text
GET /api/libros/9780000000004
```

Las consultas utilizan parámetros PostgreSQL para evitar
concatenar directamente las entradas del usuario en el SQL.

#### Inicio de sesión

El endpoint:

```text
POST /api/login
```

recibe un objeto JSON con la siguiente estructura:

```json
{
    "correo": "lector@correo-ejemplo.edu.co",
    "contrasena": "contrasena-del-lector"
}
```

Los valores anteriores son ilustrativos.

Cuando las credenciales son correctas y la cuenta está activa,
la API devuelve un token de sesión.

El token tiene una duración de 3600 segundos, equivalente
a una hora.

#### Consulta del historial

Para consultar el historial se debe enviar el token mediante
la cabecera HTTP:

```text
Authorization: Bearer TOKEN_DE_SESION
```

Endpoint:

```text
GET /api/me/historial
```

La identidad del lector se obtiene del token firmado.

La API no utiliza un identificador de usuario enviado como
parámetro de consulta para determinar el historial autorizado.

Antes de entregar el historial, se verifica que la cuenta
continúe activa.

#### Códigos de respuesta

| Código HTTP | Significado |
|---|---|
| 200 | Operación correcta |
| 400 | Solicitud o parámetros inválidos |
| 401 | Credenciales incorrectas o token inválido |
| 403 | Cuenta no habilitada |
| 404 | Recurso no encontrado |
| 500 | Error interno del servidor |

### 8. Iniciar la API de prueba

La API está configurada para impedir conexiones a la base
principal `curso`.

También exige que la conexión PostgreSQL se realice
exclusivamente mediante el rol `biblio_api`.

Variables de entorno utilizadas:

| Variable | Propósito |
|---|---|
| `PGHOST` | Servidor PostgreSQL |
| `PGPORT` | Puerto PostgreSQL |
| `PGDATABASE` | Base de datos |
| `PGUSER` | Rol de conexión |
| `PGPASSWORD` | Contraseña de conexión |
| `PORT` | Puerto HTTP |
| `SESSION_SECRET` | Secreto de firma de tokens |
| `NODE_ENV` | Entorno de ejecución |

Desde PowerShell, generar un secreto aleatorio:

```powershell
$secreto = docker compose exec -T node node -e "process.stdout.write(require('crypto').randomBytes(48).toString('base64url'))"

if ($LASTEXITCODE -ne 0 -or $secreto.Trim().Length -lt 32) {
    throw "No se pudo generar un secreto valido."
}
```

Iniciar la API:

```powershell
$secreto.Trim() | docker compose exec -T `
    -e PGDATABASE=curso_s25_pruebas `
    -e PGUSER=biblio_api `
    -e PGPASSWORD=dev_api_2026 `
    -e PORT=3001 `
    -e NODE_ENV=development `
    node sh -c 'IFS= read -r SESSION_SECRET; export SESSION_SECRET; exec node /usr/src/s25/biblioteca-api.js'
```

La contraseña utilizada corresponde exclusivamente al
laboratorio de desarrollo.

La API utiliza el puerto interno 3001 para no interferir
con el servidor de S24, que utiliza el puerto 3000.

El puerto 3001 no está publicado adicionalmente en Docker Compose.

Si PowerShell permanece ocupado ejecutando la API, abrir
otra ventana para realizar las pruebas.

#### Verificar el funcionamiento

```powershell
@'
const respuesta = await fetch(
    'http://127.0.0.1:3001/api/salud'
);

console.log(respuesta.status);
console.log(await respuesta.json());
'@ | docker compose exec -T node node --input-type=module -
```

Resultado esperado cuando se utiliza la base de pruebas:

```json
{
    "estado": "correcto",
    "base": "curso_s25_pruebas",
    "rol": "biblio_api",
    "zona": "America/Bogota"
}
```

Para trabajar con la base restaurada, sustituir
`curso_s25_pruebas` por `curso_s25_restore`.

### 9. Pruebas directas desde Node.js

Se incorporaron tres programas de prueba:

- `prueba-conexion-s25.js`.
- `prueba-crypto-s25.js`.
- `prueba-permisos-s25.js`.

Ejecutar desde PowerShell:

```powershell
$pruebas = @(
    'prueba-conexion-s25.js',
    'prueba-crypto-s25.js',
    'prueba-permisos-s25.js'
)

foreach ($prueba in $pruebas) {
    docker compose exec -T `
        -e PGDATABASE=curso_s25_pruebas `
        -e PGUSER=biblio_api `
        -e PGPASSWORD=dev_api_2026 `
        node node "/usr/src/s25/$prueba"

    if ($LASTEXITCODE -ne 0) {
        throw "Fallo en $prueba"
    }
}
```

Las pruebas permiten verificar:

- Conexión con el rol `biblio_api`.
- Base de datos utilizada.
- Zona horaria.
- Comprobación criptográfica de contraseñas.
- Rechazo de contraseñas incorrectas.
- Acceso a las ocho columnas autorizadas del catálogo.
- Autenticación sin devolución de hashes.
- Eliminación de la función anterior de credenciales.
- Consulta del historial del lector de prueba.

### 10. Resultados de las pruebas de regresión HTTP

Las pruebas HTTP se ejecutaron contra `curso_s25_restore`,
después de aplicar las correcciones de seguridad.

#### Parte A: endpoints públicos

| Prueba | HTTP esperado | Resultado |
|---|---:|---|
| Estado de la API | 200 | Correcto |
| Catálogo completo | 200 | Correcto |
| Búsqueda de Rayuela | 200 | Correcto |
| ISBN existente | 200 | Correcto |
| ISBN inexistente | 404 | Correcto |
| Búsqueda demasiado larga | 400 | Correcto |
| Historial sin token | 401 | Correcto |
| Historial con token falso | 401 | Correcto |
| Inyección SQL en búsqueda | 200 | Correcto |
| Inyección SQL en ISBN | 404 | Correcto |

Resultado: **10/10 pruebas superadas.**

#### Parte B: autenticación

| Prueba | HTTP esperado | Resultado |
|---|---:|---|
| Credenciales correctas | 200 | Correcto |
| Contraseña incorrecta | 401 | Correcto |
| Correo inexistente | 401 | Correcto |
| Credenciales vacías | 400 | Correcto |
| Contraseña ausente | 400 | Correcto |
| Inyección SQL en login | 401 | Correcto |

Resultado: **6/6 pruebas superadas.**

#### Parte C: historial y tokens

| Prueba | HTTP esperado | Resultado |
|---|---:|---|
| Historial autenticado | 200 | Correcto |
| Intento de consultar otro lector | 200, solo historial propio | Correcto |
| Identidad del token manipulada | 401 | Correcto |
| Rol del token manipulado | 401 | Correcto |
| Firma del token manipulada | 401 | Correcto |
| Vencimiento del token manipulado | 401 | Correcto |
| Token incompleto | 401 | Correcto |

Resultado: **7/7 pruebas superadas.**

La prueba de manipulación del vencimiento comprueba la
integridad de la firma, pero no equivale a una prueba
de expiración natural del token.

#### Parte D: suspensión e inactivación

| Prueba | HTTP esperado | Resultado |
|---|---:|---|
| Login inicial | 200 | Correcto |
| Historial inicial | 200 | Correcto |
| Historial con cuenta suspendida | 403 | Correcto |
| Login con cuenta suspendida | 403 | Correcto |
| Historial con cuenta inactiva | 403 | Correcto |
| Login con cuenta inactiva | 403 | Correcto |
| Historial tras reactivación | 200 | Correcto |
| Login tras reactivación | 200 | Correcto |

Resultado: **8/8 pruebas superadas.**

Estas pruebas modificaron temporalmente el estado del
lector de prueba con ID 2 en `curso_s25_restore`.

Al finalizar se verificó que la cuenta había recuperado
su estado original `activo`.

#### Resumen de resultados HTTP

| Grupo | Superadas |
|---|---:|
| Endpoints públicos | 10/10 |
| Autenticación | 6/6 |
| Historial y tokens | 7/7 |
| Suspensión e inactivación | 8/8 |
| **Total** | **31/31** |

Las baterías HTTP se ejecutaron mediante comandos de laboratorio.

Los tres archivos JavaScript de prueba incluidos en el
repositorio corresponden a las verificaciones directas de
conexión, criptografía y permisos.

Adicionalmente, se verificó correctamente la sintaxis de
los cinco archivos JavaScript nuevos.

### 10.1. Pruebas automatizadas de permisos en PostgreSQL

El archivo
[`scripts/pruebas-permisos.sql`](scripts/pruebas-permisos.sql)
contiene 39 casos automatizados de prueba de permisos (incluyendo los 32
casos base de S25 y los 7 casos de control de las funciones de login y
gestión de lectores usadas por la API del Hito 5).

Cada perfil dispone de al menos dos casos de operaciones
permitidas y dos casos de operaciones denegadas.

Las pruebas se ejecutan mediante `SET LOCAL ROLE`, utilizando
una conexión administrativa para cambiar temporalmente al
perfil correspondiente.

#### Ejecutar las pruebas

Desde la raíz del repositorio, en PowerShell:

```powershell
docker compose exec -T postgres psql `
    -U curso `
    -d curso_s25_pruebas `
    -v ON_ERROR_STOP=1 `
    -P pager=off `
    -f /scripts/pruebas-permisos.sql
```

El script utiliza una transacción y crea registros temporales
para comprobar las operaciones de forma independiente de los
datos históricos.

Al finalizar, ejecuta `ROLLBACK` y verifica que los registros
temporales de usuario y libro no permanezcan almacenados.

Las secuencias de PostgreSQL pueden avanzar durante las pruebas,
ya que sus incrementos no se revierten mediante `ROLLBACK`.

No ejecutar esta batería sobre la base principal `curso`.

#### Resultados verificados

| Perfil | Permitidas | Denegadas | Superadas |
|---|---:|---:|---:|
| Lector | 3 | 4 | 7/7 |
| Administrador | 4 | 4 | 8/8 |
| Bibliotecario | 6 | 5 | 11/11 |
| Auditor | 4 | 3 | 7/7 |
| API | 3 | 3 | 6/6 |
| **Total** | **20** | **19** | **39/39** |

También se verificó:

- Ejecución de un trigger del Hito 4 mediante el rol
  `biblio_bibliotecario`.
- Actualización automática de la disponibilidad de ejemplares.
- Registro de préstamos y devoluciones mediante procedimientos.
- Protección del contador de ejemplares disponibles.
- Denegación del acceso directo a los hashes de contraseñas y de
  `obtener_cuenta_login` para los cuatro perfiles funcionales.
- Propiedad de las 17 rutinas por `biblio_owner`.
- Uso de `SECURITY DEFINER` en las rutinas del proyecto.
- Reversión de los registros temporales.

En las pruebas iniciales de S25 la batería base (32 casos) se ejecutó
en `curso_s25_pruebas` y en la base restaurada `copia`:

| Base de datos | Casos superados (S25 base) | Código de salida |
|---|---:|---:|
| `curso_s25_pruebas` | 32/32 | 0 |
| `copia` | 32/32 | 0 |
| **Total de ejecuciones exitosas de casos** | **64/64** | |

Con las 7 pruebas adicionales de S26 (`obtener_cuenta_login`, `historial_lector`
para `biblio_lector`, `en_mora` y las funciones de gestión de lectores),
`scripts/pruebas-permisos.sql` cubre **39 casos** (`20` permitidos y `19` denegados),
superados igualmente en `curso_s25_pruebas` y `copia`.

Estas pruebas complementan las pruebas directas de conexión
desde Node.js y las 31 pruebas de regresión HTTP.

### 11. Respaldo y restauración

Los respaldos se almacenan localmente en `respaldos/`.

Este directorio está excluido del repositorio mediante
`.gitignore`.

#### Crear un respaldo

```powershell
New-Item -ItemType Directory -Force .\respaldos | Out-Null

$nombre = "curso_s25_$(Get-Date -Format 'yyyyMMdd_HHmmss').dump"

docker compose exec -T postgres pg_dump `
    -U curso `
    -d curso_s25_pruebas `
    -Fc `
    -f "/tmp/$nombre"

if ($LASTEXITCODE -ne 0) {
    throw "Fallo la generacion del respaldo."
}
```

Copiar el respaldo al equipo local:

```powershell
docker compose cp "postgres:/tmp/$nombre" ".\respaldos\$nombre"

if ($LASTEXITCODE -ne 0) {
    throw "Fallo la copia del respaldo."
}
```

#### Inspeccionar el respaldo

```powershell
docker compose exec -T postgres pg_restore `
    --list "/tmp/$nombre"
```

#### Verificar la integridad

```powershell
$hashContenedor = docker compose exec -T postgres sha256sum "/tmp/$nombre"

if ($LASTEXITCODE -ne 0) {
    throw "No se pudo calcular el hash del respaldo."
}

$hashOrigen = ($hashContenedor -split '\s+')[0]

$hashLocal = (
    Get-FileHash ".\respaldos\$nombre" -Algorithm SHA256
).Hash

if ($hashOrigen -ne $hashLocal) {
    throw "Los hashes del respaldo no coinciden."
}

Write-Host "CORRECTO: respaldo copiado sin alteraciones."
```

#### Restaurar en una base independiente

Los roles globales requeridos deben existir previamente.

Crear una base nueva y vacía:

```powershell
docker compose exec -T postgres psql `
    -U curso `
    -d postgres `
    -v ON_ERROR_STOP=1 `
    -P pager=off `
    -c "CREATE DATABASE curso_s25_restore TEMPLATE template0 ENCODING 'UTF8';"

if ($LASTEXITCODE -ne 0) {
    throw "No se creo la base de restauracion."
}
```

Si la base ya existe, utilizar otro nombre. No eliminar
automáticamente la base existente.

Si el respaldo solamente está disponible en el equipo local,
copiarlo primero al contenedor:

```powershell
docker compose cp ".\respaldos\$nombre" "postgres:/tmp/$nombre"
```

Restaurar el respaldo:

```powershell
docker compose exec -T postgres pg_restore `
    -U curso `
    -d curso_s25_restore `
    --exit-on-error `
    --single-transaction `
    "/tmp/$nombre"
```

#### Verificar los datos restaurados

```powershell
@'
SET TIME ZONE 'America/Bogota';

SELECT 'libro' AS tabla, COUNT(*) AS registros
FROM biblioteca.libro
UNION ALL
SELECT 'ejemplares', COUNT(*)
FROM biblioteca.ejemplares
UNION ALL
SELECT 'usuario', COUNT(*)
FROM biblioteca.usuario
UNION ALL
SELECT 'prestamo', COUNT(*)
FROM biblioteca.prestamo
UNION ALL
SELECT 'devolucion', COUNT(*)
FROM biblioteca.devolucion;
'@ | docker compose exec -T postgres psql `
    -U curso `
    -d curso_s25_restore `
    -v ON_ERROR_STOP=1 `
    -P pager=off
```

#### Respaldo de roles globales

`pg_dump` conserva los objetos, datos, propietarios y permisos
de la base de datos, pero no crea los roles globales del servidor.

Si se requiere conservar los roles por separado:

```powershell
$nombreRoles = "roles_s25_$(Get-Date -Format 'yyyyMMdd_HHmmss').sql"

docker compose exec -T postgres pg_dumpall `
    -U curso `
    --roles-only `
    -f "/tmp/$nombreRoles"

docker compose cp "postgres:/tmp/$nombreRoles" ".\respaldos\$nombreRoles"
```

Estos archivos pueden contener hashes de contraseñas y otra
información sensible.

No deben publicarse en GitHub.

#### Evidencia del respaldo definitivo

Durante el desarrollo se realizó una restauración completa
del respaldo inicial de `curso_s25_pruebas` en
`curso_s25_restore`.

Posteriormente se actualizaron las funciones y permisos
de ambas bases de datos de prueba.

El respaldo inicial de S25 presenta las siguientes características
(al volver a ejecutar `pg_dump` tras agregar las funciones de S26 se incluyen
además las 4 funciones auxiliares de la API y las 3 cuentas de prueba):

| Característica | Resultado |
|---|---|
| Archivo | `biblioteca_s25.dump` |
| Base de origen | `curso_s25_pruebas` |
| Tamaño | 84673 bytes |
| Formato | CUSTOM |
| Compresión | gzip |
| Entradas TOC | 148 |
| PostgreSQL | 16 |
| Integridad SHA-256 | Verificada |
| Exclusión de Git | Verificada |

SHA-256:

```text
1888D0A4A4CDAB4EB9993D4C5C2488DEE0C7938AAC874595CD52FF7B1273B76C
```

El respaldo definitivo contiene las funciones de autenticación,
consulta de historial, verificación de cuentas activas,
administración de cuentas y los procedimientos de préstamos
y devoluciones con sus permisos correspondientes.

Se verificaron su estructura y su integridad durante la
transferencia.

Posteriormente, este archivo específico se restauró
directamente en una nueva base de datos denominada `copia`,
cumpliendo el ejercicio de respaldo y restauración del Hito 5.

#### Restauración definitiva en copia

Desde la raíz del repositorio, en PowerShell:

```powershell
$nombre = "biblioteca_s25.dump"

docker compose cp ".\respaldos\$nombre" "postgres:/tmp/$nombre"

if ($LASTEXITCODE -ne 0) {
    throw "Fallo la copia del respaldo."
}

$catalogo = docker compose exec -T postgres pg_restore `
    --list "/tmp/$nombre"

if ($LASTEXITCODE -ne 0) {
    throw "No se pudo interpretar el respaldo."
}

$catalogo | Select-Object -First 20

$existe = docker compose exec -T postgres psql `
    -U curso `
    -d postgres `
    -v ON_ERROR_STOP=1 `
    -P pager=off `
    -qAt `
    -c "SELECT count(*) FROM pg_database WHERE datname = 'copia';"

if ($LASTEXITCODE -ne 0) {
    throw "No se pudo comprobar la existencia de copia."
}

if ("$existe".Trim() -ne "0") {
    throw "La base copia ya existe. No se sobrescribira."
}

docker compose exec -T postgres createdb `
    -U curso `
    -O curso `
    -T template0 `
    -E UTF8 `
    copia

if ($LASTEXITCODE -ne 0) {
    throw "No se pudo crear copia."
}

docker compose exec -T postgres pg_restore `
    -U curso `
    -d copia `
    --exit-on-error `
    --single-transaction `
    --verbose `
    "/tmp/$nombre"

if ($LASTEXITCODE -ne 0) {
    throw "Fallo la restauracion."
}
```

El nombre del archivo debe ajustarse al respaldo local de
cada integrante del proyecto.

La restauración conserva los propietarios y permisos
almacenados en el respaldo.

Los roles globales de PostgreSQL deben existir previamente
en el servidor de destino, puesto que `pg_dump` no incluye
sus definiciones.

#### Resultados de la restauración definitiva

La restauración se completó con código de salida 0.

Se compararon las cantidades de registros y objetos entre
la base de origen y la base restaurada.

| Componente | `curso_s25_pruebas` | `copia` |
|---|---:|---:|
| Libros | 32 | 32 |
| Ejemplares | 94 | 94 |
| Usuarios (20 lectores + 3 cuentas de prueba) | 23 | 23 |
| Préstamos | 31 | 31 |
| Devoluciones | 14 | 14 |
| Roles funcionales | 4 | 4 |
| Total de registros de biblioteca | 198 | 198 |
| Tablas de biblioteca | 6 | 6 |
| Vistas | 6 | 6 |
| Funciones | 15 | 15 |
| Procedimientos | 2 | 2 |
| Triggers | 7 | 7 |
| Rutinas SECURITY DEFINER | 17 | 17 |
| Inconsistencias de disponibilidad | 0 | 0 |
| Inconsistencias de estados de préstamos | 0 | 0 |
| Versión de pgcrypto | 1.3 | 1.3 |

Las comprobaciones de diagnóstico se realizaron utilizando
la zona horaria `America/Bogota`.

Adicionalmente, se ejecutó la batería de permisos sobre
la base restaurada:

```powershell
docker compose exec -T postgres psql `
    -U curso `
    -d copia `
    -v ON_ERROR_STOP=1 `
    -P pager=off `
    -f /scripts/pruebas-permisos.sql
```

Resultado:

```text
RESULTADO FINAL: 39 DE 39 PRUEBAS SUPERADAS
Lector:          7 de 7
Administrador:   8 de 8
Bibliotecario:  11 de 11
Auditor:         7 de 7
API:             6 de 6
Permitidas:     20 de 20
Denegadas:      19 de 19
Trigger Hito 4: verificado
Propietario tecnico: verificado
Registros temporales: revertidos
Codigo de salida: 0
```

La restauración quedó validada estructural y funcionalmente
para los escenarios evaluados.

Las cantidades coincidentes no constituyen una comparación
exhaustiva de todos los valores almacenados.

El respaldo incluye el esquema `biblioteca`, los esquemas
auxiliares de carga y la extensión `pgcrypto`.

El archivo permanece almacenado localmente en `respaldos/`
y excluido del repositorio mediante `.gitignore`.

### 12. Alcance y limitaciones de seguridad

Esta implementación corresponde a un laboratorio académico.

No debe considerarse una configuración lista para producción.

Limitaciones identificadas:

- Las contraseñas de PostgreSQL son exclusivamente de desarrollo.
- Las contraseñas iniciales de los lectores se derivan del documento.
- No se ha implementado TLS.
- No se ha implementado limitación de intentos de autenticación.
- Los tokens no disponen de un mecanismo de revocación permanente.
- Una cuenta reactivada puede volver a utilizar un token no vencido.
- El control de identidad del lector se realiza en la API HTTP.
- El rol técnico `biblio_api` puede invocar la función de historial
  con otros identificadores de lectores activos. No existe
  aislamiento individual por lector a nivel de conexión PostgreSQL.
- Las vistas de auditoría autorizadas pueden contener datos personales.
- No se ha realizado una prueba exhaustiva de concurrencia.
- No se ha realizado una auditoría integral de seguridad.

Los resultados obtenidos demuestran el comportamiento correcto
de los escenarios evaluados durante el laboratorio, pero no
garantizan la ausencia de otras vulnerabilidades.

### 13. Continuidad hacia S26

La implementación del Hito 5 deja disponibles los siguientes
componentes para las próximas actividades del proyecto:

- Esquema relacional normalizado.
- Carga inicial de datos.
- Funciones, procedimientos y triggers.
- Vistas de reportes.
- Roles y permisos PostgreSQL.
- Autenticación mediante contraseñas verificadas en PostgreSQL.
- API de biblioteca en Node.js.
- Consultas parametrizadas.
- Consulta autenticada del historial.
- Control de acceso según el estado de las cuentas.
- Procedimientos de respaldo y restauración.
- Programas de prueba de conexión, criptografía y permisos.
- Matriz documentada de permisos por perfil y objeto.
- Batería automatizada de 39 casos de prueba de permisos.
- Respaldo definitivo restaurado y validado en `copia`.

Cada integrante debe conservar sus datos locales y evitar
publicar archivos de respaldo, contraseñas reales, secretos
de sesión o archivos `.env`.

La base principal `curso` se conservó sin modificaciones
durante las pruebas de integración y seguridad de la Parte B.
Las validaciones se realizaron sobre bases independientes.

## API

La API REST del proyecto (Hito 5, S26) vive en [`api/`](api/) y se conecta al esquema `biblioteca` usando un pool por perfil (`biblio_api`, `biblio_lector`, `biblio_bibliotecario`, `biblio_administrador` y `biblio_auditor`), todos sin privilegios de superusuario.

### Cómo levantarla

Desde la raíz del repositorio (`postgres/`):

```bash
# 1. Levantar PostgreSQL (en una base nueva ejecuta init/01..07 en orden)
docker compose up -d postgres

# Si la base ya existía y solo se quiere recargar roles y cuentas de prueba:
docker compose exec postgres psql -U curso -d curso -f /scripts/roles.sql

# 2. Levantar el servicio Node.js (monta ./api en /usr/src/app, hace npm install y npm run dev)
docker compose up -d node
docker compose logs -f node
```

Si se levanta desde el `entorno-docker` general del curso en lugar de este repositorio, basta con copiar el contenido de `api/` en `entorno-docker/node/proyecto/` y correr en orden:

1. `init/01_esquema.sql`
2. `scripts/carga-libros.sql`
3. `scripts/carga-lectores.sql`
4. `scripts/datos-prueba.sql`
5. `init/05_programacion.sql`
6. `scripts/vistas-reportes.sql`
7. `scripts/roles.sql`

### Documentación y pruebas

- **Documentación interactiva (OpenAPI / Scalar):** `http://localhost:3000/docs`
- **Especificación OpenAPI JSON:** `http://localhost:3000/openapi.json`
- **Colección de pruebas:** [`api/pruebas.http`](api/pruebas.http) (VS Code con la extensión REST Client), con casos exitosos y de error (`400`, `401`, `403`, `404`, `409`, `422`) para los cuatro perfiles.
- **Carpeta de la GUI:** [`api/public/`](api/public/) (servida desde el mismo origen `http://localhost:3000/`).

### Cuentas de prueba

Todas las contraseñas están almacenadas únicamente como hashes bcrypt en `biblioteca.usuario`:

| Perfil | Correo | Contraseña | Rol PostgreSQL |
|---|---|---|---|
| `lector` | `valentina.lopez@correo-ejemplo.edu.co` | `1000000003` | `biblio_lector` |
| `lector` (en mora) | `mariana.gomez@correo-ejemplo.edu.co` | `1000000001` | `biblio_lector` |
| `bibliotecario` | `bibliotecario@biblioteca.edu.co` | `biblioteca2026` | `biblio_bibliotecario` |
| `administrador` | `admin@biblioteca.edu.co` | `biblioteca2026` | `biblio_administrador` |
| `auditor` | `auditor@biblioteca.edu.co` | `biblioteca2026` | `biblio_auditor` |

### Endpoints

| Método | Ruta | Perfil | Qué hace en la base |
|---|---|---|---|
| `POST` | `/login` | Público | Consulta `obtener_cuenta_login($1)` con `biblio_api` y verifica con `bcrypt.compare` |
| `POST` | `/logout` | Público | Elimina el token de sesión en memoria |
| `GET` | `/libros` | `lector`, `bibliotecario` | `SELECT` parametrizado en `biblioteca.libro` (filtro `?q=`) |
| `GET` | `/libros/:isbn` | `lector`, `bibliotecario` | `SELECT` en `biblioteca.libro` por ISBN |
| `POST` | `/libros` | `bibliotecario` | `INSERT` en `biblioteca.libro` (y opcionalmente en `biblioteca.ejemplares`) |
| `PUT` | `/libros/:isbn` | `bibliotecario` | `UPDATE` de metadatos en `biblioteca.libro` |
| `DELETE` | `/libros/:isbn` | `bibliotecario` | Baja lógica: pasa ejemplares disponibles a `mantenimiento` (trigger actualiza disponibilidad) |
| `GET` | `/lectores` | `bibliotecario` | `SELECT` de lectores con `en_mora("PK_id_usuario")` |
| `POST` | `/lectores` | `bibliotecario` | Hashea con bcrypt y llama a `registrar_lector(...)` |
| `PUT` | `/lectores/:documento` | `bibliotecario` | Llama a `actualizar_lector(...)` |
| `DELETE` | `/lectores/:documento` | `bibliotecario` | Baja lógica con `inactivar_lector($1)` |
| `GET` | `/lectores/:documento/prestamos` | `bibliotecario` | `SELECT` de `prestamo`, `libro` y `devolucion` del lector |
| `GET` | `/prestamos` | `bibliotecario` | `SELECT` en `prestamo` (filtro `?abiertos=true`) |
| `POST` | `/prestamos` | `bibliotecario` | `CALL registrar_prestamo($1, $2, $3)` (Hito 4) |
| `POST` | `/prestamos/:id/devolucion` | `bibliotecario` | `CALL registrar_devolucion($1, $2, $3)` (Hito 4) |
| `GET` | `/mis-prestamos` | `lector` | `SELECT * FROM historial_lector($1)` usando el ID de la sesión |
| `GET` | `/reportes/:nombre` | `auditor` | `SELECT *` sobre la vista autorizada (`top-libros`, `lectores-que-mas-leen`, `morosos`, `avisos-mora`) |
| `GET` | `/cuentas` | `administrador` | `SELECT` de `usuario` y `rol` sin la columna `contrasena` |
| `POST` | `/cuentas` | `administrador` | Hashea con bcrypt y llama a `crear_cuenta(...)` |
| `PATCH` | `/cuentas/:id` | `administrador` | Llama a `cambiar_estado_cuenta($1, $2)` |

### Checkpoint del Hito 5 (rúbrica)

| Criterio (rúbrica del Hito 5) | Dónde queda en este repositorio | Estado |
|---|---|---|
| Roles de PostgreSQL por perfil con privilegios mínimos | [`scripts/roles.sql`](scripts/roles.sql), [`scripts/matriz-permisos.md`](scripts/matriz-permisos.md), [`scripts/pruebas-permisos.sql`](scripts/pruebas-permisos.sql), [`api/src/db.js`](api/src/db.js) | 4 perfiles + autenticador `biblio_api` + propietario `biblio_owner` (`NOLOGIN`); ninguno es superusuario (`verificarConexiones()` al arranque) |
| Login con contraseñas hasheadas | `biblioteca.usuario`, [`scripts/roles.sql`](scripts/roles.sql), [`api/src/auth.js`](api/src/auth.js) | Solo hashes bcrypt (`$2...`) en BD; `POST /login` usa `obtener_cuenta_login` vía `biblio_api` + `bcrypt.compare`; ningún perfil lee hashes |
| La API cubre el CRUD principal | [`api/src/rutas/`](api/src/rutas/), [`api/pruebas.http`](api/pruebas.http) | Libros (CRUD + baja), lectores (CRUD + baja + historial), préstamos y devoluciones (procedimientos Hito 4), 4 reportes (lista blanca), cuentas (admin) y `/mis-prestamos` (ID de sesión) |
| Documentación OpenAPI | [`api/src/openapi.js`](api/src/openapi.js), `/docs`, `/openapi.json` | Todas las rutas documentadas con `@openapi`, esquemas y respuestas de error (`400`, `401`, `403`, `404`, `409`, `422`) |
| Toda comunicación pasa por la API | [`api/public/`](api/public/) | La GUI se sirve desde el mismo origen sin credenciales de PostgreSQL |