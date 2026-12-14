import { useState, useEffect } from 'react';
import { html } from '../components/html.js';
import { apiFetch } from '../api/cliente.js';
import { Alerta } from '../components/UI.js';
import { IconoLibro, IconoOjo } from '../components/Iconos.js';

export function Login({ alEntrar, avisoInicial }) {
  const [correo, setCorreo] = useState('');
  const [contrasena, setContrasena] = useState('');
  const [mostrarClave, setMostrarClave] = useState(false);
  const [error, setError] = useState(avisoInicial || '');
  const [cargando, setCargando] = useState(false);

  useEffect(() => {
    if (avisoInicial) setError(avisoInicial);
  }, [avisoInicial]);

  async function manejarSubmit(e) {
    e.preventDefault();
    setError('');
    setCargando(true);
    try {
      const datos = await apiFetch('/login', {
        method: 'POST',
        body: { correo: correo.trim(), contrasena },
      });
      alEntrar({ token: datos.token, perfil: datos.perfil, correo: correo.trim() });
    } catch (err) {
      setError(err.message);
    } finally {
      setCargando(false);
    }
  }

  return html`
    <div className="login-shell">
      <header className="masthead">
        <div className="masthead-inner">
          <div className="masthead-brand">
            <span className="masthead-mark"><${IconoLibro} size=${18} /></span>
            <div>
              <h1 className="masthead-title">Biblioteca</h1>
              <p className="masthead-edition">Catálogo y Circulación</p>
            </div>
          </div>
          <a className="masthead-link" href="/docs" target="_blank" rel="noreferrer">
            Documentación OpenAPI (/docs)
          </a>
        </div>
      </header>

      <main className="login-main">
        <div className="login-intro">
          <span className="login-kicker">Portal institucional</span>
          <h1>Gestión bibliotecaria y circulación</h1>
          <p>
            Consulta el catálogo, administra lectores y préstamos o revisa reportes de auditoría
            según el perfil asignado a tu cuenta.
          </p>
        </div>

        <section className="login-portal-card">
          <h2>Acceso al sistema</h2>
          <p className="login-portal-sub">Ingresa tu correo electrónico y contraseña.</p>

          <${Alerta} error=${error} alCerrar=${() => setError('')} />

          <form onSubmit=${manejarSubmit} className="form-stack">
            <div className="field">
              <label htmlFor="login-correo">Correo electrónico</label>
              <input
                id="login-correo"
                type="email"
                value=${correo}
                onChange=${(e) => setCorreo(e.target.value)}
                placeholder="correo@biblioteca.edu.co"
                required
                autoFocus
              />
            </div>

            <div className="field">
              <label htmlFor="login-contrasena">Contraseña</label>
              <div className="password-wrap">
                <input
                  id="login-contrasena"
                  type=${mostrarClave ? 'text' : 'password'}
                  value=${contrasena}
                  onChange=${(e) => setContrasena(e.target.value)}
                  required
                />
                <button
                  type="button"
                  className="password-toggle"
                  onClick=${() => setMostrarClave((v) => !v)}
                  aria-label=${mostrarClave ? 'Ocultar contraseña' : 'Mostrar contraseña'}
                >
                  <${IconoOjo} abierto=${mostrarClave} />
                </button>
              </div>
            </div>

            <button type="submit" className="primary" style=${{ width: '100%', marginTop: '0.25rem' }} disabled=${cargando}>
              ${cargando ? 'Verificando acceso...' : 'Iniciar sesión'}
            </button>
          </form>
        </section>

        <section className="login-roles-strip" aria-label="Perfiles del sistema">
          <div className="login-role-box">
            <strong>Bibliotecario</strong>
            <span>Catálogo de libros, lectores, préstamos y devoluciones.</span>
          </div>
          <div className="login-role-box">
            <strong>Lector</strong>
            <span>Búsqueda en catálogo y bitácora personal de préstamos.</span>
          </div>
          <div className="login-role-box">
            <strong>Auditor</strong>
            <span>Dossier de reportes de circulación y avisos de mora.</span>
          </div>
          <div className="login-role-box">
            <strong>Administrador</strong>
            <span>Alta y control de estado de cuentas del sistema.</span>
          </div>
        </section>
      </main>
    </div>
  `;
}
