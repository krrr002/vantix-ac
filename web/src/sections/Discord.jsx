import { useEffect, useState } from 'react';
import { t } from '../i18n.js';
import { Field, useApp, useLoad } from '../ui.jsx';

const CATEGORIES = [
  ['detections', 'Detecciones'],
  ['bans', 'Baneos'],
  ['sanctions', 'Sanciones'],
  ['admin', 'Administración'],
  ['connections', 'Conexiones'],
  ['config', 'Configuración'],
  ['system', 'Sistema'],
  ['media', 'Grabaciones y capturas'],
  ['reports', 'Reportes de jugadores'],
];

function Hook({ id, name, masked, onSave }) {
  const [url, setUrl] = useState('');
  return (
    <div className="item" style={{ alignItems: 'flex-end', padding: '10px' }}>
      <div className="w-lg col">
        <div className="title">{t(name)}</div>
        <div className={`small ${masked ? 'c-ok' : 'muted'}`}>{t(masked ? 'Conectado' : 'Sin conectar')}</div>
      </div>
      <div className="grow col">
        {masked && <div className="mono muted ellipsis" style={{ marginBottom: 4 }}>{masked}</div>}
        <input
          className="input mono"
          style={{ width: '100%' }}
          placeholder={t('Pega aquí la URL del webhook')}
          value={url}
          onChange={(e) => setUrl(e.target.value)}
        />
      </div>
      <button
        className="btn primary"
        disabled={!url.trim()}
        onClick={async () => {
          if (await onSave(id, url.trim())) setUrl('');
        }}
      >
        {t('Guardar')}
      </button>
      <button className="btn" disabled={!masked} onClick={() => onSave(id, '')}>
        {t('Quitar')}
      </button>
    </div>
  );
}

export default function Discord() {
  const { call, toast } = useApp();
  const [data, reload] = useLoad('discord.get');
  const [identity, setIdentity] = useState({ username: '', mention: '' });

  useEffect(() => {
    if (data) setIdentity({ username: data.username, mention: data.mention });
  }, [data]);

  if (!data) return null;

  const saveHook = async (category, url) => {
    const res = await call('discord.set', { category, url });
    if (!res) return false;
    toast(t('Guardado'));
    reload();
    return true;
  };

  const saveIdentity = async () => {
    const res = await call('discord.set', identity);
    if (res) toast(t('Guardado'));
  };

  return (
    <>
      <div className="head">
        <h1>Discord</h1>
      </div>
      <div className="scroll">
        <section className="card">
          <div className="row" style={{ alignItems: 'flex-end', gap: 12 }}>
            <Field label={t('Nombre del bot')}>
              <input className="input" style={{ width: 220 }} maxLength={32} value={identity.username} onChange={(e) => setIdentity({ ...identity, username: e.target.value })} />
            </Field>
            <Field label={t('Mención')}>
              <input className="input mono" style={{ width: 260 }} maxLength={64} placeholder="<@&123456789>" value={identity.mention} onChange={(e) => setIdentity({ ...identity, mention: e.target.value })} />
            </Field>
            <button className="btn" onClick={saveIdentity}>
              {t('Guardar')}
            </button>
          </div>
          <div className="muted small">{t('La mención solo se usa en detecciones graves y evasiones de baneo.')}</div>
        </section>
        <section className="card">
          <div className="muted small">{t('Cada tipo de aviso puede ir a un canal distinto. Al guardar se envía un mensaje de prueba.')}</div>
          <div>
            {CATEGORIES.map(([id, name]) => (
              <Hook key={id} id={id} name={name} masked={data.webhooks[id]} onSave={saveHook} />
            ))}
          </div>
        </section>
      </div>
    </>
  );
}
