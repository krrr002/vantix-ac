import { createContext, useCallback, useContext, useEffect, useRef, useState } from 'react';
import { onPush } from './api.js';
import { ago, t } from './i18n.js';

export const AppContext = createContext(null);
export const useApp = () => useContext(AppContext);

export function usePush(kinds, fn) {
  const ref = useRef(fn);
  ref.current = fn;
  const key = kinds.join();
  useEffect(
    () =>
      onPush((kind, payload) => {
        if (key.split(',').includes(kind)) ref.current(payload, kind);
      }),
    [key],
  );
}

export function useLoad(name, args, kinds = []) {
  const { call } = useApp();
  const [data, setData] = useState(null);
  const key = JSON.stringify(args ?? null);
  const load = useCallback(async () => {
    const res = await call(name, args, true);
    if (res) setData(res);
  }, [name, key]);
  useEffect(() => {
    load();
  }, [load]);
  usePush(kinds, load);
  return [data, load, setData];
}

export function useTick(ms) {
  const [, set] = useState(0);
  useEffect(() => {
    const id = setInterval(() => set((n) => n + 1), ms);
    return () => clearInterval(id);
  }, [ms]);
}

export const ICONS = {
  home: 'M3 11l9-8 9 8M5 10v10h14V10',
  players:
    'M16 20v-1a4 4 0 0 0-4-4H7a4 4 0 0 0-4 4v1M9.5 11a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7M21 20v-1a4 4 0 0 0-3-3.9M15.5 4.2a3.5 3.5 0 0 1 0 6.6',
  detections: 'M12 3l10 18H2L12 3zM12 10v5M12 18v.5',
  screens: 'M3 4h8v7H3zM13 4h8v7h-8zM3 13h8v7H3zM13 13h8v7h-8z',
  visual: 'M2 12s3.6-7 10-7 10 7 10 7-3.6 7-10 7S2 12 2 12zM12 15a3 3 0 1 0 0-6 3 3 0 0 0 0 6',
  bans: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18M5.6 5.6l12.8 12.8',
  logs: 'M8 6h13M8 12h13M8 18h13M3.5 6h.5M3.5 12h.5M3.5 18h.5',
  rules: 'M4 6h10M18 6h2M4 12h4M12 12h8M4 18h12M14 4v4M8 10v4M16 16v4',
  discord: 'M4 5h16v11H9l-5 4V5z',
  search: 'M10.5 17a6.5 6.5 0 1 0 0-13 6.5 6.5 0 0 0 0 13M20 20l-4.6-4.6',
  settings:
    'M12 15.5a3.5 3.5 0 1 0 0-7 3.5 3.5 0 0 0 0 7M12 2v3M12 19v3M2 12h3M19 12h3M4.9 4.9l2.1 2.1M17 17l2.1 2.1M4.9 19.1L7 17M17 7l2.1-2.1',
  close: 'M6 6l12 12M18 6L6 18',
  reports: 'M5 21V4M5 4h12l-2 4 2 4H5',
  team: 'M12 3l8 3v6c0 4.6-3.3 8-8 9-4.7-1-8-4.4-8-9V6l8-3zM9 12l2 2 4-4',
  user: 'M12 12a4 4 0 1 0 0-8 4 4 0 0 0 0 8M4 21v-1a6 6 0 0 1 6-6h4a6 6 0 0 1 6 6v1',
  bug: 'M8 8a4 4 0 0 1 8 0M7 9h10v6a5 5 0 0 1-10 0V9zM12 11v9M3 13h4M17 13h4M4.5 6.5L7 9M19.5 6.5L17 9M4.5 20L7.5 17M19.5 20l-3-3',
  help: 'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18M9.6 9.4a2.5 2.5 0 1 1 3.7 2.2c-.8.5-1.3 1-1.3 2M12 17v.5',
  other: 'M4 5h16v11H9l-5 4V5zM8.5 10.5h.5M12 10.5h.5M15.5 10.5h.5',
  check: 'M5 12.5l4.5 4.5L19 7.5',
};

export function Icon({ name, size = 18 }) {
  return (
    <svg
      aria-hidden="true"
      viewBox="0 0 24 24"
      width={size}
      height={size}
      fill="none"
      stroke="currentColor"
      strokeWidth="1.8"
      strokeLinecap="round"
      strokeLinejoin="round"
      style={{ flexShrink: 0 }}
    >
      <path d={ICONS[name]} />
    </svg>
  );
}

export function Toggle({ on, onChange, disabled, label }) {
  return (
    <button
      type="button"
      role="switch"
      aria-checked={on}
      aria-label={label}
      disabled={disabled}
      className={`toggle${on ? ' on' : ''}`}
      onClick={() => onChange(!on)}
    />
  );
}

export function copyText(text) {
  const area = document.createElement('textarea');
  area.value = text;
  area.style.position = 'fixed';
  area.style.opacity = '0';
  document.body.appendChild(area);
  area.select();
  let ok = false;
  try {
    ok = document.execCommand('copy');
  } catch {
    ok = false;
  }
  area.remove();
  return ok;
}

export function CopyButton({ text, label = 'Copiar' }) {
  const { toast } = useApp();
  const copy = (e) => {
    e.stopPropagation();
    if (copyText(text)) toast(t('Copiado'));
    else toast(t('No se pudo copiar.'), 'danger');
  };
  return (
    <button type="button" className="btn small" onClick={copy}>
      {t(label)}
    </button>
  );
}

export function Field({ label, wide, children }) {
  return (
    <label className={`field${wide ? ' wide' : ''}`}>
      <span>{label}</span>
      {children}
    </label>
  );
}

export function Modal({ title, wide, onClose, children, actions }) {
  useEffect(() => {
    const onKey = (e) => {
      if (e.key === 'Escape') {
        e.stopPropagation();
        onClose();
      }
    };
    window.addEventListener('keydown', onKey, true);
    return () => window.removeEventListener('keydown', onKey, true);
  }, [onClose]);

  return (
    <div className="veil" onMouseDown={(e) => e.target === e.currentTarget && onClose()}>
      <div className={`modal${wide ? ' wide' : ''}`} role="dialog" aria-modal="true">
        {title && <h2>{title}</h2>}
        {children}
        {actions && <div className="modal-actions">{actions}</div>}
      </div>
    </div>
  );
}

export function Tabs({ tabs, value, onChange }) {
  return (
    <>
      {tabs.map(([id, label]) => (
        <button key={id} className={`btn small${value === id ? ' on' : ''}`} onClick={() => onChange(id)}>
          {t(label)}
        </button>
      ))}
    </>
  );
}

export function riskClass(risk) {
  if (risk >= 60) return 'c-danger';
  if (risk >= 30) return 'c-warning';
  return 'c-muted';
}

export function RiskBar({ value, max = 100 }) {
  return (
    <div className={`bar ${riskClass(value)}`}>
      <i style={{ width: `${Math.min(100, (value / max) * 100)}%` }} />
    </div>
  );
}

export function Empty({ children }) {
  return <div className="empty">{children}</div>;
}

export function Feed({ items, onPick }) {
  const { label } = useApp();
  if (!items.length) return <Empty>{t('Sin detecciones todavía.')}</Empty>;
  return items.map((d) => (
    <button key={d.id} className="item" style={{ display: 'block', padding: '8px 4px' }} onClick={() => onPick(d)}>
      <div className="feed-top">
        <b className={`c-${d.severity}`}>{label('sev', d.severity)}</b>
        <Ago t={d.t} />
      </div>
      <div className="feed-title ellipsis" style={d.fp ? { textDecoration: 'line-through' } : null}>
        {label('rule', d.rule)}
      </div>
      <div className="feed-bottom">
        <span className="ellipsis">
          #{d.src} {d.name}
        </span>
        <span className={`ellipsis c-${d.severity}`}>{label('act', d.action)}</span>
      </div>
    </button>
  ));
}


export function Ago({ t: time }) {
  useTick(15000);
  return <span>{ago(time)}</span>;
}
