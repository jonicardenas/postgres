# Programación en la base de datos — S22 (Hito 4)

## 1. Selección de los elementos a programar

Para el Hito 4 programamos en el esquema `biblioteca` una función de apoyo, dos procedimientos almacenados, un trigger de validación (`BEFORE`) y dos grupos de triggers de mantenimiento (`AFTER`) para los datos derivados que dejamos documentados en el Hito 3 (`S20/documento_s20.md`).

### 1.1. Función de apoyo para verificar la mora (`en_mora`)

- **Regla de negocio (sección 3.2 del proyecto y S16):** un préstamo se considera en mora cuando su `fecha_vencimiento` ya pasó (`< CURRENT_DATE`) y todavía no tiene una fila registrada en `devolucion`. Un lector con al menos un préstamo en mora no puede solicitar nuevos préstamos.
- **Mecanismo seleccionado:** función en SQL (`LANGUAGE sql STABLE`).
- **Por qué este mecanismo (S21, secciones 4.1 y 8):** encapsula la definición de mora en un solo lugar para reutilizarla tanto desde el procedimiento `registrar_prestamo` como desde el trigger `trg_prestamo_validar`, sin duplicar la subconsulta `EXISTS`.

### 1.2. Procedimiento almacenado para registrar préstamos (`registrar_prestamo`)

- **Regla o caso de uso (sección 3.1 y 3.2 del proyecto):** el registro de un préstamo debe validar las condiciones del negocio antes de insertar la fila en `prestamo`: que el usuario exista, se encuentre `activo` y no tenga préstamos en mora (`en_mora`), que el libro exista y tenga ejemplares disponibles (`ejemplares_disponibles > 0`), y que la fecha de vencimiento sea igual o posterior a la fecha actual (si se pasa `NULL`, usa por defecto `CURRENT_DATE + 14`).
- **Nota sobre el límite de préstamos abiertos:** no se impone un tope de 3 préstamos abiertos por lector porque en `scripts/datos-prueba.sql` (S16) el usuario 3 tiene 9 préstamos abiertos para probar el empate en el límite del top 20.
- **Mecanismo seleccionado:** procedimiento almacenado (`LANGUAGE plpgsql`).
- **Por qué este mecanismo (S21, secciones 5.1, 5.2 y 8):** registrar un préstamo es un caso de uso completo que se invoca explícitamente con `CALL` (por ejemplo, desde la API en el Hito 5), reúne varias validaciones con mensajes claros (`RAISE EXCEPTION`) y ejecuta la inserción como una sola operación atómica.

### 1.3. Procedimiento almacenado para registrar devoluciones (`registrar_devolucion`)

- **Regla o caso de uso (sección 3.1 del proyecto):** registrar la devolución de un préstamo verificando que el préstamo exista y no haya sido devuelto antes, validando que el ejemplar entregado pertenezca al libro prestado (o seleccionando uno del libro si no se indica), determinando si la entrega fue `'a_tiempo'` o `'tardia'` frente a `fecha_vencimiento` (o `'danado'` si se reporta daño físico, actualizando en ese caso el estado del ejemplar en `ejemplares`) e insertando la fila en `devolucion`.
- **Mecanismo seleccionado:** procedimiento almacenado (`LANGUAGE plpgsql`).
- **Por qué este mecanismo (S21, secciones 5.1 y 8):** es la acción explícita que cierra el ciclo del préstamo en una sola transacción y dispara automáticamente los triggers `AFTER` de disponibilidad y estado del préstamo.

### 1.4. Trigger `BEFORE` para proteger las reglas de préstamo (`trg_prestamo_validar`)

- **Regla de negocio (sección 3.2 del proyecto y S21, sección 5.4):** ningún préstamo nuevo (ni el cambio de usuario o libro en un préstamo) debe saltarse la validación de usuario activo, lector sin mora o libro con ejemplares disponibles, incluso si alguien ejecuta un `INSERT` o `UPDATE` directo sobre `prestamo` sin pasar por `registrar_prestamo`. Además, si no se indica `fecha_vencimiento`, completa el plazo estándar de 14 días (`fecha_prestamo + 14`).
- **Mecanismo seleccionado:** trigger `BEFORE INSERT OR UPDATE OF "FK_id_usuario", "FK_id_libro"` por fila sobre `prestamo`.
- **Por qué este mecanismo (S21, secciones 6.2 y 8):** una restricción `CHECK` no puede consultar otras filas ni otras tablas (`usuario`, `libro`, `devolucion`), y un procedimiento solo protege a quien lo llama. El trigger `BEFORE` actúa como red de seguridad en la base de datos para cualquier escritura sobre `prestamo`.

### 1.5. Triggers `AFTER` para mantener `libro.ejemplares_disponibles`

- **Regla de negocio (Hito 3, `S20/documento_s20.md`, sección 5.1):** `libro.ejemplares_disponibles` es un dato derivado desnormalizado a propósito para acelerar la consulta del catálogo (`0.38 ms` frente a `23.88 ms` en las pruebas de S20). Su valor debe coincidir siempre con la fórmula de `v_descuadre_disponibles`: cantidad de copias físicas del libro en `ejemplares` menos cantidad de préstamos de ese libro en `prestamo` que no tienen registro en `devolucion`.
- **Mecanismo seleccionado:** triggers `AFTER INSERT OR UPDATE OR DELETE` por fila sobre `ejemplares`, `prestamo` y `devolucion` (`trg_01_disponibles_ejemplares`, `trg_02_disponibles_prestamo` y `trg_03_disponibles_devolucion`), que invocan `fn_recalcular_disponibles`.
- **Por qué este mecanismo (S21, secciones 6.3 y 8):** como vimos en S21, recalcular el total de copias menos préstamos abiertos del libro afectado (tanto para `OLD` como para `NEW` cuando cambia el libro o el préstamo) es más seguro que sumar o restar 1 manualmente, y garantiza que `v_descuadre_disponibles` permanezca en 0 filas ante cualquier cambio en las tres tablas.

### 1.6. Triggers `AFTER` para sincronizar `prestamo.estado_prestamo`

- **Regla de negocio (Hito 3, `S20/documento_s20.md`, sección 5.2):** `prestamo.estado_prestamo` se conserva por compatibilidad con las cargas y refleja la situación del préstamo según la fórmula de `v_descuadre_estado_prestamo`:
  - `'devuelto'`: cuando existe una devolución registrada para el préstamo en `devolucion`.
  - `'vencido'`: cuando no existe devolución y `fecha_vencimiento < CURRENT_DATE`.
  - `'activo'`: cuando no existe devolución y `fecha_vencimiento >= CURRENT_DATE`.
- **Mecanismo seleccionado:** triggers `AFTER` sobre `prestamo` (al insertar o al cambiar `fecha_vencimiento`) y sobre `devolucion` (al insertar, actualizar o eliminar), que invocan `fn_actualizar_estado_prestamo`.
- **Limitación frente al paso del tiempo (S21, sección 6.5):** el paso del tiempo por sí solo no dispara ningún trigger. Por eso, si un préstamo alcanza su fecha de vencimiento sin que ocurra un `INSERT`, `UPDATE` o `DELETE`, la columna no cambia sola; para los reportes de mora (`scripts/reportes.sql`) seguimos consultando directamente `fecha_vencimiento < CURRENT_DATE` y usamos `v_descuadre_estado_prestamo` para verificar el estado guardado.

---

## 2. Resumen de objetos programados

| Objeto | Tipo | Tabla y evento (si es trigger) | Regla que implementa |
|---|---|---|---|
| `en_mora(p_id_usuario)` | Función (`SQL STABLE`) | — | Devuelve `true` si el usuario tiene al menos un préstamo sin devolución con `fecha_vencimiento < CURRENT_DATE`. |
| `registrar_prestamo(p_id_usuario, p_id_libro, p_fecha_vencimiento)` | Procedimiento (`PL/pgSQL`) | — | Valida usuario existente, activo y sin mora, libro existente con ejemplares disponibles y fecha válida (`>= CURRENT_DATE`), e inserta el préstamo. |
| `registrar_devolucion(p_id_prestamo, p_id_ejemplar, p_estado_devolucion)` | Procedimiento (`PL/pgSQL`) | — | Valida préstamo existente y abierto, verifica que el ejemplar pertenezca al libro, calcula `'a_tiempo'` / `'tardia'` (o marca el ejemplar `'danado'`) e inserta la devolución. |
| `validar_prestamo()` / `trg_prestamo_validar` | Trigger `BEFORE` por fila | `prestamo` (`BEFORE INSERT OR UPDATE OF "FK_id_usuario", "FK_id_libro"`) | Impide préstamos por `INSERT`/`UPDATE` directo a usuarios inactivos o en mora, o sobre libros sin ejemplares disponibles; completa `fecha_vencimiento` a 14 días si viene `NULL`. |
| `fn_recalcular_disponibles(p_id_libro)` / `fn_trg_recalcular_disponibles()` | Funciones de soporte y trigger | — | Recalcula `libro.ejemplares_disponibles` como copias en `ejemplares` menos préstamos sin devolución. |
| `trg_01_disponibles_ejemplares` | Trigger `AFTER` por fila | `ejemplares` (`AFTER INSERT OR UPDATE OF "FK_id_libro" OR DELETE`) | Actualiza `libro.ejemplares_disponibles` cuando se agregan, cambian de libro o eliminan copias físicas. |
| `trg_02_disponibles_prestamo` | Trigger `AFTER` por fila | `prestamo` (`AFTER INSERT OR UPDATE OF "FK_id_libro" OR DELETE`) | Actualiza `libro.ejemplares_disponibles` cuando se registra, cambia de libro o elimina un préstamo. |
| `trg_03_disponibles_devolucion` | Trigger `AFTER` por fila | `devolucion` (`AFTER INSERT OR UPDATE OF "FK_id_prestamo" OR DELETE`) | Actualiza `libro.ejemplares_disponibles` cuando se registra, modifica o elimina una devolución. |
| `fn_actualizar_estado_prestamo(p_id_prestamo)` / `fn_trg_sincronizar_estado()` | Funciones de soporte y trigger | — | Calcula y actualiza `prestamo.estado_prestamo` (`'devuelto'`, `'vencido'` o `'activo'`). |
| `trg_estado_prestamo_insert` | Trigger `AFTER` por fila | `prestamo` (`AFTER INSERT`) | Sincroniza `estado_prestamo` al crear un préstamo. |
| `trg_estado_prestamo_vencimiento` | Trigger `AFTER` por fila | `prestamo` (`AFTER UPDATE OF "fecha_vencimiento"`) | Sincroniza `estado_prestamo` cuando se modifica la fecha de vencimiento. |
| `trg_estado_prestamo_devolucion` | Trigger `AFTER` por fila | `devolucion` (`AFTER INSERT OR UPDATE OF "FK_id_prestamo" OR DELETE`) | Pasa `estado_prestamo` a `'devuelto'` al registrar una devolución (o lo recalcula si se borra/modifica). |

---

## 3. Archivos del Hito 4 y cómo probarlos

- [`scripts/programacion.sql`](../scripts/programacion.sql): definiciones idempotentes (`CREATE OR REPLACE` y `DROP TRIGGER IF EXISTS`) de las funciones, procedimientos y triggers sobre `biblioteca`.
- [`scripts/pruebas-programacion.sql`](../scripts/pruebas-programacion.sql): batería de pruebas con casos que deben fallar y casos que deben pasar sobre los datos de `scripts/datos-prueba.sql`, incluyendo la consulta antes y después a `v_descuadre_disponibles` y `v_descuadre_estado_prestamo`.
- [`init/02_programacion.sql`](../init/02_programacion.sql): copia del script para el directorio de inicialización del contenedor, de modo que una base vacía quede creada con el esquema (`01_esquema.sql`) y la lógica programada (`02_programacion.sql`).
- `assets/hito4/`: capturas de verificación en `psql`.

### Comandos de ejecución

```bash
# 1. Probar que init/01_esquema.sql y init/02_programacion.sql corren limpios en una base aparte
docker compose exec postgres psql -U curso -d curso -c "CREATE DATABASE prueba_init;"
docker compose exec postgres psql -U curso -d prueba_init -f /docker-entrypoint-initdb.d/01_esquema.sql
docker compose exec postgres psql -U curso -d prueba_init -f /docker-entrypoint-initdb.d/02_programacion.sql
docker compose exec postgres psql -U curso -d curso -c "DROP DATABASE prueba_init;"

# 2. Cargar los objetos en la base curso y correr la batería de pruebas
docker compose exec postgres psql -U curso -d curso -f /scripts/programacion.sql
docker compose exec postgres psql -U curso -d curso -f /scripts/pruebas-programacion.sql
```
