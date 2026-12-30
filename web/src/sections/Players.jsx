import { useState } from 'react';
import { t } from '../i18n.js';
import { Ago, Empty, RiskBar, riskClass, useApp, useLoad } from '../ui.jsx';

export default function Players() {
  const { openPlayer } = useApp();
  const [data] = useLoad('players.list', null, ['players']);
  const [query, setQuery] = useState('');
  const [sort, setSort] = useState('id');

  const q = query.trim().toLowerCase();
  let list = (data ? data.players : []).filter((p) => !q || p.name.toLowerCase().includes(q) || String(p.src) === q);
  if (sort === 'risk') list = [...list].sort((a, b) => b.risk - a.risk);

  return (
    <>
      <div className="head">
        <h1>
          {t('Jugadores')} <span className="muted" style={{ fontWeight: 500, fontSize: 14 }}>· {list.length}</span>
        </h1>
        <button className={`btn small${sort === 'risk' ? ' on' : ''}`} onClick={() => setSort(sort === 'risk' ? 'id' : 'risk')}>
          {t('Por riesgo')}
        </button>
        <input className="input" style={{ width: 240 }} placeholder={t('Buscar jugador o ID')} value={query} onChange={(e) => setQuery(e.target.value)} />
      </div>
      <section className="card grow">
        <div className="cols">
          <span className="w-id">ID</span>
          <span className="grow">{t('Jugador')}</span>
          <span className="w-lg">{t('Riesgo')}</span>
          <span className="w-sm">{t('Ping')}</span>
          <span className="w-sm">{t('Conectado')}</span>
        </div>
        <div className="list grow">
          {list.length === 0 && <Empty>{t('Nadie conectado.')}</Empty>}
          {list.map((p) => (
            <button key={p.src} className="item" onClick={() => openPlayer(p.src)}>
              <span className="w-id muted">#{p.src}</span>
              <span className="grow" style={{ display: 'flex', alignItems: 'center', gap: 8, minWidth: 0 }}>
                <span className="title ellipsis">{p.name}</span>
                {p.role && <span className="tag c-accent">{p.role}</span>}
                {p.observed && <span className="tag c-warning">{t('observado')}</span>}
              </span>
              <span className="w-lg" style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
                <RiskBar value={p.risk} />
                <span className={`title ${riskClass(p.risk)}`} style={{ width: 28, textAlign: 'right' }}>
                  {p.risk}
                </span>
              </span>
              <span className="w-sm muted">{p.ping} ms</span>
              <span className="w-sm muted small">
                <Ago t={p.joined} />
              </span>
            </button>
          ))}
        </div>
      </section>
    </>
  );
}
