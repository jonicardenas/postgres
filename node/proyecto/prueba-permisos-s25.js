import pg from 'pg';

const db = new pg.Client({
    host: process.env.PGHOST,
    port: Number(process.env.PGPORT),
    database: process.env.PGDATABASE,
    user: process.env.PGUSER,
    password: process.env.PGPASSWORD,
    options: '-c timezone=America/Bogota'
});

try {
    await db.connect();

    console.log('\n========== 1. Permisos de catálogo ==========');

    const permisos = await db.query(`
        SELECT column_name
        FROM information_schema.column_privileges
        WHERE grantee = current_user
          AND table_schema = 'biblioteca'
          AND table_name = 'libro'
          AND privilege_type = 'SELECT'
        ORDER BY column_name
    `);

    console.table(permisos.rows);

    if (permisos.rows.length > 0) {
        const columnas = permisos.rows
            .map(row => '"' + row.column_name.replaceAll('"', '""') + '"')
            .join(', ');

        const catalogo = await db.query(
            `SELECT ${columnas} FROM biblioteca.libro LIMIT 3`
        );

        console.log('\nPrimeros tres libros:');
        console.table(catalogo.rows);
    }

    console.log('\n========== 2. Función de autenticación ==========');

    const cuenta = await db.query(
        'SELECT * FROM biblioteca.autenticar_lector($1, $2)',
        [
            'santiago.rodriguez@correo-ejemplo.edu.co',
            'clave-incorrecta-de-prueba'
        ]
    );

    console.table(cuenta.rows);

    if (
        cuenta.rowCount !== 1 ||
        cuenta.rows[0].clave_valida !== false
    ) {
        throw new Error('La autenticacion no rechazo correctamente la clave incorrecta.');
    }

    const camposEsperados = [
        'id_usuario',
        'nombre_rol',
        'estado',
        'clave_valida'
    ];

    const camposRecibidos = cuenta.fields.map(campo => campo.name);

    if (
        JSON.stringify(camposRecibidos) !==
        JSON.stringify(camposEsperados)
    ) {
        throw new Error('La funcion devuelve campos inesperados.');
    }

    console.log('CORRECTO: clave incorrecta rechazada.');
    console.log('CORRECTO: no se devuelven hashes.');

    const anterior = await db.query(`
        SELECT to_regprocedure(
            'biblioteca.cuenta_para_login(character varying)'
        ) IS NULL AS eliminada
    `);

    if (!anterior.rows[0].eliminada) {
        throw new Error('La funcion antigua todavia existe.');
    }

    console.log('CORRECTO: funcion antigua eliminada.');

    console.log('\n========== 3. Función de historial ==========');

    const historial = await db.query(
        'SELECT * FROM biblioteca.historial_lector($1)',
        [2]
    );

    console.log('Registros encontrados:', historial.rowCount);
    console.table(historial.rows);

} catch (error) {
    console.error('\nERROR:', error.message);
    process.exitCode = 1;
} finally {
    await db.end().catch(() => {});
}
