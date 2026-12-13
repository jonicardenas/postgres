# S25 - Parte B (Hito 5): matriz de permisos del proyecto

## 1. Objetivo

Definir y documentar los permisos de los perfiles del proyecto de
biblioteca, aplicando el principio de privilegios mínimos para la base de
datos y la API REST del Hito 5 (`api/`).

La matriz refleja exactamente los permisos implementados en
`scripts/roles.sql` y contrastados con los catálogos de PostgreSQL
(`information_schema` y `pg_catalog`).

## 2. Roles PostgreSQL

| Rol | Tipo | Responsabilidad |
|---|---|---|
| `biblio_lector` | Funcional (`LOGIN`) | Consulta del catálogo y de su propio historial (`historial_lector`) |
| `biblio_bibliotecario` | Funcional (`LOGIN`) | Gestión de libros, ejemplares, lectores, préstamos y devoluciones |
| `biblio_administrador` | Funcional (`LOGIN`) | Administración de cuentas (`crear_cuenta`, `cambiar_estado_cuenta`) y vistas de diagnóstico |
| `biblio_auditor` | Funcional (`LOGIN`) | Consulta exclusiva de las cuatro vistas de reportes |
| `biblio_api` | Técnico autenticador (`LOGIN`) | Autenticación en `POST /login` (único rol con acceso controlado al hash vía `obtener_cuenta_login`) y soporte de pruebas S25 |
| `biblio_owner` | Técnico interno (`NOLOGIN`) | Propietario de todas las rutinas `SECURITY DEFINER` y vistas privilegiadas |

Ninguno de los seis roles es superusuario (`rolsuper = false`), ni puede
crear bases (`NOCREATEDB`) ni roles (`NOCREATEROLE`).

## 3. Convenciones

| Símbolo | Significado |
|---|---|
| `S` | `SELECT` sobre todas las columnas |
| `I` | `INSERT` |
| `U` | `UPDATE` |
| `E` | `EXECUTE` |
| `S(C1)` | `SELECT` limitado a las columnas públicas del catálogo (`C1`) |
| `S(C2)` | `SELECT` limitado a las columnas no sensibles de `usuario` (`C2`, sin `contrasena`) |
| `I(C3)`, `U(C3)` | `INSERT` / `UPDATE` limitado a metadatos editables de `libro` (`C3`, sin `ejemplares_disponibles`) |
| `I(C4)`, `U(C4)` | `INSERT` / `UPDATE` limitado a columnas editables de `ejemplares` (`C4`) |
| `P` | Privilegios de propietario |
| `—` | Sin privilegio directo sobre el objeto |

Todas las tablas, vistas y rutinas de las matrices siguientes pertenecen al
esquema `biblioteca`. Ningún perfil funcional recibe `DELETE` directo sobre
tablas ni acceso directo a la columna `biblioteca.usuario.contrasena`.

## 4. Matriz de permisos sobre tablas

| Rol | `devolucion` | `ejemplares` | `libro` | `prestamo` | `rol` | `usuario` |
|---|---|---|---|---|---|---|
| `biblio_lector` | — | — | S(C1) | — | — | — |
| `biblio_bibliotecario` | S | S, I(C4), U(C4) | S, I(C3), U(C3) | S | S | S(C2) |
| `biblio_administrador` | — | — | — | — | S | S(C2) |
| `biblio_auditor` | — | — | — | — | — | — |
| `biblio_api` | — | — | S(C1) | — | — | — |
| `biblio_owner` | S, I | S, U | S, U | S, I, U | S | S, I, U |

### 4.1. Conjunto C1: columnas autorizadas del catálogo (`biblioteca.libro`)

`PK_id_libro`, `isbn`, `titulo`, `autor`, `categoria`, `editorial`,
`anio_publicacion`, `ejemplares_disponibles`.

Se concede explícitamente por columna a `biblio_lector` y `biblio_api` para
evitar exponer automáticamente columnas futuras.

### 4.2. Conjunto C2: información autorizada de usuarios (`biblioteca.usuario`)

`PK_id_usuario`, `FK_id_rol`, `correo`, `estado`, `nombres`, `documento`,
`apellidos`, `telefono`.

La columna `contrasena` queda **excluida** para todos los perfiles funcionales
y también para `biblio_api`.

### 4.3. Conjunto C3: escritura autorizada de libros (`biblioteca.libro`)

`isbn`, `titulo`, `autor`, `categoria`, `editorial`, `anio_publicacion`.

El bibliotecario no puede modificar directamente `PK_id_libro` ni el contador
derivado `ejemplares_disponibles`, que mantienen los triggers del Hito 4.

### 4.4. Conjunto C4: escritura autorizada de ejemplares (`biblioteca.ejemplares`)

`FK_id_libro`, `estado`.

## 5. Matriz de permisos sobre vistas

| Identificador | Vista |
|---|---|
| `V1` | `v_descuadre_disponibles` |
| `V2` | `v_descuadre_estado_prestamo` |
| `V3` | `v_reporte_lectores_morosos` |
| `V4` | `v_reporte_lectores_que_mas_han_leido` |
| `V5` | `v_reporte_libros_mas_prestados` |
| `V6` | `v_reporte_prestamos_en_mora` |

| Rol | V1 | V2 | V3 | V4 | V5 | V6 |
|---|---|---|---|---|---|---|
| `biblio_lector` | — | — | — | — | — | — |
| `biblio_bibliotecario` | — | — | — | — | — | — |
| `biblio_administrador` | S | S | — | — | — | — |
| `biblio_auditor` | — | — | S | S | S | S |
| `biblio_api` | — | — | — | — | — | — |
| `biblio_owner` | P | P | P | P | P | P |

Las seis vistas pertenecen a `biblio_owner`, de modo que `biblio_auditor` y
`biblio_administrador` consultan los reportes y diagnósticos sin recibir
`SELECT` directo sobre las tablas base.

## 6. Matriz de permisos sobre funciones

### 6.1. Identificación de funciones (15)

| Id | Función y firma | Propósito |
|---|---|---|
| `F1` | `autenticar_lector(varchar, varchar)` | Verificación interna con `pgcrypto` (pruebas S25) |
| `F2` | `cambiar_estado_cuenta(integer, varchar)` | Activar, inactivar o suspender cuentas de lector/bibliotecario |
| `F3` | `crear_cuenta(varchar, varchar, varchar, varchar, varchar, varchar, varchar)` | Crear cuentas de lector o bibliotecario con hash bcrypt |
| `F4` | `en_mora(integer)` | Determinar si un lector tiene préstamos vencidos (`GET /lectores`) |
| `F5` | `fn_actualizar_estado_prestamo(integer)` | Sincronización interna de estado de préstamo (Hito 4) |
| `F6` | `fn_recalcular_disponibles(integer)` | Recálculo interno de `ejemplares_disponibles` (Hito 4) |
| `F7` | `fn_trg_recalcular_disponibles()` | Trigger de recálculo de disponibilidad (Hito 4) |
| `F8` | `fn_trg_sincronizar_estado()` | Trigger de sincronización de estado de préstamo (Hito 4) |
| `F9` | `historial_lector(integer)` | Historial de préstamos y devoluciones de un lector activo (`GET /mis-prestamos`) |
| `F10` | `lector_activo(integer)` | Comprobar que la cuenta de un lector continúa activa |
| `F11` | `validar_prestamo()` | Trigger de validación de reglas de préstamo (Hito 4) |
| `F12` | `obtener_cuenta_login(varchar)` | Consultar cuenta activa y hash bcrypt para `POST /login` (exclusiva de `biblio_api`) |
| `F13` | `registrar_lector(varchar, varchar, varchar, varchar, varchar, varchar)` | Alta controlada de lectores (`POST /lectores`) |
| `F14` | `actualizar_lector(varchar, varchar, varchar, varchar, varchar)` | Modificación controlada de datos de un lector (`PUT /lectores/:documento`) |
| `F15` | `inactivar_lector(varchar)` | Baja lógica controlada de un lector (`DELETE /lectores/:documento`) |

### 6.2. Permisos de ejecución sobre funciones

| Rol | F1 | F2 | F3 | F4 | F5 | F6 | F7 | F8 | F9 | F10 | F11 | F12 | F13 | F14 | F15 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| `biblio_lector` | — | — | — | — | — | — | — | — | E | — | — | — | — | — | — |
| `biblio_bibliotecario` | — | — | — | E | — | — | — | — | — | — | — | — | E | E | E |
| `biblio_administrador` | — | E | E | — | — | — | — | — | — | — | — | — | — | — | — |
| `biblio_auditor` | — | — | — | — | — | — | — | — | — | — | — | — | — | — | — |
| `biblio_api` | E | — | — | — | — | — | — | — | E | E | — | E | — | — | — |
| `biblio_owner` | E | E | E | E | E | E | E | E | E | E | E | E | E | E | E |

`REVOKE EXECUTE ON ALL ROUTINES IN SCHEMA biblioteca FROM PUBLIC` revoca el
permiso por defecto de `PUBLIC` sobre todas las rutinas; solo los roles
explicitados en la tabla pueden ejecutarlas.

## 7. Matriz de permisos sobre procedimientos

| Id | Procedimiento y firma |
|---|---|
| `P1` | `registrar_prestamo(integer, integer, date)` |
| `P2` | `registrar_devolucion(integer, integer, varchar)` |

| Rol | P1 | P2 |
|---|---|---|
| `biblio_lector` | — | — |
| `biblio_bibliotecario` | E | E |
| `biblio_administrador` | — | — |
| `biblio_auditor` | — | — |
| `biblio_api` | — | — |
| `biblio_owner` | E | E |

Las 15 funciones y los 2 procedimientos (17 rutinas en total) son
`SECURITY DEFINER`, pertenecen al rol sin `LOGIN` `biblio_owner` y fijan
`SET search_path = pg_catalog, biblioteca, pg_temp` (o `biblioteca, pg_temp`).

## 8. Decisiones de diseño solicitadas en S25 y S26 (Hito 5)

### 8.1. ¿Qué tablas escribe directamente el bibliotecario?

El bibliotecario solo tiene `INSERT` y `UPDATE` por columna sobre:

- `biblioteca.libro` (conjunto `C3`, sin `ejemplares_disponibles`).
- `biblioteca.ejemplares` (conjunto `C4`, `FK_id_libro` y `estado`).

No puede insertar, actualizar ni eliminar directamente en `prestamo`,
`devolucion` ni `usuario`. Las operaciones transaccionales y de gestión de
lectores pasan por las rutinas controladas:

- `CALL biblioteca.registrar_prestamo(...)` y `CALL biblioteca.registrar_devolucion(...)` (Hito 4).
- `biblioteca.registrar_lector(...)`, `biblioteca.actualizar_lector(...)` y `biblioteca.inactivar_lector(...)`.

Los triggers del Hito 4 (`fn_trg_recalcular_disponibles`, `validar_prestamo`,
`fn_trg_sincronizar_estado`) se ejecutan como `biblio_owner` (`SECURITY DEFINER`),
de modo que funcionan correctamente cuando `biblio_bibliotecario` inserta o
actualiza ejemplares, sin darle permisos de escritura sobre `ejemplares_disponibles`.

### 8.2. ¿Los cuatro reportes del Hito 2 son vistas?

Sí, definidos en `scripts/vistas-reportes.sql` y cargados por `init/06_vistas_reportes.sql`:

1. `v_reporte_lectores_morosos`
2. `v_reporte_lectores_que_mas_han_leido`
3. `v_reporte_libros_mas_prestados`
4. `v_reporte_prestamos_en_mora`

El rol `biblio_auditor` tiene únicamente `SELECT` sobre estas cuatro vistas y
ningún permiso sobre las tablas base. La API (`GET /reportes/:nombre`) valida
el nombre contra una lista blanca cerrada y consulta con el pool de `biblio_auditor`.

### 8.3. ¿Cómo consulta el lector su historial sin consultar el de otros?

El rol `biblio_lector` no tiene `SELECT` sobre `prestamo`, `devolucion` ni
`usuario`. Solo puede leer el catálogo (`libro`) y ejecutar
`biblioteca.historial_lector(integer)`.

En la API (`GET /mis-prestamos` en `api/src/rutas/prestamos.js`):

1. El middleware `requiere('lector')` valida el token Bearer y carga el pool de `biblio_lector`.
2. La ruta toma el identificador **exclusivamente de la sesión autenticada** (`req.sesion.id_usuario`), nunca de la URL ni del cuerpo de la petición.
3. Ejecuta `SELECT * FROM historial_lector($1)` con ese ID.

Así el aislamiento por lector queda garantizado por la API sobre un rol de base
de datos que tampoco puede leer la tabla `prestamo` completa.

### 8.4. ¿Cómo lee la API el hash durante el login sin que los perfiles funcionales puedan leer hashes?

Ningún perfil funcional (`biblio_lector`, `biblio_bibliotecario`,
`biblio_administrador`, `biblio_auditor`) ni `biblio_api` tiene permiso
`SELECT` directo sobre la columna `biblioteca.usuario.contrasena`.

Para el inicio de sesión (`POST /login` en `api/src/auth.js`), la API utiliza
el pool dedicado del rol autenticador `biblio_api` —el único rol con permiso
`EXECUTE` sobre `biblioteca.obtener_cuenta_login(varchar)` (`SECURITY DEFINER`,
propiedad de `biblio_owner`)— y compara la contraseña recibida en JavaScript
con `bcrypt.compare(contrasena, cuenta.hash)`, siguiendo el diseño del Hito 5
(S25/S26). Adicionalmente se conserva `biblioteca.autenticar_lector(varchar, varchar)`
para validación directa con `pgcrypto` dentro de PostgreSQL en los scripts de
verificación de S25.

### 8.5. ¿Qué perfiles puede crear el administrador?

Mediante `biblioteca.crear_cuenta(...)` y `biblioteca.cambiar_estado_cuenta(...)`,
`biblio_administrador` solo puede crear y administrar cuentas con perfil
`lector` o `bibliotecario` (las cuentas `administrador` y `auditor` no pueden
crearse ni modificarse por esa vía). La API (`POST /cuentas`) hashea la
contraseña con `bcryptjs` (costo 10) antes de enviarla a la base.

## 9. Estrategia de creación y reutilización de roles

El script `scripts/roles.sql` usa el prefijo exclusivo `biblio_`, separado de
`s24_` y `s25_`. Es completamente idempotente: crea los roles faltantes,
actualiza sus atributos y revoca todos los privilegios previos en `biblioteca`
antes de reasignar exactamente los de esta matriz. Con
`-v configurar_roles_globales=off` permite actualizar permisos en una base
independiente sin modificar atributos globales del servidor.

## 10. Contraseñas de desarrollo y conexión de la aplicación

Las contraseñas definidas en `scripts/roles.sql` (`dev_*_2026` para roles de
PostgreSQL y `biblioteca2026` / documento para cuentas de prueba en `usuario`)
son **exclusivamente de desarrollo**.

En `api/src/db.js`, la API crea cinco pools explícitos (`biblio_api`,
`biblio_lector`, `biblio_bibliotecario`, `biblio_administrador`, `biblio_auditor`)
y al arrancar verifica contra `pg_roles` que ninguno sea superusuario.

## 11. Resumen de objetos verificados

| Objeto | Cantidad |
|---|---:|
| Roles del proyecto (`biblio_*`) | 6 |
| Tablas en `biblioteca` | 6 |
| Vistas en `biblioteca` | 6 |
| Funciones en `biblioteca` | 15 |
| Procedimientos en `biblioteca` | 2 |
| Total de tablas, vistas y rutinas | 29 |
| Rutinas `SECURITY DEFINER` propiedad de `biblio_owner` | 17 |
| Combinaciones rol-rutina (6 × 17) | 102 |
| Pruebas automatizadas en `scripts/pruebas-permisos.sql` | 39 |
