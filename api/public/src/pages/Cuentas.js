import { useState, useEffect, useCallback } from 'react';
import { html } from '../components/html.js';
import { Alerta, BadgeEstado, BandaModulo, EstadoVacio } from '../components/UI.js';
import { Drawer } from '../components/Modal.js';

const FORM_VACIO = {
  correo: '',
  contrasena: '',
  nombres: '',
  apellidos: '',
  documento: '',
  telefono: '',
  perfil: 'bibliotecario',
};

export function Cuentas({ api }) {
  const [cuentas, setCuentas] = useState([]);
  const [cargando, setCargando] = useState(true);
  const [error, setError] = useState('');
  const [ok, setOk] = useState('');

  const [drawerCrear, setDrawerCrear] = useState(false);
  const [form, setForm] = useState(FORM_VACIO);
  const [errorForm, setErrorForm] = useState('');
  const [creando, setCreando] = useState(false);
  const [actualizandoId, setActualizandoId] = useState(null);

  const cargar = useCallback(async () => {
    setCargando(true);
    setError('');
    try {
      const datos = await api('/cuentas');
      setCuentas(datos);
    } catch (err) {
      setError(err.message);
    } finally {
      setCargando(false);
    }
  }, [api]);

  useEffect(() => {
    cargar();
  }, [cargar]);

  function abrirCrear() {
    setErrorForm('');
    setForm(FORM_VACIO);
    setDrawerCrear(true);
  }

  async function crearCuenta(e) {
    e.preventDefault();
    setErrorForm('');
    setCreando(true);
    try {
      const nueva = await api('/cuentas', {
        method: 'POST',
        body: {
          correo: form.correo.trim(),
          contrasena: form.contrasena,
          nombres: form.nombres.trim(),
          apellidos: form.apellidos.trim(),
          documento: form.documento.trim(),
          telefono: form.telefono.trim() || null,
          perfil: form.perfil,
        },
      });
      setOk(`Cuenta creada para ${nueva.correo} (${nueva.perfil}).`);
      setDrawerCrear(false);
      setForm(FORM_VACIO);
      await cargar();
    } catch (err) {
      setErrorForm(err.message);
    } finally {
      setCreando(false);
    }
  }

  async function cambiarEstado(cuenta, nuevoEstado) {
    setError('');
    setOk('');
    setActualizandoId(cuenta.id);
    try {
      const actualizada = await api(`/cuentas/${cuenta.id}`, {
        method: 'PATCH',
        body: { estado: nuevoEstado },
      });
      setCuentas((prev) => prev.map((c) => (c.id === actualizada.id ? actualizada : c)));
      setOk(`Cuenta #${actualizada.id} actualizada a ${actualizada.estado}.`);
    } catch (err) {
      setError(err.message);
    } finally {
      setActualizandoId(null);
    }
  }

  const activas = cuentas.filter((c) => c.estado === 'activo').length;
  const bibliotecarios = cuentas.filter((c) => c.perfil === 'bibliotecario').length;
  const lectores = cuentas.filter((c) => c.perfil === 'lector').length;

  return html`
    <div>
      <${BandaModulo}
        titulo="Administración de cuentas"
        resumen=${[
          { valor: cuentas.length, etiqueta: 'cuentas totales' },
          { valor: activas, etiqueta: 'activas', tono: 'ok' },
          { valor: bibliotecarios, etiqueta: 'bibliotecarios', tono: 'prussian' },
          { valor: lectores, etiqueta: 'lectores' },
        ]}
        acciones=${html`
          <button type="button" onClick=${cargar} disabled=${cargando}>Recargar</button>
          <button type="button" className="primary" onClick=${abrirCrear}>+ Nueva cuenta</button>
        `}
      />

      <${Alerta} error=${error} ok=${ok} alCerrar=${() => { setError(''); setOk(''); }} />

      <div className="sheet">
        <div className="sheet-header">
          <h3>Directorio de usuarios y perfiles</h3>
          <span className="muted" style=${{ fontSize: '0.82rem' }}>
            Solo cuentas de bibliotecario y lector admiten cambio de estado
          </span>
        </div>

        ${cargando
          ? html`<div className="sheet-body"><${EstadoVacio} texto="Cargando cuentas..." /></div>`
          : cuentas.length === 0
            ? html`<div className="sheet-body"><${EstadoVacio} texto="No hay cuentas registradas." /></div>`
            : html`
              <div className="table-wrap">
                <table>
                  <thead>
                    <tr>
                      <th className="num">ID</th>
                      <th>Correo</th>
                      <th>Perfil</th>
                      <th>Nombre</th>
                      <th>Documento</th>
                      <th>Teléfono</th>
                      <th>Estado</th>
                      <th>Cambiar estado</th>
                    </tr>
                  </thead>
                  <tbody>
                    ${cuentas.map((c) => {
                      const administrable = c.perfil === 'bibliotecario' || c.perfil === 'lector';
                      return html`
                        <tr key=${c.id}>
                          <td className="num">${c.id}</td>
                          <td className="cell-strong">${c.correo}</td>
                          <td><span className="badge badge-info">${c.perfil}</span></td>
                          <td>${c.nombres} ${c.apellidos}</td>
                          <td className="mono">${c.documento}</td>
                          <td className="mono">${c.telefono || html`<span className="muted">—</span>`}</td>
                          <td><${BadgeEstado} valor=${c.estado} /></td>
                          <td>
                            ${administrable
                              ? html`
                                <select
                                  className="inline-select"
                                  value=${c.estado}
                                  disabled=${actualizandoId === c.id}
                                  onChange=${(e) => cambiarEstado(c, e.target.value)}
                                >
                                  <option value="activo">activo</option>
                                  <option value="inactivo">inactivo</option>
                                  <option value="suspendido">suspendido</option>
                                </select>
                              `
                              : html`<span className="muted">No administrable</span>`}
                          </td>
                        </tr>
                      `;
                    })}
                  </tbody>
                </table>
              </div>
            `}
      </div>

      ${drawerCrear && html`
        <${Drawer}
          titulo="Crear nueva cuenta"
          alCerrar=${() => setDrawerCrear(false)}
          footer=${html`
            <button type="button" onClick=${() => setDrawerCrear(false)} disabled=${creando}>Cancelar</button>
            <button type="submit" form="form-cuenta" className="primary" disabled=${creando}>
              ${creando ? 'Creando...' : 'Crear cuenta'}
            </button>
          `}
        >
          <${Alerta} error=${errorForm} alCerrar=${() => setErrorForm('')} />
          <form id="form-cuenta" onSubmit=${crearCuenta} className="form-stack">
            <div className="field">
              <label>Correo</label>
              <input
                type="email"
                value=${form.correo}
                onChange=${(e) => setForm({ ...form, correo: e.target.value })}
                required
              />
            </div>
            <div className="field">
              <label>Contraseña</label>
              <input
                type="password"
                value=${form.contrasena}
                onChange=${(e) => setForm({ ...form, contrasena: e.target.value })}
                required
              />
              <small>Mínimo 8 caracteres.</small>
            </div>
            <div className="field">
              <label>Nombres</label>
              <input
                type="text"
                value=${form.nombres}
                onChange=${(e) => setForm({ ...form, nombres: e.target.value })}
                required
              />
            </div>
            <div className="field">
              <label>Apellidos</label>
              <input
                type="text"
                value=${form.apellidos}
                onChange=${(e) => setForm({ ...form, apellidos: e.target.value })}
                required
              />
            </div>
            <div className="form-grid">
              <div className="field">
                <label>Documento</label>
                <input
                  type="text"
                  value=${form.documento}
                  onChange=${(e) => setForm({ ...form, documento: e.target.value })}
                  required
                />
              </div>
              <div className="field">
                <label>Teléfono</label>
                <input
                  type="text"
                  value=${form.telefono}
                  onChange=${(e) => setForm({ ...form, telefono: e.target.value })}
                />
              </div>
            </div>
            <div className="field">
              <label>Perfil</label>
              <select value=${form.perfil} onChange=${(e) => setForm({ ...form, perfil: e.target.value })}>
                <option value="bibliotecario">bibliotecario</option>
                <option value="lector">lector</option>
              </select>
            </div>
          </form>
        <//>
      `}
    </div>
  `;
}
