import { useState, useCallback } from 'react';
import { html } from './components/html.js';
import { apiFetch, leerSesion, guardarSesion, limpiarSesion } from './api/cliente.js';
import { Layout } from './components/Layout.js';
import { Login } from './pages/Login.js';
import { Libros } from './pages/Libros.js';
import { Lectores } from './pages/Lectores.js';
import { Prestamos } from './pages/Prestamos.js';
import { MisPrestamos } from './pages/MisPrestamos.js';
import { Reportes } from './pages/Reportes.js';
import { Cuentas } from './pages/Cuentas.js';

const VISTAS_POR_PERFIL = {
  lector: [
    { id: 'catalogo', etiqueta: 'Catálogo', grupo: 'Consulta', titulo: 'Catálogo de libros' },
    { id: 'mis-prestamos', etiqueta: 'Mis préstamos', grupo: 'Cuenta', titulo: 'Mis préstamos' },
  ],
  bibliotecario: [
    { id: 'libros', etiqueta: 'Libros', grupo: 'Catálogo', titulo: 'Gestión de libros' },
    { id: 'lectores', etiqueta: 'Lectores', grupo: 'Usuarios', titulo: 'Gestión de lectores' },
    { id: 'prestamos', etiqueta: 'Préstamos', grupo: 'Circulación', titulo: 'Préstamos y devoluciones' },
  ],
  auditor: [
    { id: 'reportes', etiqueta: 'Reportes', grupo: 'Auditoría', titulo: 'Reportes del sistema' },
  ],
  administrador: [
    { id: 'cuentas', etiqueta: 'Cuentas', grupo: 'Administración', titulo: 'Administración de cuentas' },
  ],
};

export function App() {
  const [sesion, setSesion] = useState(leerSesion);
  const [vista, setVista] = useState(() => {
    const s = leerSesion();
    return s && VISTAS_POR_PERFIL[s.perfil] ? VISTAS_POR_PERFIL[s.perfil][0].id : null;
  });
  const [avisoLogin, setAvisoLogin] = useState('');

  const cerrarPorExpiracion = useCallback((mensaje) => {
    limpiarSesion();
    setSesion(null);
    setVista(null);
    setAvisoLogin(mensaje);
  }, []);

  const api = useCallback((ruta, opciones = {}) => {
    return apiFetch(ruta, opciones, sesion?.token, cerrarPorExpiracion);
  }, [sesion, cerrarPorExpiracion]);

  function alEntrar(nuevaSesion) {
    guardarSesion(nuevaSesion);
    setSesion(nuevaSesion);
    setAvisoLogin('');
    const vistas = VISTAS_POR_PERFIL[nuevaSesion.perfil] || [];
    setVista(vistas[0]?.id || null);
  }

  async function cerrarSesion() {
    const tokenActual = sesion?.token;
    if (tokenActual) {
      try {
        await apiFetch('/logout', { method: 'POST' }, tokenActual);
      } catch {
        // Ignorar error de red al cerrar sesión
      }
    }
    limpiarSesion();
    setSesion(null);
    setVista(null);
    setAvisoLogin('');
  }

  if (!sesion) {
    return html`<${Login} alEntrar=${alEntrar} avisoInicial=${avisoLogin} />`;
  }

  const vistas = VISTAS_POR_PERFIL[sesion.perfil] || [];

  return html`
    <${Layout}
      sesion=${sesion}
      vistas=${vistas}
      vistaActiva=${vista}
      alCambiarVista=${setVista}
      alSalir=${cerrarSesion}
    >
      ${vista === 'catalogo' && html`<${Libros} api=${api} esBibliotecario=${false} />`}
      ${vista === 'mis-prestamos' && html`<${MisPrestamos} api=${api} />`}
      ${vista === 'libros' && html`<${Libros} api=${api} esBibliotecario=${true} />`}
      ${vista === 'lectores' && html`<${Lectores} api=${api} />`}
      ${vista === 'prestamos' && html`<${Prestamos} api=${api} />`}
      ${vista === 'reportes' && html`<${Reportes} api=${api} />`}
      ${vista === 'cuentas' && html`<${Cuentas} api=${api} />`}
    <//>
  `;
}
