// S25, parte A5: Node.js contra PostgreSQL con roles no superusuario.
// Uso (desde postgres/): docker compose exec node node /usr/src/s25/probar-roles.js
// Para repetir con los conteos iniciales, recargar S25-salas.sql y S25-roles.sql.
import pg from 'pg';

// Usuario y contraseña van explícitos para no heredar PGUSER=curso del contenedor.
function cliente(usuario, clave) {
  return new pg.Client({
    host: process.env.PGHOST ?? 'localhost',
    port: Number(process.env.PGPORT ?? 5432),
    database: process.env.PGDATABASE ?? 'curso',
    user: usuario,
    password: clave,
    options: '-c search_path=salas',
  });
}

// Corre una consulta y muestra si pasó o qué error dio la base
async function probar(db, descripcion, sql, parametros = []) {
  try {
    const r = await db.query(sql, parametros);
    console.log(`  ✔ ${descripcion}: ${r.rowCount ?? 0} fila(s)`);
  } catch (err) {
    console.log(`  ✘ ${descripcion}: [${err.code}] ${err.message}`);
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
  } catch (err) {
    console.log(`\n${usuario}: no se pudo conectar (${err.message})`);
    continue;
  }
  const { rows: [yo] } = await db.query(
    'SELECT current_user, rolsuper FROM pg_roles WHERE rolname = current_user');
  console.log(`\n${yo.current_user} (superusuario: ${yo.rolsuper ? 'sí' : 'no'})`);

  await probar(db, 'leer la agenda', 'SELECT * FROM agenda');
  await probar(db, 'leer correos de estudiantes', 'SELECT correo FROM estudiante');
  await probar(db, 'ver el uso de las salas', 'SELECT * FROM uso_salas');
  // Los datos del cliente van como parámetros ($1, $2...), nunca pegados al SQL
  await probar(db, 'reservar por procedimiento',
    "CALL reservar($1, $2, dia(5) + time '15:00', dia(5) + time '16:00', $3)",
    ['2610003', 2, 3]);
  await probar(db, 'insertar una reserva directo',
    `INSERT INTO reserva (id_sala, codigo, inicio, fin, asistentes)
     VALUES ($1, $2, dia(5) + time '17:00', dia(5) + time '18:00', $3)`,
    [2, '2610003', 3]);
  await probar(db, 'borrar las reservas', 'DELETE FROM reserva');

  await db.end();
}
