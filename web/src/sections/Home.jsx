import { useEffect, useState } from 'react';
import { t } from '../i18n.js';
import { Tile, useWatch } from '../live.jsx';
import { Empty, Feed, Modal, RiskBar, riskClass, useApp, useLoad, usePush } from '../ui.jsx';

const MODES = [
  ['six', '3 × 2'],
  ['nine', '3 × 3'],
  ['round', 'Ronda'],
];

function Stat({ label, value, sub }) {
  return (
    <div className="stat">
      <div className="stat-label">{t(label)}</div>
      <div>
        <span className="stat-value">{value}</span>
        <span className="stat-sub">{sub}</span>
      </div>
    </div>
  );
}

export default function Home() {
  const { boot, call, can, toast, openPlayer, openDetection } = useApp();
  const [data, reload] = useLoad('dashboard', null, ['players', 'status']);
  const [feed, setFeed] = useState([]);
  const [mode, setMode] = useState('six');
  const [page, setPage] = useState(0);
  const [panic, setPanic] = useState(false);

  useEffect(() => {
    if (data) setFeed(data.feed);
  }, [data]);
  usePush(['detection'], (d) => setFeed((list) => [d, ...list].slice(0, 30)));

  useEffect(() => {
    const id = setInterval(reload, 5000);
    return () => clearInterval(id);
  }, [reload]);

  useEffect(() => {
    if (mode !== 'round') return undefined;
    const id = setInterval(() => setPage((n) => n + 1), 15000);
    return () => clearInterval(id);
  }, [mode]);

  const players = data ? data.players : [];
  const size = mode === 'nine' ? 9 : 6;
  const pages = Math.max(1, Math.ceil(players.length / size));
  const start = mode === 'round' ? (page % pages) * size : 0;
  const tiles = players.slice(start, start + size);
  const next = mode === 'round' && pages > 1 ? players[((page + 1) % pages) * size] : null;

  useWatch(
    tiles.map((p) => p.src),
    1,
    320,
  );

  if (!data) return null;
  const { stats, status } = data;

  const lock = async () => {
    const res = await call('panic.lock', { on: !status.lock });
    if (res) {
      toast(t('Hecho'));
      setPanic(false);
      reload();
    }
  };

  return (
    <>
      <div className="stats">
        <Stat label="Jugadores" value={stats.players} sub={`${t('de')} ${boot.maxPlayers}`} />
        <Stat label="Detecciones 24 h" value={stats.detections} sub={`${stats.critical} ${t('críticas')}`} />
        <Stat label="Baneos 24 h" value={stats.bans} sub={`${stats.evasions} ${t('por evasión')}`} />
        <Stat label="En observación" value={stats.observed} sub={`${t('de')} ${stats.players} ${t('conectados')}`} />
      </div>
      <div className="row grow">
        <section className="card grow" style={{ overflowY: 'auto' }}>
          <h2>
            <span style={{ flex: 1 }}>
              {t('Pantallas en vivo')}{' '}
              <span className="sub">
                · {tiles.length} {t('de')} {players.length}
              </span>
            </span>
            {MODES.map(([id, label]) => (
              <button key={id} className={`btn small${mode === id ? ' on' : ''}`} onClick={() => setMode(id)}>
                {t(label)}
              </button>
            ))}
          </h2>
          {tiles.length ? (
            <div className="tiles" style={{ gridTemplateColumns: 'repeat(3, minmax(0, 1fr))' }}>
              {tiles.map((p) => (
                <Tile key={p.src} player={p} onClick={() => openPlayer(p.src)} />
              ))}
            </div>
          ) : (
            <Empty>{t('Nadie conectado.')}</Empty>
          )}
          {next && (
            <div className="strip">
              <span>
                {t('Ronda')} 15 s ·{' '}
                <b style={{ color: 'var(--text)' }}>
                  #{next.src} {next.name}
                </b>
              </span>
            </div>
          )}
          <h3>{t('Riesgo más alto')}</h3>
          {players.slice(0, 3).map((p) => (
            <button key={p.src} className="item" style={{ minHeight: 26, padding: '2px 0', border: 0 }} onClick={() => openPlayer(p.src)}>
              <span className="w-md ellipsis title" style={{ fontSize: 13 }}>
                #{p.src} {p.name}
              </span>
              <RiskBar value={p.risk} />
              <span className={`title ${riskClass(p.risk)}`} style={{ width: 28, textAlign: 'right', fontSize: 13 }}>
                {p.risk}
              </span>
            </button>
          ))}
        </section>
        <section className="card" style={{ width: 290, flexShrink: 0 }}>
          <h2>{t('Detecciones en vivo')}</h2>
          <div className="list grow">
            <Feed items={feed} onPick={(d) => (can('detections.view') ? openDetection(d.id) : null)} />
          </div>
          {can('panic.use') && (
            <button className="btn danger" style={{ height: 40, flexShrink: 0 }} onClick={() => setPanic(true)}>
              {t('Modo pánico')}
            </button>
          )}
        </section>
      </div>
      {panic && (
        <Modal
          title={t('Modo pánico')}
          onClose={() => setPanic(false)}
          actions={
            <>
              <button className="btn" onClick={() => setPanic(false)}>
                {t('Cancelar')}
              </button>
              <button className="btn danger" onClick={lock}>
                {t(status.lock ? 'Abrir entrada' : 'Cerrar entrada')}
              </button>
            </>
          }
        >
          <div className="muted">{t('Con la entrada cerrada nadie nuevo puede conectarse. Los que ya están dentro siguen jugando.')}</div>
        </Modal>
      )}
    </>
  );
}
