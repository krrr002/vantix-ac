import { useEffect, useRef, useState } from 'react';
import { inGame, onMessage, send } from '../api.js';
import { date, errorText, t } from '../i18n.js';
import { LiveImage, Tile, useWatch } from '../live.jsx';
import { canRecord, startRecording, uploadRecording } from '../record.js';
import { CopyButton, Empty, Modal, Tabs, useApp, useLoad, usePush } from '../ui.jsx';

const CLIP = 20;

function clock(seconds) {
  const s = Math.floor(seconds);
  return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`;
}

export default function Screens() {
  const { call, can, toast, clipTarget, clearClip } = useApp();
  const [data] = useLoad('players.list', null, ['players']);
  const [gallery] = useLoad('screens.shots', null, ['shot']);
  const [recorded, reloadRecorded] = useLoad('screens.recordings');
  const [grid, setGrid] = useState(2);
  const [fps, setFps] = useState(2);
  const [picked, setPicked] = useState([]);
  const [big, setBig] = useState(null);
  const [shot, setShot] = useState(null);
  const [rec, setRec] = useState(null);
  const stopper = useRef(null);
  const sending = useRef(null);

  const players = data ? data.players : [];
  const size = grid * grid;
  const chosen = picked.length
    ? players.filter((p) => picked.includes(p.src)).slice(0, size)
    : [...players].sort((a, b) => b.risk - a.risk).slice(0, size);
  const bigPlayer = big === null ? null : players.find((p) => p.src === big);

  useWatch(bigPlayer ? [bigPlayer.src] : chosen.map((p) => p.src), bigPlayer ? (rec ? 5 : 3) : fps, bigPlayer ? 854 : grid === 2 ? 480 : 320);

  useEffect(
    () =>
      onMessage((m) => {
        if (m.type === 'shotImage') setShot((s) => (s && s.id === m.id ? { ...s, image: m.image } : s));
      }),
    [],
  );

  usePush(['recording'], (payload) => {
    if (!payload) return;
    if (payload.token === sending.current) {
      sending.current = null;
      if (payload.error) toast(errorText(payload.error), 'danger');
      else toast(t('Grabación enviada a Discord'));
    }
    reloadRecorded();
  });

  useEffect(() => () => stopper.current && stopper.current(), []);

  const capture = async (src) => {
    const res = await call('screens.shot', { src });
    if (res) toast(t('Captura pedida'));
  };

  const record = async (player, seconds) => {
    if (!canRecord) return toast(t('Este navegador no puede grabar.'), 'danger');
    const res = await call('screens.record', { src: player.src, seconds });
    if (!res) return undefined;
    setRec({ src: player.src, seconds: 0, max: res.maxSeconds });
    stopper.current = startRecording(player.src, {
      maxSeconds: res.maxSeconds,
      maxBytes: res.maxBytes,
      onTick: (seconds) => setRec((r) => (r ? { ...r, seconds } : r)),
      onDone: (blob, seconds) => {
        stopper.current = null;
        setRec(null);
        sending.current = res.token;
        toast(t('Enviando la grabación…'));
        uploadRecording(res.token, blob, seconds);
      },
    });
    return undefined;
  };

  const stopRecording = () => stopper.current && stopper.current();

  // A clip asked for from a player card: open that screen, let the image arrive and record.
  useEffect(() => {
    if (clipTarget === null || !data) return;
    const player = data.players.find((p) => p.src === clipTarget);
    clearClip();
    if (!player) return;
    setBig(player.src);
    setTimeout(() => record(player, CLIP), 1500);
  }, [clipTarget, data]);

  const closeBig = () => {
    stopRecording();
    setBig(null);
  };

  useEffect(() => {
    if (!bigPlayer) return undefined;
    const onKey = (e) => {
      if (e.key.toLowerCase() === 'c') capture(bigPlayer.src);
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [bigPlayer && bigPlayer.src]);

  const toggle = (src) => setPicked((list) => (list.includes(src) ? list.filter((x) => x !== src) : [...list, src].slice(-size)));

  const openShot = (s) => {
    setShot({ ...s, image: null });
    send('shotImage', { id: s.id });
  };

  const shots = gallery ? gallery.shots : [];
  const recordings = recorded && recorded.recordings ? recorded.recordings : [];
  const unlinked = recorded && recorded.linked === false;

  return (
    <>
      <div className="head">
        <h1>{t('Pantallas')}</h1>
        <Tabs
          tabs={[
            [2, '2 × 2'],
            [3, '3 × 3'],
          ]}
          value={grid}
          onChange={setGrid}
        />
        {can('players.live') && (
          <select className="select" value={fps} onChange={(e) => setFps(Number(e.target.value))} aria-label={t('Fotogramas por segundo')}>
            {[1, 2, 3, 5].map((n) => (
              <option key={n} value={n}>
                {n} fps
              </option>
            ))}
          </select>
        )}
      </div>
      <div className="scroll">
        <section className="card">
          <div className="chips" style={{ maxHeight: 68, overflowY: 'auto' }}>
            {players.map((p) => (
              <button key={p.src} className={`btn small${picked.includes(p.src) ? ' on' : ''}`} onClick={() => toggle(p.src)}>
                #{p.src} {p.name}
              </button>
            ))}
          </div>
          {chosen.length ? (
            <div className="tiles" style={{ gridTemplateColumns: `repeat(${grid}, minmax(0, 1fr))` }}>
              {chosen.map((p) => (
                <Tile key={p.src} player={p} onClick={() => setBig(p.src)} />
              ))}
            </div>
          ) : (
            <Empty>{t('Nadie conectado.')}</Empty>
          )}
          <div className="strip">
            <span>{picked.length ? `${picked.length} / ${size}` : t('Por riesgo')}</span>
            <span className="c-accent">{t('Clic para ampliar, grabar o sacar captura')}</span>
          </div>
        </section>
        <section className="card">
          <h2>{t('Capturas')}</h2>
          {shots.length === 0 && <div className="muted">{t('Sin capturas en esta sesión.')}</div>}
          <div className="shots">
            {shots.map((s) => (
              <button key={s.id} className="item" style={{ display: 'block', background: 'var(--inner)', borderRadius: 12, border: 0 }} onClick={() => openShot(s)}>
                <div className="title ellipsis">
                  #{s.src} {s.name}
                </div>
                <div className="muted small ellipsis">
                  {date(s.t)} · {s.by}
                </div>
              </button>
            ))}
          </div>
        </section>
        {can('players.record') && (
          <section className="card">
            <h2>{t('Grabaciones')}</h2>
            {unlinked && (
              <div className="banner">{t('Discord no está vinculado. Añade un webhook en Discord > Grabaciones y capturas para poder grabar.')}</div>
            )}
            {!unlinked && recordings.length === 0 && <div className="muted">{t('Sin grabaciones en esta sesión.')}</div>}
            <div>
              {recordings.map((r) => (
                <div key={r.id} className="item">
                  <div className="grow col" style={{ minWidth: 0 }}>
                    <div className="title ellipsis">
                      #{r.src} {r.name} · {clock(r.seconds)}
                    </div>
                    <div className="muted small ellipsis">
                      {date(r.t)} · {r.by}
                    </div>
                  </div>
                  {!inGame && r.url && (
                    <a className="btn small" href={r.url} download={`vantix-${r.src}.webm`}>
                      {t('Descargar')}
                    </a>
                  )}
                  {r.url && <CopyButton text={r.url} label="Copiar enlace de descarga" />}
                </div>
              ))}
            </div>
          </section>
        )}
      </div>
      {bigPlayer && (
        <Modal
          wide
          title={`#${bigPlayer.src} ${bigPlayer.name}`}
          onClose={closeBig}
          actions={
            <>
              {rec && (
                <span className="rec">
                  <i /> REC {clock(rec.seconds)} / {clock(rec.max)}
                </span>
              )}
              {can('players.record') &&
                (rec ? (
                  <button className="btn danger" onClick={stopRecording}>
                    {t('Detener y enviar')}
                  </button>
                ) : (
                  <>
                    <button className="btn" onClick={() => record(bigPlayer, CLIP)}>
                      {t('Clip 20 s')}
                    </button>
                    <button className="btn" onClick={() => record(bigPlayer)}>
                      {t('Grabar')}
                    </button>
                  </>
                ))}
              <button className="btn primary" onClick={() => capture(bigPlayer.src)}>
                {t('Captura')}
              </button>
              <button className="btn" onClick={closeBig}>
                {t('Cerrar')}
              </button>
            </>
          }
        >
          <div className="tile" style={{ cursor: 'default' }}>
            <LiveImage src={bigPlayer.src} />
          </div>
        </Modal>
      )}
      {shot && (
        <Modal
          wide
          title={`#${shot.src} ${shot.name} · ${date(shot.t)}`}
          onClose={() => setShot(null)}
          actions={
            <button className="btn" onClick={() => setShot(null)}>
              {t('Cerrar')}
            </button>
          }
        >
          <div className="tile" style={{ cursor: 'default' }}>
            {shot.image ? <img src={shot.image} alt="" /> : <span className="tile-none">…</span>}
          </div>
        </Modal>
      )}
    </>
  );
}
