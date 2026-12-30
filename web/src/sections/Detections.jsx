import { useEffect, useState } from 'react';
import { onMessage, send } from '../api.js';
import { date, t } from '../i18n.js';
import { Ago, Empty, Modal, Tabs, useApp, useLoad } from '../ui.jsx';

const FILTERS = [
  ['all', 'Todas'],
  ['critical', 'sev.critical'],
  ['high', 'sev.high'],
  ['medium', 'sev.medium'],
  ['low', 'sev.low'],
];

export function DetectionModal({ id, onClose }) {
  const { call, can, toast, label, openPlayer } = useApp();
  const [d, reload] = useLoad('detections.get', { id });
  const [proof, setProof] = useState(null);

  useEffect(
    () =>
      onMessage((m) => {
        if (m.type === 'shotImage') setProof((p) => (p && p.id === m.id ? { ...p, image: m.image } : p));
      }),
    [],
  );

  if (!d) return null;
  const events = d.snapshot && Array.isArray(d.snapshot.events) ? d.snapshot.events : [];

  const showProof = () => {
    setProof({ id: d.shot, image: null });
    send('shotImage', { id: d.shot });
  };

  const markFp = async () => {
    const res = await call('detections.fp', { id });
    if (res) {
      toast(t('Hecho'));
      reload();
    }
  };

  return (
    <Modal
      title={label('rule', d.rule)}
      onClose={onClose}
      actions={
        <>
          {can('detections.falsepositive') && !d.fp && (
            <button className="btn" onClick={markFp}>
              {t('Marcar como falso positivo')}
            </button>
          )}
          {d.shot && can('players.screenshot') && !proof && (
            <button className="btn" onClick={showProof}>
              {t('Ver captura')}
            </button>
          )}
          {can('players.view') && (
            <button
              className="btn"
              onClick={() => {
                onClose();
                openPlayer(d.src);
              }}
            >
              {t('Jugador')}
            </button>
          )}
          <button className="btn primary" onClick={onClose}>
            {t('Cerrar')}
          </button>
        </>
      }
    >
      <div className="chips">
        <span className={`tag c-${d.severity}`}>{label('sev', d.severity)}</span>
        <span className="tag">{label('act', d.action)}</span>
        <span className="tag">
          {t('Riesgo')} {d.risk}
        </span>
        {d.fp && (
          <span className="tag c-ok">
            {t('Falso positivo')} · {d.fp}
          </span>
        )}
      </div>
      <div>
        <b>
          #{d.src} {d.name}
        </b>
        <div className="muted small">{date(d.t)}</div>
        <div className="mono muted selectable">{d.license}</div>
      </div>
      {proof && (
        <div className="tile" style={{ cursor: 'default' }}>
          {proof.image ? <img src={proof.image} alt="" /> : <span className="tile-none">{proof.image === false ? t('La captura ya no está en memoria.') : '…'}</span>}
        </div>
      )}
      <pre className="code mono">{JSON.stringify(d.details, null, 2)}</pre>
      {events.length > 0 && (
        <>
          <b>{t('Últimos eventos')}</b>
          <pre className="code mono">
            {events.map((e) => `${new Date(e.t * 1000).toLocaleTimeString()}  ${e.kind}  ${JSON.stringify(e.data ?? '')}`).join('\n')}
          </pre>
        </>
      )}
    </Modal>
  );
}

export default function Detections() {
  const { label, openDetection } = useApp();
  const [data] = useLoad('detections.list', null, ['detection']);
  const [filter, setFilter] = useState('all');
  const [query, setQuery] = useState('');

  const q = query.trim().toLowerCase();
  const list = (data ? data.detections : []).filter(
    (d) =>
      (filter === 'all' || d.severity === filter) &&
      (!q || d.name.toLowerCase().includes(q) || label('rule', d.rule).toLowerCase().includes(q)),
  );

  return (
    <>
      <div className="head">
        <h1>{t('Detecciones')}</h1>
        <Tabs tabs={FILTERS.map(([id, key]) => [id, id === 'all' ? key : label('sev', id)])} value={filter} onChange={setFilter} />
        <input className="input" style={{ width: 200 }} placeholder={t('Buscar')} value={query} onChange={(e) => setQuery(e.target.value)} />
      </div>
      <section className="card grow">
        <div className="cols">
          <span className="w-sm">{t('Gravedad')}</span>
          <span className="grow">{t('Detecciones')}</span>
          <span className="w-lg">{t('Jugador')}</span>
          <span className="w-lg">{t('Acción')}</span>
          <span className="w-sm" />
        </div>
        <div className="list grow">
          {list.length === 0 && <Empty>{t('Sin detecciones todavía.')}</Empty>}
          {list.map((d) => (
            <button key={d.id} className="item" onClick={() => openDetection(d.id)}>
              <span className="w-sm">
                <span className={`tag c-${d.severity}`}>{label('sev', d.severity)}</span>
              </span>
              <span className="grow title ellipsis" style={d.fp ? { textDecoration: 'line-through', opacity: 0.6 } : null}>
                {label('rule', d.rule)}
              </span>
              <span className="w-lg ellipsis">
                <span className="muted">#{d.src}</span> {d.name}
              </span>
              <span className="w-lg ellipsis muted">{label('act', d.action)}</span>
              <span className="w-sm muted small" style={{ textAlign: 'right' }}>
                <Ago t={d.t} />
              </span>
            </button>
          ))}
        </div>
      </section>
    </>
  );
}
