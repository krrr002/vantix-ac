import { useEffect, useRef, useState } from 'react';
import { getFrame, onFrame, rpc } from './api.js';
import { t } from './i18n.js';
import { riskClass, useApp } from './ui.jsx';

export function useWatch(srcs, fps, width) {
  const { call, can } = useApp();
  const allowed = can('players.live');
  const key = srcs.join(',');

  useEffect(() => {
    if (allowed) call('screens.watch', { srcs, fps, width }, true);
  }, [allowed, key, fps, width]);

  useEffect(
    () => () => {
      if (allowed) rpc('screens.watch', { srcs: [] });
    },
    [allowed],
  );
}

export function LiveImage({ src }) {
  const img = useRef(null);
  const [has, setHas] = useState(false);

  useEffect(() => {
    const show = () => {
      const frame = getFrame(src);
      if (frame && img.current) {
        img.current.src = frame;
        setHas(true);
      }
    };
    setHas(false);
    show();
    return onFrame((id) => id === src && show());
  }, [src]);

  return (
    <>
      <img ref={img} alt="" hidden={!has} />
      {!has && <span className="tile-none">{t('sin señal')}</span>}
    </>
  );
}

export function Tile({ player, onClick }) {
  return (
    <button className={`tile${player.risk >= 60 ? ' hot' : ''}`} onClick={onClick}>
      <LiveImage src={player.src} />
      <span className="tile-name ellipsis">
        #{player.src} {player.name}
      </span>
      <span className={`tile-risk ${riskClass(player.risk)}`}>
        {t('riesgo')} {player.risk}
      </span>
    </button>
  );
}
