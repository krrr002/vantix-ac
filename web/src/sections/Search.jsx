import { useEffect, useState } from 'react';
import { date, playtime, t } from '../i18n.js';
import { Ago, CopyButton, Empty, Field, Modal, useApp, useLoad } from '../ui.jsx';

const DURATIONS = ['1h', '12h', '1d', '3d', '7d', '30d'];

function BanForm({ player, onClose, onDone }) {
  const { call, can, toast } = useApp();
  const [duration, setDuration] = useState('7d');
  const [reason, setReason] = useState('');

  const submit = async () => {
    const res = await call('search.ban', { key: player.key, duration: duration === 'perm' ? null : duration, reason });
    if (res) {
      toast(`${t('Baneado')} · ${res.ban}`);
      onDone();
    }
  };

  return (
    <Modal
      title={`${t('Banear')} · ${player.name}`}
      onClose={onClose}
      actions={
        <>
          <button className="btn" onClick={onClose}>
            {t('Cancelar')}
          </button>
          <button className="btn danger" onClick={submit}>
            {t('Confirmar')}
          </button>
        </>
      }
    >
      <div className="muted">{t('Se banean todos sus identificadores y su hardware, esté conectado o no.')}</div>
      <Field label={t('Duración')}>
        <select className="select" value={duration} onChange={(e) => setDuration(e.target.value)}>
          {DURATIONS.map((d) => (
            <option key={d} value={d}>
              {d}
            </option>
          ))}
          {can('sanction.permban') && <option value="perm">{t('Permanente')}</option>}
        </select>
      </Field>
      <Field label={t('Motivo')}>
        <input className="input" autoFocus maxLength={200} value={reason} onChange={(e) => setReason(e.target.value)} />
      </Field>
    </Modal>
  );
}

function Sheet({ id }) {
  const { label, can, openPlayer, openDetection } = useApp();
  const [p, reload] = useLoad('search.get', { key: id }, ['players']);
  const [banning, setBanning] = useState(false);

  if (!p) return <Empty>…</Empty>;

  const notes = Array.isArray(p.notes) ? p.notes : [];
  const names = Array.isArray(p.names) ? p.names : [];

  return (
    <>
      <div className="head">
        <div className="avatar">{p.name.slice(0, 1).toUpperCase()}</div>
        <h1 className="ellipsis">{p.name}</h1>
        {p.src ? <span className="tag c-ok">{t('Conectado')} #{p.src}</span> : <span className="tag">{t('Desconectado')}</span>}
        {p.watch && <span className="tag c-danger">{t('Vigilar')}</span>}
        {p.src && (
          <button className="btn small primary" onClick={() => openPlayer(p.src)}>
            {t('Abrir ficha')}
          </button>
        )}
        {can('sanction.tempban') && (
          <button className="btn small danger" onClick={() => setBanning(true)}>
            {t('Banear')}
          </button>
        )}
      </div>
      {banning && (
        <BanForm
          player={p}
          onClose={() => setBanning(false)}
          onDone={() => {
            setBanning(false);
            reload();
          }}
        />
      )}

      <div className="kv">
        <div>
          <span className="muted small">{t('Tiempo en el servidor')}</span>
          <b>{playtime(p.playtime)}</b>
        </div>
        <div>
          <span className="muted small">{t('Entradas')}</span>
          <b>{p.joins}</b>
        </div>
        <div>
          <span className="muted small">{t('Detecciones totales')}</span>
          <b>{p.detections}</b>
        </div>
        <div>
          <span className="muted small">{t('Primera vez')}</span>
          <b style={{ fontSize: 14 }}>{date(p.first)}</b>
        </div>
        <div>
          <span className="muted small">{t('Última vez')}</span>
          <b style={{ fontSize: 14 }}>{p.src ? t('ahora') : date(p.last)}</b>
        </div>
        <div>
          <span className="muted small">{t('Tokens de hardware')}</span>
          <b>{p.tokens}</b>
        </div>
      </div>

      {p.info.length > 0 && (
        <div className="kv">
          {p.info.map((row) => (
            <div key={row.label}>
              <span className="muted small">{row.label}</span>
              <b style={{ fontSize: 14 }} className="selectable">
                {row.value}
              </b>
            </div>
          ))}
        </div>
      )}

      <h3 className="row" style={{ margin: 0, alignItems: 'center' }}>
        <span className="grow">{t('Identificadores')}</span>
        <CopyButton text={p.ids.join('\n')} label="Copiar todos" />
      </h3>
      <div>
        {p.ids.map((value) => (
          <div key={value} className="item" style={{ minHeight: 36 }}>
            <span className="grow mono ellipsis selectable">{value}</span>
            <CopyButton text={value} />
          </div>
        ))}
      </div>

      {names.length > 0 && (
        <>
          <h3 style={{ margin: 0 }}>{t('Nombres anteriores')}</h3>
          <div className="chips">
            {names.map((name, i) => (
              <span key={i} className="tag">
                {name}
              </span>
            ))}
          </div>
        </>
      )}

      <h3 style={{ margin: 0 }}>{t('Baneos')}</h3>
      {p.bans.length === 0 && <div className="muted small">{t('Sin baneos.')}</div>}
      {p.bans.map((ban) => (
        <div key={ban.id} className="item" style={{ minHeight: 36 }}>
          <span className="mono">{ban.id}</span>
          <span className="grow ellipsis muted">{ban.reason}</span>
          <span className="muted small">{date(ban.at)}</span>
          <span className={`tag ${ban.active ? 'c-danger' : 'c-muted'}`}>{t(ban.active ? 'Activo' : 'Caducado')}</span>
        </div>
      ))}

      <h3 style={{ margin: 0 }}>{t('Notas')}</h3>
      {notes.length === 0 && <div className="muted small">{t('Sin notas.')}</div>}
      {notes.map((n, i) => (
        <div key={i} className="small">
          <span className="muted">
            {n.by} · {date(n.t)}
          </span>
          <div className="selectable">{n.text}</div>
        </div>
      ))}

      <h3 style={{ margin: 0 }}>{t('Historial')}</h3>
      {p.history.length === 0 && <div className="muted small">{t('Sin historial.')}</div>}
      <div>
        {p.history.map((d) => (
          <button key={d.id} className="item" style={{ minHeight: 36 }} onClick={() => can('detections.view') && openDetection(d.id)}>
            <span className={`tag c-${d.severity}`}>{label('sev', d.severity)}</span>
            <span className="grow title ellipsis">{label('rule', d.rule)}</span>
            <span className="muted small">
              <Ago t={d.t} />
            </span>
          </button>
        ))}
      </div>
    </>
  );
}

export default function Search() {
  const { call } = useApp();
  const [query, setQuery] = useState('');
  const [data, setData] = useState(null);
  const [picked, setPicked] = useState(null);

  useEffect(() => {
    let alive = true;
    const id = setTimeout(async () => {
      const res = await call('search.players', { query: query.trim() }, true);
      if (alive && res) setData(res);
    }, 250);
    return () => {
      alive = false;
      clearTimeout(id);
    };
  }, [query]);

  const list = data ? data.players : [];

  return (
    <>
      <div className="head">
        <h1>
          {t('Buscador')} {data && <span className="muted" style={{ fontWeight: 500, fontSize: 14 }}>· {data.total} {t('jugadores registrados')}</span>}
        </h1>
        <input
          className="input"
          style={{ width: 320 }}
          autoFocus
          placeholder={t('Nombre, identificador, trabajo…')}
          value={query}
          onChange={(e) => setQuery(e.target.value)}
        />
      </div>
      <div className="row grow" style={{ minHeight: 0 }}>
        <section className="card" style={{ width: 330, flexShrink: 0, minHeight: 0 }}>
          <div className="list grow">
            {data && list.length === 0 && <Empty>{t('Nadie con esos datos.')}</Empty>}
            {list.map((p) => (
              <button key={p.key} className={`item${picked === p.key ? ' on' : ''}`} onClick={() => setPicked(p.key)}>
                <span className={`dot ${p.src ? 'c-ok' : 'c-muted'}`} />
                <div className="grow col" style={{ minWidth: 0 }}>
                  <div className="title ellipsis">{p.name}</div>
                  <div className="muted small ellipsis">
                    {p.src ? `${t('Conectado')} #${p.src}` : <Ago t={p.last} />} · {playtime(p.playtime)}
                  </div>
                </div>
                {p.detections > 0 && <span className="tag c-warning">{p.detections}</span>}
              </button>
            ))}
          </div>
        </section>
        <section className="card grow" style={{ minHeight: 0, minWidth: 0 }}>
          <div className="scroll">{picked ? <Sheet key={picked} id={picked} /> : <Empty>{t('Elige un jugador para ver todos sus datos.')}</Empty>}</div>
        </section>
      </div>
    </>
  );
}
