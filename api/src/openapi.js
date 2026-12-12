// Documentación OpenAPI 3 armada con swagger-jsdoc y servida con Scalar en /docs.
import swaggerJSDoc from 'swagger-jsdoc';
import { fileURLToPath } from 'node:url';

const archivos = [
  fileURLToPath(new URL('./auth.js', import.meta.url)),
  fileURLToPath(new URL('./rutas/*.js', import.meta.url)),
];

const error = {
  type: 'object',
  properties: {
    error: { type: 'string' },
    detalle: { type: 'string' },
  },
};

function respuesta(descripcion) {
  return {
    description: descripcion,
    content: { 'application/json': { schema: { $ref: '#/components/schemas/Error' } } },
  };
}

export const especificacion = swaggerJSDoc({
  definition: {
    openapi: '3.0.3',
    info: {
      title: 'API de la biblioteca (Proyecto · Hito 5)',
      version: '1.0.0',
      description:
        'API REST del proyecto sobre el esquema `biblioteca`. ' +
        'Para probar: `POST /login` con `bibliotecario@biblioteca.edu.co`, ' +
        '`admin@biblioteca.edu.co`, `auditor@biblioteca.edu.co` (contraseña `biblioteca2026`) ' +
        'o `valentina.lopez@correo-ejemplo.edu.co` (contraseña `1000000003`); ' +
        'copiar el token y usarlo como Bearer en las demás peticiones.',
    },
    servers: [{ url: '/' }],
    security: [{ token: [] }],
    components: {
      securitySchemes: {
        token: { type: 'http', scheme: 'bearer' },
      },
      parameters: {
        Isbn: {
          in: 'path', name: 'isbn', required: true,
          schema: { type: 'string' }, example: '9780000000001',
        },
      },
      schemas: {
        Error: error,
        Libro: {
          type: 'object',
          required: ['isbn', 'titulo', 'autor'],
          properties: {
            id: { type: 'integer', readOnly: true },
            isbn: { type: 'string', example: '9780000000099' },
            titulo: { type: 'string', example: 'La vorágine' },
            autor: { type: 'string', example: 'José Eustasio Rivera' },
            editorial: { type: 'string', nullable: true, example: 'Planeta' },
            anio_publicacion: { type: 'integer', nullable: true, example: 1924 },
            categoria: { type: 'string', nullable: true, example: 'Novela' },
            ejemplares_disponibles: { type: 'integer', readOnly: true },
            ejemplares: {
              type: 'integer',
              writeOnly: true,
              description: 'Ejemplares iniciales disponibles a registrar (opcional)',
              example: 2,
            },
          },
        },
        Lector: {
          type: 'object',
          required: ['documento', 'nombres', 'apellidos', 'correo'],
          properties: {
            id: { type: 'integer', readOnly: true },
            documento: { type: 'string', example: '1000000099' },
            nombres: { type: 'string', example: 'Laura' },
            apellidos: { type: 'string', example: 'Ríos Castaño' },
            correo: { type: 'string', example: 'laura.rios@correo-ejemplo.edu.co' },
            telefono: { type: 'string', nullable: true, example: '3001000099' },
            estado: { type: 'string', readOnly: true },
            en_mora: { type: 'boolean', readOnly: true },
          },
        },
        Prestamo: {
          type: 'object',
          properties: {
            id: { type: 'integer' },
            id_usuario: { type: 'integer' },
            id_libro: { type: 'integer' },
            fecha_prestamo: { type: 'string', format: 'date' },
            fecha_vencimiento: { type: 'string', format: 'date' },
            estado_prestamo: { type: 'string' },
            fecha_devolucion: { type: 'string', format: 'date', nullable: true },
            estado_devolucion: { type: 'string', nullable: true },
          },
        },
        Cuenta: {
          type: 'object',
          properties: {
            id: { type: 'integer' },
            correo: { type: 'string' },
            perfil: { type: 'string' },
            nombres: { type: 'string' },
            apellidos: { type: 'string' },
            documento: { type: 'string' },
            telefono: { type: 'string', nullable: true },
            estado: { type: 'string', enum: ['activo', 'inactivo', 'suspendido'] },
          },
        },
      },
      responses: {
        Invalido: respuesta('Datos inválidos (400)'),
        NoAutenticado: respuesta('Falta iniciar sesión o las credenciales no son válidas (401)'),
        Prohibido: respuesta('El perfil no puede hacer esta operación (403)'),
        NoEncontrado: respuesta('No existe el recurso solicitado (404)'),
        Conflicto: respuesta('Choca con datos existentes: clave repetida o en uso (409)'),
        ReglaNegocio: respuesta('Viola una regla de negocio de la base de datos (422)'),
      },
    },
  },
  apis: archivos,
});
