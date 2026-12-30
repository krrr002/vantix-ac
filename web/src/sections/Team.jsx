import { useEffect, useState } from 'react';
import { t } from '../i18n.js';
import { Field, useApp, useLoad } from '../ui.jsx';

export function DiscordStaff() {
  const { call, toast } = useApp();
  const [data, , setData] = useLoad('staff.get');
  const [form, setForm] = useState(null);
  const [roles, setRoles] = useState(null);

  useEffect(() => {
    if (data && !form) setForm({ guild: data.guild, role: data.role, roleName: data.roleName, panelRole: data.panelRole });
  }, [data]);

  if (!data || !form) return null;

  const load = async () => {
    const res = await call('staff.roles', { guild: form.guild.trim() });
    if (res) setRoles(res.roles);
  };

  const save = async () => {
    const res = await call('staff.set', { ...form, guild: form.guild.trim() });
    if (res) {
      setData(res.staff);
      toast(t('Guardado'));
    }
  };

  const options = roles || (form.role ? [{ id: form.role, name: form.roleName || form.role }] : []);
  const grantable = data.roles.filter((r) => r.id !== 'dev');

  return (
    <section className="card">
      <h2>
        <span style={{ flex: 1 }}>{t('Staff de Discord')}</span>
        {data.ready && (
          <span className="tag c-ok">
            {data.online} {t('del staff conectados')}
          </span>
        )}
      </h2>
      <div className="muted">
        {t('Quien tenga este rol en tu Discord cuenta como staff: no se le detecta por noclip, invisibilidad, invencibilidad ni cámara, que son cosas de un menú de administración. Si salta algo más grave se avisa en Discord con una captura como prueba, pero nunca se le expulsa ni se le banea de forma automática.')}
      </div>
      {!data.token && (
        <div className="banner">
          {t('Falta el bot. Los webhooks no pueden leer roles: crea un bot en tu Discord, mételo en el servidor y pon su token en server.cfg con la línea')}{' '}
          <span className="mono selectable">set vantix_discord_bot "TOKEN"</span>
        </div>
      )}
      <div className="form" style={{ gridTemplateColumns: 'minmax(0, 1fr) auto' }}>
        <Field label={t('ID del servidor de Discord')}>
          <input className="input mono" placeholder="123456789012345678" value={form.guild} onChange={(e) => setForm({ ...form, guild: e.target.value })} />
        </Field>
        <button className="btn" style={{ alignSelf: 'flex-end' }} disabled={!data.token || !form.guild.trim()} onClick={load}>
          {t('Cargar roles')}
        </button>
      </div>
      <div className="form">
        <Field label={t('Rol del staff')}>
          <select
            className="select"
            value={form.role}
            onChange={(e) => {
              const picked = options.find((r) => r.id === e.target.value);
              setForm({ ...form, role: e.target.value, roleName: picked ? picked.name : '' });
            }}
          >
            <option value="">{t('Ninguno')}</option>
            {options.map((r) => (
              <option key={r.id} value={r.id}>
                {r.name}
              </option>
            ))}
          </select>
        </Field>
        <Field label={t('Rol que reciben en el panel')}>
          <select className="select" value={form.panelRole} onChange={(e) => setForm({ ...form, panelRole: e.target.value })}>
            <option value="">{t('Ninguno, solo protección')}</option>
            {grantable.map((r) => (
              <option key={r.id} value={r.id}>
                {r.name}
              </option>
            ))}
          </select>
        </Field>
      </div>
      <div className="row" style={{ justifyContent: 'flex-end' }}>
        <button className="btn primary" onClick={save}>
          {t('Guardar')}
        </button>
      </div>
    </section>
  );
}

export default function TeamSection() {
  return (
    <>
      <div className="head">
        <h1>{t('Equipo')}</h1>
      </div>
      <div className="scroll">
        <Team />
      </div>
    </>
  );
}

export function Team() {
  const { call, toast } = useApp();
  const [data, reload] = useLoad('team.get');
  const [online] = useLoad('players.list', null, ['players']);
  const [admin, setAdmin] = useState({ identifier: '', role: '' });

  if (!data) return null;

  const roles = data.roles.filter((r) => r.rank < data.rank);
  const people = online ? online.players : [];

  const setRole = async (identifier, role) => {
    const res = await call('admins.set', { identifier, role });
    if (res) {
      toast(t('Guardado'));
      setAdmin({ identifier: '', role: '' });
      reload();
    }
  };

  return (
    <section className="card">
      <h2>{t('Administradores')}</h2>
      <div className="muted">
        {t('Los roles vienen definidos y no se editan. Solo puedes dar roles por debajo del tuyo. Reglas, Discord y Ajustes son solo para el rol Dev.')}
      </div>
      <div className="chips">
        {data.roles.map((r) => (
          <span key={r.id} className="tag">
            {r.name}
          </span>
        ))}
      </div>
      {data.admins.length === 0 && <div className="muted">{t('Todavía no hay nadie con rol.')}</div>}
      <div>
        {data.admins.map((a) => (
          <div key={a.identifier} className="item">
            <div className="grow col" style={{ minWidth: 0 }}>
              <div className="title ellipsis">{a.name || a.identifier}</div>
              <div className="mono muted ellipsis selectable">{a.identifier}</div>
            </div>
            <select className="select" value={a.role} onChange={(e) => setRole(a.identifier, e.target.value)} aria-label={t('Rol')}>
              {roles.map((r) => (
                <option key={r.id} value={r.id}>
                  {r.name}
                </option>
              ))}
            </select>
            <button className="btn small" onClick={() => setRole(a.identifier, null)}>
              {t('Quitar')}
            </button>
          </div>
        ))}
      </div>
      <div className="row" style={{ alignItems: 'flex-end', gap: 10 }}>
        <Field label={t('Jugador')}>
          <select className="select" style={{ width: 200 }} value="" onChange={(e) => setAdmin({ ...admin, identifier: e.target.value })}>
            <option value="">{t('Conectados')}…</option>
            {people.map((p) => (
              <option key={p.src} value={p.key}>
                #{p.src} {p.name}
              </option>
            ))}
          </select>
        </Field>
        <Field label={t('Identificador')}>
          <input className="input mono" style={{ width: 300 }} placeholder="license:…" value={admin.identifier} onChange={(e) => setAdmin({ ...admin, identifier: e.target.value.trim() })} />
        </Field>
        <Field label={t('Rol')}>
          <select className="select" value={admin.role} onChange={(e) => setAdmin({ ...admin, role: e.target.value })}>
            <option value="">-</option>
            {roles.map((r) => (
              <option key={r.id} value={r.id}>
                {r.name}
              </option>
            ))}
          </select>
        </Field>
        <button className="btn" disabled={!admin.identifier || !admin.role} onClick={() => setRole(admin.identifier, admin.role)}>
          {t('Añadir')}
        </button>
      </div>
    </section>
  );
}
