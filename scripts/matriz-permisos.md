# S25 - Parte B (Hito 5): matriz de permisos del proyecto

## 1. Objetivo

Definir y documentar los permisos de los perfiles del proyecto de
biblioteca, aplicando el principio de privilegios mínimos.

La matriz representa los permisos implementados en `scripts/roles.sql`
y contrastados con los catálogos de PostgreSQL en la base independiente
`curso_s25_pruebas`.

## 2. Roles PostgreSQL

| Rol | Tipo | Responsabilidad |
|---|---|---|
| `biblio_lector` | Funcional | Consulta del catálogo |
| `biblio_bibliotecario` | Funcional | Gestión de libros, ejemplares, préstamos y devoluciones |
| `biblio_administrador` | Funcional | Administración de cuentas y diagnóstico |
| `biblio_auditor` | Funcional | Consulta de reportes |
| `biblio_api` | Técnico con LOGIN | Autenticación, catálogo e historial |
| `biblio_owner` | Técnico sin LOGIN | Propietario de rutinas y vistas privilegiadas |

Los cinco primeros roles corresponden a los cuatro perfiles
funcionales y al rol de conexión de la aplicación solicitados
en S25.

Se incorpora adicionalmente `biblio_owner` como propietario
técnico sin capacidad de inicio de sesión.

## 3. Convenciones

| Símbolo | Significado |
|---|---|
| S | SELECT sobre todas las columnas |
| I | INSERT |
| U | UPDATE |
| E | EXECUTE |
| S(C1) | SELECT limitado a las columnas del conjunto C1 |
| S(C2) | SELECT limitado a las columnas del conjunto C2 |
| I(C3) | INSERT limitado a las columnas del conjunto C3 |
| U(C3) | UPDATE limitado a las columnas del conjunto C3 |
| I(C4) | INSERT limitado a las columnas del conjunto C4 |
| U(C4) | UPDATE limitado a las columnas del conjunto C4 |
| P | Privilegios de propietario |
| — | Sin privilegio directo sobre el objeto |

Los permisos de ejecución indirecta mediante procedimientos,
funciones y triggers no equivalen a permisos directos sobre
las tablas.

Todas las tablas, vistas y rutinas de las matrices siguientes
pertenecen al esquema `biblioteca`.

## 4. Matriz de permisos sobre tablas

| Rol | devolucion | ejemplares | libro | prestamo | rol | usuario |
|---|---|---|---|---|---|---|
| biblio_lector | — | — | S(C1) | — | — | — |
| biblio_bibliotecario | S | S, I(C4), U(C4) | S, I(C3), U(C3) | S | S | S(C2) |
| biblio_administrador | — | — | — | — | S | S(C2) |
| biblio_auditor | — | — | — | — | — | — |
| biblio_api | — | — | S(C1) | — | — | — |
| biblio_owner | S, I | S, U | S, U | S, I, U | S | S, I, U |

### 4.1. Conjunto C1: columnas autorizadas del catálogo

Tabla `biblioteca.libro`.

- `PK_id_libro`
- `isbn`
- `titulo`
- `autor`
- `categoria`
- `editorial`
- `anio_publicacion`
- `ejemplares_disponibles`

Aunque actualmente estas ocho columnas corresponden a todas
las columnas de la tabla, el permiso se concede explícitamente
por columna a `biblio_lector` y `biblio_api`.

Esto evita conceder automáticamente acceso a futuras columnas
que pudieran incorporarse a la tabla.

### 4.2. Conjunto C2: información autorizada de usuarios

Tabla `biblioteca.usuario`.

- `PK_id_usuario`
- `FK_id_rol`
- `correo`
- `estado`
- `nombres`
- `documento`
- `apellidos`
- `telefono`

La columna `contrasena` queda excluida.

### 4.3. Conjunto C3: escritura autorizada de libros

Tabla `biblioteca.libro`.

- `isbn`
- `titulo`
- `autor`
- `categoria`
- `editorial`
- `anio_publicacion`

El bibliotecario no puede modificar directamente
`PK_id_libro` ni `ejemplares_disponibles`.

La disponibilidad se mantiene mediante las funciones
y triggers correspondientes.

### 4.4. Conjunto C4: escritura autorizada de ejemplares

Tabla `biblioteca.ejemplares`.

- `FK_id_libro`
- `estado`

El bibliotecario no puede modificar directamente
`PK_id_ejemplar`.

## 5. Matriz de permisos sobre vistas

Para facilitar la lectura se utilizan los siguientes
identificadores:

| Identificador | Vista |
|---|---|
| V1 | `v_descuadre_disponibles` |
| V2 | `v_descuadre_estado_prestamo` |
| V3 | `v_reporte_lectores_morosos` |
| V4 | `v_reporte_lectores_que_mas_han_leido` |
| V5 | `v_reporte_libros_mas_prestados` |
| V6 | `v_reporte_prestamos_en_mora` |

| Rol | V1 | V2 | V3 | V4 | V5 | V6 |
|---|---|---|---|---|---|---|
| biblio_lector | — | — | — | — | — | — |
| biblio_bibliotecario | — | — | — | — | — | — |
| biblio_administrador | S | S | — | — | — | — |
| biblio_auditor | — | — | S | S | S | S |
| biblio_api | — | — | — | — | — | — |
| biblio_owner | P | P | P | P | P | P |

El administrador dispone de las dos vistas de diagnóstico.

El auditor dispone exclusivamente de los cuatro reportes
del Hito 2 dentro del esquema biblioteca, sin acceso
directo a las tablas que los generan.

Las vistas pertenecen a `biblio_owner`.

Los privilegios de propietario no implican necesariamente
que una vista sea actualizable: esto depende de su definición
y de las reglas de PostgreSQL.

## 6. Matriz de permisos sobre funciones

### 6.1. Identificación de funciones

| Identificador | Función y argumentos |
|---|---|
| F1 | `autenticar_lector(varchar, varchar)` |
| F2 | `cambiar_estado_cuenta(integer, varchar)` |
| F3 | `crear_cuenta(varchar, varchar, varchar, varchar, varchar, varchar, varchar)` |
| F4 | `en_mora(integer)` |
| F5 | `fn_actualizar_estado_prestamo(integer)` |
| F6 | `fn_recalcular_disponibles(integer)` |
| F7 | `fn_trg_recalcular_disponibles()` |
| F8 | `fn_trg_sincronizar_estado()` |
| F9 | `historial_lector(integer)` |
| F10 | `lector_activo(integer)` |
| F11 | `validar_prestamo()` |

### 6.2. Permisos de ejecución

| Rol | F1 | F2 | F3 | F4 | F5 | F6 | F7 | F8 | F9 | F10 | F11 |
|---|---|---|---|---|---|---|---|---|---|---|---|
| biblio_lector | — | — | — | — | — | — | — | — | — | — | — |
| biblio_bibliotecario | — | — | — | — | — | — | — | — | — | — | — |
| biblio_administrador | — | E | E | — | — | — | — | — | — | — | — |
| biblio_auditor | — | — | — | — | — | — | — | — | — | — | — |
| biblio_api | E | — | — | — | — | — | — | — | E | E | — |
| biblio_owner | E | E | E | E | E | E | E | E | E | E | E |

Las funciones internas del Hito 4 no se exponen directamente
a los perfiles funcionales.

Las funciones de trigger se ejecutan como consecuencia de
las operaciones que disparan los triggers correspondientes.

No se requiere conceder EXECUTE directo sobre estas funciones
a los usuarios que realizan dichas operaciones.

## 7. Matriz de permisos sobre procedimientos

| Identificador | Procedimiento y argumentos |
|---|---|
| P1 | `registrar_prestamo(integer, integer, date)` |
| P2 | `registrar_devolucion(integer, integer, varchar)` |

| Rol | P1 | P2 |
|---|---|---|
| biblio_lector | — | — |
| biblio_bibliotecario | E | E |
| biblio_administrador | — | — |
| biblio_auditor | — | — |
| biblio_api | — | — |
| biblio_owner | E | E |

Los dos procedimientos y las once funciones utilizan
`SECURITY DEFINER` y pertenecen a `biblio_owner`.

La ejecución de los procedimientos permite realizar
operaciones controladas sin conceder escritura directa
sobre las tablas de préstamos y devoluciones.

## 8. Decisiones de diseño solicitadas en S25

### 8.1. ¿Qué tablas escribe directamente el bibliotecario?

El bibliotecario puede insertar y actualizar información
autorizada en las tablas:

- `biblioteca.libro`.
- `biblioteca.ejemplares`.

Los permisos de escritura están limitados a los conjuntos
de columnas C3 y C4.

No puede insertar, actualizar ni eliminar directamente
registros de préstamos y devoluciones.

Estas operaciones se realizan mediante:

- `biblioteca.registrar_prestamo`.
- `biblioteca.registrar_devolucion`.

Los procedimientos aplican las reglas de negocio y permiten
la ejecución de los triggers del Hito 4.

El bibliotecario tampoco puede modificar directamente
las cuentas de usuario ni consultar sus hashes.

### 8.2. ¿Los cuatro reportes del Hito 2 son vistas?

Sí.

Los cuatro reportes se encuentran implementados como vistas
en `scripts/vistas-reportes.sql`:

1. `v_reporte_lectores_morosos`.
2. `v_reporte_lectores_que_mas_han_leido`.
3. `v_reporte_libros_mas_prestados`.
4. `v_reporte_prestamos_en_mora`.

El rol `biblio_auditor` recibe SELECT sobre estas cuatro vistas.

No necesita permisos SELECT sobre las tablas base.

Algunas vistas contienen información personal necesaria
para los reportes del proyecto. No deben considerarse
vistas completamente anonimizadas.

### 8.3. ¿Cómo consulta el lector su historial sin consultar
el historial de otros lectores?

El rol PostgreSQL `biblio_lector` puede consultar el catálogo,
pero no tiene acceso directo a las tablas de préstamos,
devoluciones o usuarios.

La consulta individual del historial se realiza mediante
la API de biblioteca.

Flujo:

1. El lector proporciona su correo y contraseña.
2. La API se conecta a PostgreSQL mediante `biblio_api`.
3. PostgreSQL valida las credenciales.
4. La API genera un token firmado que identifica al lector.
5. El lector solicita su historial mediante `/api/me/historial`.
6. La API verifica la firma del token.
7. La API obtiene el identificador del lector desde el token.
8. Se verifica que la cuenta continúe activa.
9. Se ejecuta `biblioteca.historial_lector` con dicho identificador.
10. Se devuelve el historial autorizado.

La API no utiliza un identificador enviado por el cliente
como parámetro para determinar el historial autorizado.

El aislamiento individual se aplica en la capa HTTP.

El rol técnico `biblio_api` puede ejecutar la función de
historial con distintos identificadores de lectores activos.
No existe aislamiento individual por lector a nivel de
la conexión PostgreSQL.

### 8.4. ¿Cómo lee la API el hash durante el login sin permitir
que los perfiles funcionales consulten los hashes?

Se adoptó una alternativa que evita entregar el hash a la API.

El rol `biblio_api` ejecuta:

`biblioteca.autenticar_lector(varchar, varchar)`

La función utiliza `SECURITY DEFINER` y verifica la contraseña
mediante `pgcrypto` dentro de PostgreSQL.

La función devuelve la identificación de la cuenta, su rol,
su estado y el resultado de la validación de la contraseña.

No devuelve el hash almacenado.

Ninguno de los cuatro perfiles funcionales ni el rol
`biblio_api` tiene permiso directo SELECT sobre la columna
`biblioteca.usuario.contrasena`.

El acceso interno necesario corresponde a `biblio_owner`,
un rol técnico sin capacidad de inicio de sesión.

Los superusuarios y administradores del servidor PostgreSQL
no están sujetos a estas restricciones funcionales.

### 8.5. ¿Qué perfiles puede crear el administrador?

El administrador puede crear cuentas correspondientes a:

- Lector.
- Bibliotecario.

No puede crear arbitrariamente cualquier perfil.

La creación se realiza mediante `biblioteca.crear_cuenta`.

El cambio de estado se realiza mediante
`biblioteca.cambiar_estado_cuenta`.

Estas funciones controlan las operaciones autorizadas
sin conceder escritura directa sobre `biblioteca.usuario`.

El rol PostgreSQL `biblio_administrador` no recibe privilegios
para crear roles PostgreSQL ni convertirse en superusuario.

## 9. Estrategia de creación y reutilización de roles

El script `scripts/roles.sql` utiliza el prefijo propio
`biblio_`, independiente de los prefijos s24_ y s25_
utilizados en los ejercicios anteriores.

La configuración crea los roles cuando no existen y
actualiza los atributos de los roles existentes.

Posteriormente configura los permisos correspondientes
a los objetos del esquema biblioteca.

Se utiliza esta estrategia en lugar de eliminar y recrear
incondicionalmente los roles.

Justificación:

- Los roles PostgreSQL son globales al servidor.
- Un rol puede ser propietario de objetos en varias bases.
- Eliminar un rol puede fallar debido a sus dependencias.
- La eliminación de roles puede afectar otras instalaciones.
- La reutilización evita destruir innecesariamente los roles
  utilizados por las bases de pruebas y restauración.

Esta es una diferencia deliberada respecto a la estrategia
de eliminación y recreación sugerida en el enunciado.

La configuración normal puede actualizar las contraseñas
globales de desarrollo.

Cuando los roles ya existen y solamente se desea configurar
una base compatible, se puede utilizar:

`configurar_roles_globales=off`

Esta opción omite el bloque de configuración global.

## 10. Contraseñas y conexión de la aplicación

Las contraseñas definidas en `scripts/roles.sql` corresponden
exclusivamente al entorno académico de desarrollo.

La API obtiene sus parámetros de conexión mediante
variables de entorno.

La conexión de la aplicación utiliza `biblio_api`.

No se utiliza el superusuario `curso` para atender
las solicitudes HTTP.

Las contraseñas reales, archivos .env, secretos de sesión
y respaldos no deben publicarse en el repositorio.

## 11. Evidencia de verificación de la matriz

La matriz se contrastó con los resultados obtenidos
en `curso_s25_pruebas` mediante consultas a:

- `information_schema.tables`.
- `information_schema.role_table_grants`.
- `information_schema.role_column_grants`.
- `pg_proc`.
- `pg_namespace`.
- `pg_roles`.
- `has_function_privilege`.

Objetos identificados:

| Objeto | Cantidad |
|---|---:|
| Roles del proyecto | 6 |
| Tablas | 6 |
| Vistas | 6 |
| Funciones | 11 |
| Procedimientos | 2 |
| Total de tablas, vistas y rutinas | 25 |
| Combinaciones rol-rutina verificadas | 78 |

La verificación confirmó los permisos por tabla y columna,
los permisos efectivos de ejecución de rutinas y la
propiedad técnica de las funciones y procedimientos.

## 12. Alcance

La matriz documenta los privilegios sobre tablas, vistas,
funciones y procedimientos del esquema biblioteca.

Los permisos auxiliares sobre esquemas y secuencias se
configuran en `scripts/roles.sql`.

La matriz no representa todos los permisos existentes
en otros esquemas del servidor PostgreSQL.

La documentación se consolidó después de implementar
y validar los permisos. Por tanto, representa la
configuración comprobada y no una matriz formal elaborada
antes de escribir el SQL.

Esta implementación corresponde a un laboratorio académico
y no constituye una auditoría integral de seguridad.