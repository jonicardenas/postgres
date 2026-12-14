import { useState, useEffect, useCallback } from 'react';
import { html } from '../components/html.js';
import { Alerta, BandaModulo, EstadoVacio } from '../components/UI.js';

const REPORTES = [
  {
    id: 'top-libros',
    titulo: 'Libros más prestados',
    descripcion: 'Top 20 de títulos con mayor cantidad de préstamos (incluyendo empates).',
    columnas: [
      { clave: 'id_libro', etiqueta: 'ID libro', num: true },
      { clave: 'titulo', etiqueta: 'Título', strong: true },
      { clave: 'autor', etiqueta: 'Autor' },
      { clave: 'prestamos', etiqueta: 'Préstamos', num: true },
    ],
  },
  {
    id: 'lectores-que-mas-leen',
    titulo: 'Lectores que más leen',
    descripcion: 'Lectores con mayor número de préstamos devueltos.',
    columnas: [
      { clave: 'id_usuario', etiqueta: 'ID usuario', num: true },
      { clave: 'nombres', etiqueta: 'Nombres', strong: true },
      { clave: 'apellidos', etiqueta: 'Apellidos', strong: true },
      { clave: 'total_libros_leidos', etiqueta: 'Libros leídos', num: true },
    ],
  },
  {
    id: 'morosos',
    titulo: 'Lectores morosos',
    descripcion: 'Lectores con al menos un préstamo vencido sin devolución.',
    columnas: [
      { clave: 'documento', etiqueta: 'Documento', mono: true },
      { clave: 'nombres', etiqueta: 'Nombres', strong: true },
      { clave: 'apellidos', etiqueta: 'Apellidos', strong: true },
      { clave: 'correo', etiqueta: 'Correo' },
      { clave: 'telefono', etiqueta: 'Teléfono', mono: true },
    ],
  },
  {
    id: 'avisos-mora',
    titulo: 'Avisos de mora',
    descripcion: 'Detalle de préstamos vencidos con datos de contacto y días de atraso.',
    columnas: [
      { clave: 'lector', etiqueta: 'Lector', strong: true },
      { clave: 'correo', etiqueta: 'Correo' },
      { clave: 'telefono', etiqueta: 'Teléfono', mono: true },
      { clave: 'titulo', etiqueta: 'Título' },
      { clave: 'fecha_vencimiento', etiqueta: 'Vencimiento', mono: true },
      { clave: 'dias_mora', etiqueta: 'Días de mora', num: true },
    ],
  },
];

export function Reportes({ api }) {
  const [activo, setActivo] = useState(REPORTES[0].id);
  const [filas, setFilas] = useState([]);
  const [cargando, setCargando] = useState(true);
  const [error, setError] = useState('');

  const reporteActual = REPORTES.find((r) => r.id === activo);

  const cargar = useCallback(async (nombre) => {
    setCargando(true);
    setError('');
    try {
      const datos = await api(`/reportes/${encodeURIComponent(nombre)}`);
      setFilas(datos);
    } catch (err) {
      setError(err.message);
      setFilas([]);
    } finally {
      setCargando(false);
    }
  }, [api]);

  useEffect(() => {
    cargar(activo);
  }, [activo, cargar]);

  return html`
    <div>
      <${BandaModulo}
        titulo="Dossier de auditoría"
        resumen=${[
          { valor: REPORTES.length, etiqueta: 'informes autorizados', tono: 'prussian' },
          { valor: filas.length, etiqueta: 'registros en informe actual' },
        ]}
        acciones=${html`
          <button type="button" onClick=${() => cargar(activo)} disabled=${cargando}>
            Actualizar informe
          </button>
        `}
      />

      <${Alerta} error=${error} alCerrar=${() => setError('')} />

      <div className="dossier-grid">
        <nav className="dossier-toc" aria-label="Índice de reportes">
          <div className="dossier-toc-title">Índice de vistas</div>
          ${REPORTES.map((rep) => html`
            <button
              key=${rep.id}
              type="button"
              className=${`toc-btn ${rep.id === activo ? 'activo' : ''}`}
              onClick=${() => setActivo(rep.id)}
            >
              <span className="toc-btn-title">${rep.titulo}</span>
              <span className="toc-btn-desc">${rep.descripcion}</span>
            </button>
          `)}
        </nav>

        <section className="sheet">
          <div className="sheet-header">
            <div>
              <h3>${reporteActual.titulo}</h3>
              <div className="muted" style=${{ fontSize: '0.82rem', marginTop: '0.15rem' }}>
                ${reporteActual.descripcion}
              </div>
            </div>
            <span className="meta-pill">${filas.length} filas</span>
          </div>

          ${cargando
            ? html`<div className="sheet-body"><${EstadoVacio} texto="Consultando vista de auditoría..." /></div>`
            : filas.length === 0
              ? html`<div className="sheet-body"><${EstadoVacio} texto="Sin registros en este reporte." /></div>`
              : html`
                <div className="table-wrap">
                  <table>
                    <thead>
                      <tr>
                        ${reporteActual.columnas.map((col) => html`
                          <th key=${col.clave} className=${col.num ? 'num' : ''}>${col.etiqueta}</th>
                        `)}
                      </tr>
                    </thead>
                    <tbody>
                      ${filas.map((fila, idx) => html`
                        <tr key=${idx}>
                          ${reporteActual.columnas.map((col) => {
                            const cls = [
                              col.num ? 'num' : '',
                              col.mono ? 'mono' : '',
                              col.strong ? 'cell-strong' : '',
                            ].filter(Boolean).join(' ');
                            const val = fila[col.clave];
                            return html`
                              <td key=${col.clave} className=${cls}>
                                ${val ?? html`<span className="muted">—</span>`}
                              </td>
                            `;
                          })}
                        </tr>
                      `)}
                    </tbody>
                  </table>
                </div>
              `}
        </section>
      </div>
    </div>
  `;
}
