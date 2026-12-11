// S25, parte A5: Node.js contra PostgreSQL con roles no superusuario.
// Cada prueba usa un SAVEPOINT y revierte sus cambios.
// Las credenciales se especifican por perfil, nunca se usa curso.

import pg from 'pg';

function cliente(usuario, clave) {
  return new pg.Client({
    host: process.env.PGHOST ?? 'localhost',
    port: Number(process.env.PGPORT ?? 5432),
    database: process.env.PGDATABASE ?? 'curso',
    user: usuario,
    password: clave,
    options: '-c search_path=salas,pg_temp',
  });
}

async function probar(db, descripcion, sql, parametros = []) {
  await db.query('SAVEPOINT prueba');

  try {
    const r = await db.query(sql, parametros);
    console.log(`  ✔ ${descripcion}: ${r.rowCount ?? 0} fila(s)`);
  } catch (err) {
    console.log(`  ✘ ${descripcion}: [${err.code}] ${err.message}`);
  } finally {
    await db.query('ROLLBACK TO SAVEPOINT prueba');
    await db.query('RELEASE SAVEPOINT prueba');
  }
}

const roles = [
  ['s25_estudiante', 'estudiante2026'],
  ['s25_coordinacion', 'coordinacion2026'],
  ['s25_auditor', 'auditor2026'],
];

for (const [usuario, clave] of roles) {
  const db = cliente(usuario, clave);

  try {
    await db.connect();
    await db.query('BEGIN');

    const { rows: [yo] } = await db.query(
      `SELECT current_user,
              (SELECT rolsuper FROM pg_roles
               WHERE rolname = current_user) AS rolsuper`
    );

    console.log(`\n${yo.current_user} (superusuario: ${yo.rolsuper ? 'sí' : 'no'})`);

    await probar(db, 'leer la agenda',
      'SELECT * FROM agenda');

    await probar(db, 'leer correos de estudiantes',
      'SELECT correo FROM estudiante');

    await probar(db, 'ver el uso de las salas',
      'SELECT * FROM uso_salas');

    await probar(db, 'reservar por procedimiento',
      `CALL reservar(
         $1, $2,
         dia(5) + time '15:00',
         dia(5) + time '16:00',
         $3
       )`,
      ['2610003', 2, 3]);

    await probar(db, 'insertar una reserva directamente',
      `INSERT INTO reserva
         (id_sala, codigo, inicio, fin, asistentes)
       VALUES
         ($1, $2,
          CURRENT_DATE + 7 + time '17:00',
          CURRENT_DATE + 7 + time '18:00',
          $3)`,
      [2, '2610003', 3]);

    await probar(db, 'borrar las reservas',
      'DELETE FROM reserva');

    await db.query('ROLLBACK');
    console.log('  Transacción revertida: sin cambios permanentes.');

  } catch (err) {
    console.log(`\n${usuario}: error de conexión o ejecución (${err.code ?? ''}) ${err.message}`);

    try {
      await db.query('ROLLBACK');
    } catch {
      // La conexión puede haberse cerrado antes del ROLLBACK.
    }
  } finally {
    await db.end().catch(() => {});
  }
}
