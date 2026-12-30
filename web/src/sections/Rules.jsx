import { useEffect, useState } from 'react';
import { t } from '../i18n.js';
import { groupName } from '../names.js';
import { Field, Tabs, Toggle, useApp, useLoad } from '../ui.jsx';

const LISTS = [
  ['vehicles', 'Vehículos'],
  ['peds', 'Peds'],
  ['objects', 'Objetos'],
  ['weapons', 'Armas'],
  ['explosions', 'Explosiones'],
  ['traps', 'Eventos trampa'],
  ['protectedBags', 'Estados protegidos'],
];

function RuleRow({ id, rule, seen, onToggle }) {
  const { label } = useApp();
  return (
    <div className="item">
      <Toggle on={rule.on} onChange={(on) => onToggle(id, on)} label={label('rule', id)} />
      <div className="grow col" style={{ minWidth: 0, opacity: rule.on ? 1 : 0.55 }}>
        <div className="title ellipsis">{label('rule', id)}</div>
        <div className="muted small ellipsis">
          {groupName(rule.group)}
          {seen && ` · ${t('visto')} ${seen.total} ${t('veces')}`}
          {seen && seen.fp > 0 && ` · ${seen.fp} ${t('Falso positivo').toLowerCase()}`}
        </div>
      </div>
      <span className="w-md" style={{ textAlign: 'right' }}>
        <span className={`tag c-${rule.severity}`}>{label('sev', rule.severity)}</span>
      </span>
      <span className="w-md muted small ellipsis" style={{ textAlign: 'right' }}>
        {label('act', rule.action)}
      </span>
    </div>
  );
}

function Lists({ lists, reload }) {
  const { call, toast } = useApp();
  const [name, setName] = useState('vehicles');
  const [text, setText] = useState('');
  const [event, setEvent] = useState({ event: '', limit: 10, seconds: 10 });

  useEffect(() => {
    setText((lists[name] || []).join('\n'));
  }, [name, lists]);

  const watched = lists.watched && !Array.isArray(lists.watched) ? lists.watched : {};

  const save = async () => {
    const values = text
      .split('\n')
      .map((x) => x.trim())
      .filter(Boolean);
    const res = await call('lists.set', { name, values });
    if (res) {
      toast(t('Guardado'));
      reload();
    }
  };

  const watch = async (args) => {
    const res = await call('lists.watch', args);
    if (res) {
      setEvent({ event: '', limit: 10, seconds: 10 });
      reload();
    }
  };

  return (
    <div className="scroll">
      <section className="card">
        <h2>
          <span style={{ flex: 1 }}>{t('Listas')}</span>
          <button className="btn small primary" onClick={save}>
            {t('Guardar')}
          </button>
        </h2>
        <div className="chips">
          {LISTS.map(([id, label]) => (
            <button key={id} className={`btn small${name === id ? ' on' : ''}`} onClick={() => setName(id)}>
              {t(label)} · {(lists[id] || []).length}
            </button>
          ))}
        </div>
        <textarea
          className="textarea mono"
          rows={9}
          spellCheck={false}
          placeholder={t('Una entrada por línea')}
          value={text}
          onChange={(e) => setText(e.target.value)}
        />
      </section>
      <section className="card">
        <h2>{t('Eventos vigilados')}</h2>
        <div className="muted small">{t('Si un jugador lanza el evento más veces de las indicadas en ese tiempo, salta la regla de spam de eventos.')}</div>
        {Object.entries(watched).map(([id, limit]) => (
          <div key={id} className="item">
            <span className="grow mono ellipsis">{id}</span>
            <span className="muted">
              {limit[0]} / {limit[1]} s
            </span>
            <button className="btn small" onClick={() => watch({ event: id, remove: true })}>
              {t('Quitar')}
            </button>
          </div>
        ))}
        <div className="row" style={{ alignItems: 'flex-end', gap: 10 }}>
          <Field label={t('Nombre')}>
            <input className="input mono" style={{ width: 300 }} placeholder="recurso:evento" value={event.event} onChange={(e) => setEvent({ ...event, event: e.target.value })} />
          </Field>
          <Field label={t('Límite')}>
            <input className="input" style={{ width: 90 }} type="number" min="1" value={event.limit} onChange={(e) => setEvent({ ...event, limit: Number(e.target.value) })} />
          </Field>
          <Field label={t('Segundos')}>
            <input className="input" style={{ width: 90 }} type="number" min="1" value={event.seconds} onChange={(e) => setEvent({ ...event, seconds: Number(e.target.value) })} />
          </Field>
          <button className="btn" disabled={!event.event.trim()} onClick={() => watch(event)}>
            {t('Añadir')}
          </button>
        </div>
      </section>
    </div>
  );
}

export default function Rules() {
  const { call, label } = useApp();
  const [data, reload, setData] = useLoad('rules.get');
  const [tab, setTab] = useState('rules');
  const [query, setQuery] = useState('');

  if (!data) return null;

  const toggle = async (id, on) => {
    const res = await call('rules.set', { id, on });
    if (res) setData({ ...data, rules: { ...data.rules, [id]: { ...data.rules[id], on } } });
  };

  const q = query.trim().toLowerCase();
  const ids = Object.keys(data.rules)
    .filter((id) => !q || label('rule', id).toLowerCase().includes(q) || groupName(data.rules[id].group).toLowerCase().includes(q))
    .sort((a, b) => (data.rules[a].group || '').localeCompare(data.rules[b].group || '') || a.localeCompare(b));
  const active = ids.filter((id) => data.rules[id].on).length;

  return (
    <>
      <div className="head">
        <h1>
          {t('Reglas')} {tab === 'rules' && <span className="muted" style={{ fontWeight: 500, fontSize: 14 }}>· {active} / {ids.length}</span>}
        </h1>
        <Tabs
          tabs={[
            ['rules', 'Reglas'],
            ['lists', 'Listas'],
          ]}
          value={tab}
          onChange={setTab}
        />
        {tab === 'rules' && (
          <input className="input" style={{ width: 220 }} placeholder={t('Buscar')} value={query} onChange={(e) => setQuery(e.target.value)} />
        )}
      </div>
      {tab === 'rules' ? (
        <section className="card grow">
          <div className="cols">
            <span style={{ width: 40 }} />
            <span className="grow">{t('Reglas')}</span>
            <span className="w-md" style={{ textAlign: 'right' }}>
              {t('Gravedad')}
            </span>
            <span className="w-md" style={{ textAlign: 'right' }}>
              {t('Acción')}
            </span>
          </div>
          <div className="list grow">
            {ids.map((id) => (
              <RuleRow key={id} id={id} rule={data.rules[id]} seen={data.learned[id]} onToggle={toggle} />
            ))}
          </div>
        </section>
      ) : (
        <Lists lists={data.lists} reload={reload} />
      )}
    </>
  );
}
