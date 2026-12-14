import { useState, useEffect, useCallback } from 'react';
import { html } from '../components/html.js';
import { Alerta, BadgeEstado, BandaModulo, EstadoVacio } from '../components/UI.js';

export function MisPrestamos({ api }) {
  const [prestamos, setPrestamos] = useState([]);
  const [cargando, setCargando] = useState(true);
  const [error, setError] = useState('');

  const cargar = useCallback(async () => {
    setCargando(true);
    setError('');
    try {
      const datos = await api('/mis-prestamos');
      setPrestamos(datos);
    } catch (err) {
      setError(err.message);
    } finally {
      setCargando(false);
    }
  }, [api]);

  useEffect(() => {
    cargar();
  }, [cargar]);

  const activos = prestamos.filter((p) => p.estado_prestamo === 'activo').length;
  const vencidos = prestamos.filter((p) => p.estado_prestamo === 'vencido').length;
  const devueltos = prestamos.filter((p) => p.estado_prestamo === 'devuelto').length;

  return html`
    <div>
      <${BandaModulo}
        titulo="Mi bitácora de préstamos"
        resumen=${[
          { valor: prestamos.length, etiqueta: 'préstamos' },
          { valor: activos, etiqueta: 'en curso', tono: 'ok' },
          { valor: vencidos, etiqueta: 'vencidos', tono: vencidos > 0 ? 'danger' : '' },
          { valor: devueltos, etiqueta: 'devueltos' },
        ]}
        acciones=${html`
          <button type="button" onClick=${cargar} disabled=${cargando}>
            Actualizar
          </button>
        `}
      />

      <${Alerta} error=${error} alCerrar=${() => setError('')} />

      ${cargando
        ? html`<${EstadoVacio} texto="Cargando historial personal..." />`
        : prestamos.length === 0
          ? html`<${EstadoVacio} texto="No tienes préstamos registrados." />`
          : html`
            <div className="reading-list">
              ${prestamos.map((p) => html`
                <article key=${p.id_prestamo} className=${`reading-item estado-${p.estado_prestamo || 'activo'}`}>
                  <div>
                    <h3 className="reading-title">${p.titulo}</h3>
                    <div className="reading-dates">
                      <span className="mono">Préstamo #${p.id_prestamo}</span>
                      <span><strong>Retiro:</strong> <span className="mono">${p.fecha_prestamo}</span></span>
                      <span><strong>Vencimiento:</strong> <span className="mono">${p.fecha_vencimiento}</span></span>
                      ${p.fecha_devolucion && html`
                        <span><strong>Devolución:</strong> <span className="mono">${p.fecha_devolucion}</span></span>
                      `}
                    </div>
                  </div>
                  <div className="actions-row">
                    <${BadgeEstado} valor=${p.estado_prestamo} />
                    ${p.estado_devolucion && html`<${BadgeEstado} valor=${p.estado_devolucion} />`}
                  </div>
                </article>
              `)}
            </div>
          `}
    </div>
  `;
}
