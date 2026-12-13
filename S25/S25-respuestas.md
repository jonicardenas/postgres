# S25 — Respuestas de la Parte A y resumen del Hito 5

## Parte A (esquema `salas`)

Los scripts de la Parte A viven en:

- [`scripts/S25-salas.sql`](../scripts/S25-salas.sql): esquema, datos semilla, vistas, funciones, procedimientos y triggers.
- [`scripts/S25-roles.sql`](../scripts/S25-roles.sql): roles `s25_estudiante`, `s25_coordinacion`, `s25_auditor`, grupo `s25_monitores` (`s25_juan`, `s25_sofia`) y permisos mínimos (A1–A3).
- [`scripts/S25-pruebas.sql`](../scripts/S25-pruebas.sql): batería completa A4 en transacción con `ROLLBACK`.
- [`node/proyecto/probar-roles.js`](../node/proyecto/probar-roles.js): pruebas desde Node.js con roles no superusuario (A5).

### A4. Permisos y triggers

- **(a) Trigger `sancionar_inasistencia` sin `UPDATE (sancionado_hasta)`:**
  La función del trigger no es `SECURITY DEFINER`, por lo que se ejecuta con los permisos del rol que lanzó el `UPDATE` sobre `reserva` (`s25_coordinacion`). Si coordinación no tiene `UPDATE (sancionado_hasta)` sobre `estudiante`, el `UPDATE` completo de `reserva` falla con `permission denied for table estudiante` y la reserva tampoco queda marcada como `no_asistio`, porque el trigger corre dentro de la misma transacción. Como alternativa válida, declarar la función del trigger como `SECURITY DEFINER` con `SET search_path = salas, pg_temp` permite aplicar la sanción sin otorgar `UPDATE` sobre `estudiante` al rol invocador.

- **(b) Error al reactivar la reserva 5 (`estado = 'activa'`):**
  Sin `EXECUTE` sobre `sala_libre` para `s25_coordinacion`, el trigger `validar_reserva` falla con `permission denied for function sala_libre`. Con `estado = 'cumplida'` el error no aparece porque `validar_reserva` termina al inicio cuando el estado nuevo no es `'activa'`, sin llegar a invocar `sala_libre`. Se resuelve otorgando `EXECUTE` sobre `sala_libre` a `s25_coordinacion` (como en `scripts/S25-roles.sql`) o declarando `validar_reserva` como `SECURITY DEFINER` con `search_path` fijo.

- **(c) `CALL reservar(...)` vs. `INSERT INTO reserva` como estudiante:**
  El procedimiento `reservar` está definido como `SECURITY DEFINER`, de modo que su `INSERT` interno corre con los permisos del propietario del esquema (`curso`). En cambio, cuando `s25_estudiante` intenta un `INSERT` directo en `reserva`, PostgreSQL comprueba los privilegios antes de disparar los triggers y rechaza la sentencia con `permission denied for table reserva`. Los privilegios controlan *quién* puede escribir y los triggers controlan *qué* datos son válidos.

### A5. Conexión desde Node.js

- **(a) Por qué `s25_coordinacion` recibe `[P0001]` al reservar:**
  `s25_estudiante` ya creó la reserva de Sala 2 el viernes de 15:00 a 16:00 (haciendo que la agenda pase de 9 a 10 filas). Cuando `s25_coordinacion` intenta reservar exactamente la misma sala y horario, el procedimiento rechaza la operación por cruce con `RAISE EXCEPTION` (`SQLSTATE P0001`: `La sala 2 ya está reservada en ese horario`). No es un error de permisos sino una regla de negocio.

- **(b) Qué pasa si se omiten `user` y `password` en `pg.Client`:**
  El driver `pg` tomaría las variables de entorno del contenedor (`PGUSER` y `PGPASSWORD`), que en el entorno del curso suelen corresponder al superusuario `curso`. El programa se conectaría como superusuario, todas las consultas pasarían y la prueba de permisos no validaría nada. Por eso `probar-roles.js` y `api/src/db.js` especifican siempre el rol explícitamente y verifican `rolsuper = false`.

- **(c) Códigos HTTP correspondientes:**
  - `42501` (`insufficient_privilege`) → **403 Forbidden**.
  - `P0001` (`raise_exception`) → **422 Unprocessable Content** con el mensaje del procedimiento o trigger.

### A6. Respaldo y restauración

- **(a) Conservación de permisos y `SECURITY DEFINER`:**
  `pg_dump` guarda tanto las sentencias `GRANT`/`REVOKE` (visibles como entradas `ACL` en `pg_restore -l`) como la definición completa de las funciones y procedimientos (incluyendo `SECURITY DEFINER` y `SET search_path`). Al restaurar con `pg_restore`, `s25_auditor` vuelve a poder consultar `uso_salas` sin necesidad de volver a ejecutar `S25-roles.sql`.

- **(b) Restauración en otro servidor sin los roles `s25_*`:**
  Los roles son objetos globales del servidor, no de una base individual, así que `pg_dump` no incluye los `CREATE ROLE`. En otro servidor `pg_restore` recrea tablas y datos pero reporta errores en cada `GRANT` (`role "s25_..." does not exist`). Los roles se respaldan aparte con `pg_dumpall --roles-only` o se recrean con el script de roles del proyecto; en restauraciones portables sin esos roles también son útiles `--no-owner` y `--no-privileges`.

- **(c) Formato texto (`.sql`) vs. formato propio (`-Fc`):**
  El formato texto es legible, versionable y se restaura con `psql` (útil para inspección o migración manual). El formato propio (`-Fc`) viene comprimido, permite inspeccionar el contenido (`pg_restore -l`), restaurar selectivamente tablas o esquemas (`-t`, `-n`, `-L`) y restaurar en paralelo (`-j`) en bases grandes.

---

## Parte B (proyecto `biblioteca` — Hito 5)

S25 (roles, permisos mínimos, matriz de permisos, pruebas SQL y respaldos) y S26 (API REST con Express y OpenAPI) hacen parte de la entrega del **Hito 5**. Los archivos de S25 Parte B se mantienen compatibles con ambas sesiones:

| Entregable | Archivo | Qué incluye |
|---|---|---|
| Matriz de permisos | [`scripts/matriz-permisos.md`](../scripts/matriz-permisos.md) | 6 roles `biblio_*`, 6 tablas, 6 vistas, 15 funciones y 2 procedimientos (17 rutinas `SECURITY DEFINER` propiedad de `biblio_owner`). |
| Roles y permisos | [`scripts/roles.sql`](../scripts/roles.sql) (cargado también en [`init/07_roles.sql`](../init/07_roles.sql)) | Roles `biblio_*`, funciones de S25 (`autenticar_lector`, `lector_activo`, `historial_lector`, `crear_cuenta`, `cambiar_estado_cuenta`), funciones usadas por la API (`obtener_cuenta_login`, `registrar_lector`, `actualizar_lector`, `inactivar_lector`) y 3 cuentas de prueba con hash bcrypt. |
| Programación Hito 4 | [`init/05_programacion.sql`](../init/05_programacion.sql) y [`scripts/programacion.sql`](../scripts/programacion.sql) | Funciones, triggers y procedimientos con `SECURITY DEFINER`, `SET search_path = pg_catalog, biblioteca, pg_temp` y bloqueos `FOR UPDATE`. |
| Pruebas SQL de permisos | [`scripts/pruebas-permisos.sql`](../scripts/pruebas-permisos.sql) | 39 pruebas (32 base de S25 + 7 para las funciones de login y gestión de lectores de S26), verificación de triggers con rol no superusuario y `ROLLBACK`. |
| Scripts Node.js S25 | [`node/proyecto/`](../node/proyecto/) (montado en `/usr/src/s25`) | `probar-roles.js`, `prueba-conexion-s25.js`, `prueba-crypto-s25.js`, `prueba-permisos-s25.js`, `biblioteca-db.js` y `biblioteca-api.js`. |
| API REST + OpenAPI | [`api/`](../api/) (montado en `/usr/src/app`) | 5 pools por perfil (`api/src/db.js`), login con bcrypt (`api/src/auth.js`), CRUD completo, reportes, cuentas, `/docs` y [`api/pruebas.http`](../api/pruebas.http). |
