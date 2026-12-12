// Traducción de errores de PostgreSQL (SQLSTATE) a códigos HTTP.
const porCodigo = {
  '23505': [409, 'Ya existe un registro con ese valor'],                          // unique_violation
  '23503': [409, 'El registro se relaciona con otro que no existe o que lo usa'], // foreign_key_violation
  '23514': [400, 'Un valor no cumple una regla de la tabla'],                     // check_violation
  '23502': [400, 'Falta un dato obligatorio'],                                    // not_null_violation
  '22P02': [400, 'Un valor no tiene el formato esperado'],                        // invalid_text_representation
  '22001': [400, 'Un texto es más largo de lo permitido'],                        // string_data_right_truncation
  '22007': [400, 'Una fecha no tiene el formato esperado'],                       // invalid_datetime_format
  '22023': [400, 'Parámetro inválido'],                                           // invalid_parameter_value
  '42501': [403, 'El rol de la base de datos no tiene permiso'],                  // insufficient_privilege
  'P0002': [404, 'No se encontró el registro solicitado'],                        // no_data_found
};

export function manejarError(err, req, res, _next) {
  if (err.type === 'entity.parse.failed') {
    return res.status(400).json({ error: 'El cuerpo no es un JSON válido' });
  }
  if (err.code === 'P0001') {
    return res.status(422).json({ error: err.message });
  }
  const conocido = porCodigo[err.code];
  if (conocido) {
    const [estado, mensaje] = conocido;
    // Evitar exponer filas completas ("Failing row contains (...)"), que pueden incluir hashes
    const detalle = err.detail && !err.detail.startsWith('Failing row contains')
      ? err.detail
      : err.message;
    return res.status(estado).json({ error: mensaje, detalle });
  }
  console.error(err);
  res.status(500).json({ error: 'Error interno del servidor' });
}
