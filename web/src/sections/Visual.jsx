import { t } from '../i18n.js';
import { Toggle, useApp, useLoad } from '../ui.jsx';

const OPTIONS = [
  ['boxes', 'Cajas'],
  ['lines', 'Líneas'],
  ['names', 'Nombre e ID'],
  ['distance', 'Distancia'],
  ['health', 'Vida y chaleco'],
  ['invisible', 'Jugadores invisibles'],
];

function Option({ name, on, onChange }) {
  return (
    <div className="item" style={{ border: 0, background: 'var(--inner)', borderRadius: 12 }}>
      <div className="grow title">{t(name)}</div>
      <Toggle on={on} onChange={onChange} label={t(name)} />
    </div>
  );
}

function Tag() {
  const { call } = useApp();
  const [data, , setData] = useLoad('tag.get');

  if (!data) return null;
  const toggle = async () => {
    const res = await call('tag.toggle');
    if (res) setData({ ...data, on: res.on });
  };

  return (
    <section className="card">
      <div className="form">
        <Option name="Tag de Staff" on={data.on} onChange={toggle} />
      </div>
      <div className="muted small">
        {t('Muestra STAFF en rojo sobre tu cabeza para que los jugadores te reconozcan. Se quita solo al activar el noclip o hacerte invisible.')}
        {data.command && ` ${t('También con el comando')} /${data.command}`}
      </div>
    </section>
  );
}

export default function Visual() {
  const { can } = useApp();
  if (can('visual.esp')) return <Esp />;
  return (
    <>
      <div className="head">
        <h1>{t('Visual')}</h1>
      </div>
      <div className="scroll">
        <Tag />
      </div>
    </>
  );
}

function Esp() {
  const { call, can } = useApp();
  const [data, , setData] = useLoad('visual.get');

  if (!data) return null;
  const config = data.config;

  const update = async (patch) => {
    const res = await call('visual.set', { config: { ...config, ...patch } });
    if (res) setData({ ...data, config: res.config });
  };

  return (
    <>
      <div className="head">
        <h1>{t('Visual')}</h1>
        <span className={config.on ? 'c-accent' : 'muted'} style={{ fontWeight: 700 }}>
          ESP
        </span>
        <Toggle on={config.on} onChange={(on) => update({ on })} label="ESP" />
      </div>
      <div className="scroll">
        <Tag />
        <section className="card">
          <div className="form">
            {OPTIONS.map(([key, name]) => (
              <Option key={key} name={name} on={config[key]} onChange={(on) => update({ [key]: on })} />
            ))}
            {can('visual.blips') && <Option name="Jugadores en el mapa" on={config.blips} onChange={(on) => update({ blips: on })} />}
          </div>
        </section>
        {(can('visual.freecam') || can('visual.inspector')) && (
          <section className="card">
            <div className="form">
              {can('visual.freecam') && <Option name="Cámara libre" on={config.freecam} onChange={(on) => update({ freecam: on })} />}
              {can('visual.inspector') && <Option name="Inspector de entidades" on={config.inspector} onChange={(on) => update({ inspector: on })} />}
            </div>
          </section>
        )}
        <section className="card">
          <h2>
            {t('Distancia máxima')} <span className="sub">· {config.maxDistance} m</span>
          </h2>
          <input
            type="range"
            min="50"
            max="500"
            step="10"
            value={config.maxDistance}
            onChange={(e) => setData({ ...data, config: { ...config, maxDistance: Number(e.target.value) } })}
            onMouseUp={(e) => update({ maxDistance: Number(e.target.value) })}
            onKeyUp={(e) => update({ maxDistance: Number(e.target.value) })}
          />
        </section>
      </div>
    </>
  );
}
