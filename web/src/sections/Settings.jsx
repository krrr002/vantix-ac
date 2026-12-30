import { useEffect, useState } from 'react';
import { date, t } from '../i18n.js';
import { Ago, Field, Tabs, Toggle, useApp, useLoad } from '../ui.jsx';
import { DiscordStaff } from './Team.jsx';

const CONNECT = [
  ['discord', 'Exigir Discord vinculado para entrar'],
  ['steam', 'Exigir Steam abierto para entrar'],
  ['blockAlts', 'Bloquear cuentas alternativas'],
  ['hardware', 'Marcar a quien entra sin identificadores de hardware'],
  ['newDiscord', 'Marcar cuentas de Discord con menos de 7 días'],
  ['vpn', 'Bloquear VPN y proxies'],
  ['lock', 'Cerrar la entrada a jugadores nuevos'],
];

const FEATURES = {
  noclip: 'Noclip',
  invisible: 'Invisibilidad',
  godmode: 'Invencibilidad',
  spectate: 'Espectar',
  freecam: 'Cámara libre',
  vision: 'Visión térmica o nocturna',
  damage: 'Modificador de daño',
  bullets: 'Disparos creados por script',
  ammo: 'Munición infinita',
  jump: 'Supersalto',
  focus: 'Cámara en otro punto del mapa',
  boost: 'Potencia de vehículos',
  recoil: 'Retroceso de armas',
  ragdoll: 'Caídas al suelo desactivadas',
  stamina: 'Resistencia al correr',
  blips: 'Jugadores marcados en el mapa',
};

function General({ g, setG, save }) {
  const num = (key) => (e) => setG({ ...g, risk: { ...g.risk, [key]: e.target.value } });
  return (
    <section className="card">
      <h2>
        <span style={{ flex: 1 }}>{t('Detección')}</span>
        <button className="btn small primary" onClick={save}>
          {t('Guardar')}
        </button>
      </h2>
      <div>
        <div className="item">
          <div className="grow title">{t('Idioma')}</div>
          <select className="select" value={g.locale} onChange={(e) => setG({ ...g, locale: e.target.value })}>
            <option value="es">Español</option>
            <option value="en">English</option>
          </select>
        </div>
        <div className="item">
          <div className="grow title">{t('Segundos entre avisos de la misma regla')}</div>
          <input className="input" style={{ width: 90 }} type="number" min="1" value={g.cooldown} onChange={(e) => setG({ ...g, cooldown: e.target.value })} />
        </div>
      </div>
      <h3>{t('Riesgo')}</h3>
      <div className="form" style={{ gridTemplateColumns: 'repeat(3, minmax(0, 1fr))' }}>
        <Field label={t('Riesgo para observación')}>
          <input className="input" type="number" min="1" value={g.risk.observe} onChange={num('observe')} />
        </Field>
        <Field label={t('Riesgo para expulsión')}>
          <input className="input" type="number" min="1" value={g.risk.kick} onChange={num('kick')} />
        </Field>
        <Field label={t('Riesgo para baneo')}>
          <input className="input" type="number" min="1" value={g.risk.ban} onChange={num('ban')} />
        </Field>
      </div>
    </section>
  );
}

function Vpn({ on }) {
  const { call, toast } = useApp();
  const [data, reload] = useLoad('vpn.list', null, ['status']);

  if (!data) return null;
  const missing = on && !data.ready;
  if (!missing && data.rejected.length === 0 && data.allowed.length === 0) return null;

  const act = async (name, key) => {
    const res = await call(name, { key });
    if (res) {
      toast(t('Hecho'));
      reload();
    }
  };

  return (
    <section className="card">
      <h2>{t('VPN')}</h2>
      {missing && (
        <div className="notice">
          {t('El bloqueo usa Scamalytics y todavía no tiene cuenta, así que no se comprueba a nadie. Crea una gratuita (5.000 consultas al mes) y pon tu usuario y tu clave en server.cfg:')}
          <code>set vantix_scamalytics_user "USUARIO"</code>
          <code>set vantix_scamalytics_key "CLAVE"</code>
        </div>
      )}
      {on && data.ready && data.left != null && (
        <div className="muted small">
          {t('Consultas que quedan este mes')}: {data.left}
        </div>
      )}
      {data.rejected.length > 0 && (
        <>
          <div className="muted">{t('Jugadores a los que no se ha dejado entrar por VPN. Si alguno no la usa, márcalo y podrá entrar siempre.')}</div>
          <div>
            {data.rejected.map((r) => (
              <div key={r.key} className="item">
                <div className="grow col" style={{ minWidth: 0 }}>
                  <div className="title ellipsis">{r.name}</div>
                  <div className="muted small ellipsis">
                    {r.ip}
                    {r.kind ? ` · ${r.kind}` : ''} · <Ago t={r.t} />
                  </div>
                </div>
                <button className="btn small primary" onClick={() => act('vpn.allow', r.key)}>
                  {t('No es una VPN')}
                </button>
              </div>
            ))}
          </div>
        </>
      )}
      {data.allowed.length > 0 && (
        <>
          <h3>{t('Permitidos')}</h3>
          <div>
            {data.allowed.map((r) => (
              <div key={r.key} className="item">
                <div className="grow col" style={{ minWidth: 0 }}>
                  <div className="title ellipsis">{r.name}</div>
                  <div className="muted small ellipsis">
                    {t('Permitido por')} {r.by} · <Ago t={r.t} />
                  </div>
                </div>
                <button className="btn small" onClick={() => act('vpn.remove', r.key)}>
                  {t('Quitar')}
                </button>
              </div>
            ))}
          </div>
        </>
      )}
    </section>
  );
}

function Connection({ g, setG }) {
  const { call } = useApp();
  const [url, setUrl] = useState(g.appealUrl);
  const { toast } = useApp();

  const flip = async (key, on) => {
    const res = await call('settings.set', { patch: { connect: { [key]: on } } });
    if (res) setG({ ...g, connect: { ...g.connect, [key]: on } });
  };

  const saveAppeal = async () => {
    const res = await call('settings.set', { patch: { appealUrl: url.trim() } });
    if (res) {
      setG({ ...g, appealUrl: url.trim() });
      toast(t('Guardado'));
    }
  };

  return (
    <>
      <section className="card">
        <h2>{t('Conexión')}</h2>
        <div>
          {CONNECT.map(([key, name]) => (
            <div key={key} className="item">
              <div className="grow title">{t(name)}</div>
              <Toggle on={g.connect[key] === true} onChange={(on) => flip(key, on)} label={t(name)} />
            </div>
          ))}
        </div>
      </section>
      <Vpn on={g.connect.vpn === true} />
      <section className="card">
        <h2>{t('Apelaciones')}</h2>
        <div className="muted">
          {t('Este enlace se le enseña al jugador en la pantalla de baneo y cuando el anticheat no le deja entrar al servidor, para que sepa dónde reclamar. Suele ser la invitación a tu Discord o un formulario.')}
        </div>
        <div className="row" style={{ gap: 10 }}>
          <input className="input grow" placeholder="https://" value={url} onChange={(e) => setUrl(e.target.value)} />
          <button className="btn primary" onClick={saveAppeal}>
            {t('Guardar')}
          </button>
        </div>
      </section>
    </>
  );
}

function names(map) {
  return Object.entries(map || {});
}

function Scripts() {
  const { call, toast } = useApp();
  const [data, reload] = useLoad('scan.get', null, ['scan']);

  if (!data) return null;
  const scan = data.scan;

  const run = async () => {
    const res = await call('scan.run');
    if (res) {
      toast(t('Analizando los scripts…'));
      setTimeout(reload, 4000);
    }
  };

  const used = scan ? ['vehicles', 'peds', 'objects', 'weapons'].flatMap((kind) => names(scan.used[kind])) : [];

  return (
    <section className="card">
      <h2>
        <span style={{ flex: 1 }}>{t('Scripts del servidor')}</span>
        <button className="btn small primary" onClick={run} disabled={data.busy}>
          {t('Analizar de nuevo')}
        </button>
      </h2>
      <div className="muted">
        {t('El anticheat lee los scripts del servidor al arrancar y cada vez que se inicia un recurso nuevo. Así sabe qué hace tu servidor a propósito y no lo confunde con un cheat.')}
      </div>
      {!scan && <div className="muted">{t('Todavía no se ha hecho el primer análisis. Tarda unos segundos desde el arranque.')}</div>}
      {scan && (
        <>
          <div className="kv">
            <div>
              <span className="muted small">{t('Último análisis')}</span>
              <b style={{ fontSize: 14 }}>{date(scan.at)}</b>
            </div>
            <div>
              <span className="muted small">{t('Recursos leídos')}</span>
              <b>{scan.resources}</b>
            </div>
            <div>
              <span className="muted small">{t('Archivos leídos')}</span>
              <b>{scan.files}</b>
            </div>
          </div>
          <h3 style={{ margin: 0 }}>{t('Funciones que tu servidor ya tiene')}</h3>
          {names(scan.features).length === 0 && <div className="muted small">{t('Nada que se parezca a un cheat.')}</div>}
          <div>
            {names(scan.features).map(([feature, resources]) => (
              <div key={feature} className="item" style={{ minHeight: 36 }}>
                <span className="w-lg title">{t(FEATURES[feature] || feature)}</span>
                <span className="grow mono muted ellipsis">{resources.join(', ')}</span>
              </div>
            ))}
          </div>
          {used.length > 0 && (
            <>
              <h3 style={{ margin: 0 }}>{t('En lista negra pero usado por tus scripts')}</h3>
              <div>
                {used.map(([name, resources]) => (
                  <div key={name} className="item" style={{ minHeight: 36 }}>
                    <span className="w-lg mono">{name}</span>
                    <span className="grow mono muted ellipsis">{resources.join(', ')}</span>
                  </div>
                ))}
              </div>
            </>
          )}
          {names(scan.traps).length > 0 && (
            <>
              <h3 style={{ margin: 0 }}>{t('Eventos trampa que un script usa de verdad')}</h3>
              <div className="chips">
                {names(scan.traps).map(([name]) => (
                  <span key={name} className="tag mono">
                    {name}
                  </span>
                ))}
              </div>
            </>
          )}
          {scan.unreadable.length > 0 && (
            <>
              <h3 style={{ margin: 0 }}>{t('Recursos cifrados que no se pueden leer')}</h3>
              <div className="chips">
                {scan.unreadable.map((name) => (
                  <span key={name} className="tag mono c-warning">
                    {name}
                  </span>
                ))}
              </div>
            </>
          )}
        </>
      )}
    </section>
  );
}

const HARDEN = {
  onesync: 'Sin OneSync el servidor no ve lo que hacen los jugadores y casi ninguna detección funciona.',
  sv_scriptHookAllowed: 'Deja entrar con Script Hook, la forma más simple de cargar un menú de trampas.',
  sv_filterRequestControl: 'Impide que un jugador tome el control de vehículos y entidades de otros para robarlos, lanzarlos o borrarlos.',
  sv_enableNetworkedSounds: 'Impide que un cheat haga sonar ruidos a todo el servidor.',
  sv_enableNetworkedScriptEntityStates: 'Bloquea los cambios remotos de estado sobre entidades de otros jugadores.',
  sv_enableNetworkedPhoneExplosions: 'Las explosiones por teléfono solo las usan los menús de trampas.',
  sv_endpointPrivacy: 'Oculta la IP de los jugadores en la información pública del servidor.',
  sv_enforceGameBuild: 'Fija la versión del juego para todos: los fallos de versiones antiguas dejan de servir. Solo se lee al arrancar y puede dejar fuera mapas o vehículos hechos para otra versión.',
  sv_entityLockdown: 'Impide que los clientes creen entidades: es lo único que corta de raíz los spawners. Rompe los scripts que crean vehículos u objetos desde el cliente, así que pruébalo antes.',
  sv_pureLevel: 'Rechaza a quien tenga archivos del juego modificados. También deja fuera packs gráficos y de sonido.',
};

function Hardening() {
  const [data] = useLoad('harden.get');
  if (!data) return null;
  return (
    <section className="card">
      <h2>{t('Blindaje del servidor')}</h2>
      <div className="muted">
        {t('Ajustes de FXServer que cierran familias enteras de trampas antes de que haga falta detectarlas. Se cambian en server.cfg; aquí solo se comprueban.')}
      </div>
      <div>
        {data.checks.map((row) => (
          <div key={row.id} className="item harden">
            <div className="grow col" style={{ minWidth: 0 }}>
              <div className="row" style={{ gap: 8 }}>
                <span className="mono title">{row.id}</span>
                <span className={'tag ' + (row.ok ? 'c-ok' : row.level === 'careful' ? '' : 'c-warning')}>
                  {row.ok ? t('Bien') : row.level === 'careful' ? t('Opcional') : t('Falta')}
                </span>
              </div>
              <div className="muted small">{t(HARDEN[row.id] || '')}</div>
              {!row.ok && <code className="mono small">{row.fix}</code>}
            </div>
          </div>
        ))}
      </div>
    </section>
  );
}

function About() {
  const { boot } = useApp();
  return (
    <section className="card">
      <div className="head">
        <div className="brand-mark" style={{ width: 40, height: 40, borderRadius: 12 }} />
        <div>
          <div className="brand-name">Vantix AC</div>
          <div className="muted small">
            {t('Versión')} {boot.brand.version}
          </div>
        </div>
      </div>
      <div className="muted">{t('Anticheat para FiveM.')}</div>
      <div className="muted small">{t('Licencia Vantix AC: se puede usar y modificar, pero no cambiarle el nombre ni venderlo.')}</div>
      <div className="muted small">{t('La tecla del panel (F11 por defecto) se cambia en los ajustes del juego, en Asignación de teclas > FiveM.')}</div>
    </section>
  );
}

const TABS = [
  ['general', 'General'],
  ['connect', 'Conexión'],
  ['staff', 'Staff de Discord'],
  ['scripts', 'Scripts'],
  ['about', 'Acerca de'],
];

export default function Settings() {
  const { boot, call, toast } = useApp();
  const [data] = useLoad('settings.get', null, ['status']);
  const [g, setG] = useState(null);
  const [tab, setTab] = useState('general');

  useEffect(() => {
    if (data) setG({ ...data, locale: data.locale || boot.lang });
  }, [data]);

  const save = async () => {
    const res = await call('settings.set', {
      patch: {
        cooldown: Number(g.cooldown),
        locale: g.locale,
        risk: {
          observe: Number(g.risk.observe),
          kick: Number(g.risk.kick),
          ban: Number(g.risk.ban),
        },
      },
    });
    if (res) toast(t('Guardado'));
  };


  return (
    <>
      <div className="head">
        <h1>{t('Ajustes')}</h1>
        <Tabs tabs={TABS} value={tab} onChange={setTab} />
      </div>
      <div className="scroll">
        {tab === 'general' && g && <General g={g} setG={setG} save={save} />}
        {tab === 'connect' && g && <Connection g={g} setG={setG} />}
        {tab === 'staff' && <DiscordStaff />}
        {tab === 'scripts' && (
          <>
            <Scripts />
            <Hardening />
          </>
        )}
        {tab === 'about' && <About />}
      </div>
    </>
  );
}
