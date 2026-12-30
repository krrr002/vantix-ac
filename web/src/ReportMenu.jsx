import { useEffect, useMemo, useState } from 'react';
import { ticket } from './api.js';
import { ago, errorText, t } from './i18n.js';
import { Icon } from './ui.jsx';

export const CATEGORIES = {
  player: {
    icon: 'user',
    tone: 'danger',
    name: 'Jugador',
    hint: 'Alguien hace trampas o no respeta las normas',
    ask: 'Cuenta qué ha hecho y dónde. Cuantos más detalles, antes se resuelve.',
  },
  bug: {
    icon: 'bug',
    tone: 'warning',
    name: 'Bug',
    hint: 'Algo del servidor no funciona como debería',
    ask: 'Qué estabas haciendo, qué esperabas que pasara y qué ha pasado.',
  },
  help: {
    icon: 'help',
    tone: 'info',
    name: 'Ayuda',
    hint: 'Necesitas que alguien del equipo te atienda',
    ask: 'Explica en qué necesitas ayuda.',
  },
  other: {
    icon: 'other',
    tone: 'muted',
    name: 'Otro',
    hint: 'Cualquier otra cosa que quieras contarnos',
    ask: 'Escribe lo que nos quieras decir.',
  },
};

export const STATES = {
  open: ['Pendiente', 'warning'],
  attended: ['Atendido', 'ok'],
};

const MIN = 10;

function Mine({ list }) {
  if (!list.length) return <div className="ticket-empty">{t('Todavía no has enviado ningún reporte.')}</div>;
  return (
    <div className="ticket-mine">
      {list.map((r) => {
        const cat = CATEGORIES[r.category] || CATEGORIES.other;
        const [state, tone] = STATES[r.state] || STATES.open;
        return (
          <div key={r.id} className="ticket-row">
            <div className={`ticket-icon tone-${cat.tone}`}>
              <Icon name={cat.icon} size={18} />
            </div>
            <div className="grow" style={{ minWidth: 0 }}>
              <div className="ticket-row-top">
                <b>
                  #{r.id} · {t(cat.name)}
                </b>
                <span className="muted small">{ago(r.t)}</span>
                <span className={`tag c-${tone}`}>{t(state)}</span>
              </div>
              <div className="ticket-row-text">{r.text}</div>
              {r.by && (
                <div className="muted small" style={{ marginTop: 4 }}>
                  {t('Atendido por')} {r.by}
                </div>
              )}
            </div>
          </div>
        );
      })}
    </div>
  );
}

export default function ReportMenu({ data, onClose }) {
  const [tab, setTab] = useState('new');
  const [category, setCategory] = useState(null);
  const [text, setText] = useState('');
  const [target, setTarget] = useState(null);
  const [query, setQuery] = useState('');
  const [mine, setMine] = useState(data.mine || []);
  const [sending, setSending] = useState(false);
  const [error, setError] = useState(null);
  const [sent, setSent] = useState(null);

  const max = data.max || 600;
  const players = data.players || [];
  const cat = category && CATEGORIES[category];
  const length = text.trim().length;

  useEffect(() => {
    const onKey = (e) => {
      if (e.key === 'Escape') onClose();
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [onClose]);

  const shown = useMemo(() => {
    const q = query.trim().toLowerCase();
    return players.filter((p) => !q || p.name.toLowerCase().includes(q) || String(p.src) === q).slice(0, 40);
  }, [players, query]);

  const pick = (id) => {
    setCategory(id);
    setError(null);
    if (id !== 'player') setTarget(null);
  };

  const submit = async () => {
    if (sending || length < MIN) return;
    setSending(true);
    setError(null);
    const res = await ticket('send', { category, text: text.trim(), target });
    setSending(false);
    if (!res || res.error) {
      setError(errorText(res ? res.error : 'timeout'));
      return;
    }
    setMine(res.mine || mine);
    setSent(res.id);
  };

  const again = () => {
    setSent(null);
    setCategory(null);
    setText('');
    setTarget(null);
    setTab('mine');
  };

  return (
    <div className="stage">
      <div className="ticket" role="dialog" aria-modal="true" aria-label={t('Centro de reportes')}>
        <header className="ticket-head">
          <div className="brand-mark" />
          <div className="grow">
            <h1>{t('Centro de reportes')}</h1>
            <div className="muted">{t('Lo que envíes aquí le llega al equipo al momento.')}</div>
          </div>
          <div className="seg">
            <button className={tab === 'new' ? 'on' : ''} onClick={() => setTab('new')}>
              {t('Nuevo')}
            </button>
            <button className={tab === 'mine' ? 'on' : ''} onClick={() => setTab('mine')}>
              {t('Mis reportes')}
              {mine.length > 0 && <i>{mine.length}</i>}
            </button>
          </div>
          <button className="ticket-close" onClick={onClose} aria-label={t('Cerrar')}>
            <Icon name="close" size={18} />
          </button>
        </header>

        {tab === 'mine' && <Mine list={mine} />}

        {tab === 'new' && sent !== null && (
          <div className="ticket-done">
            <div className="ticket-check">
              <Icon name="check" size={30} />
            </div>
            <h2>
              {t('Reporte enviado')} · #{sent}
            </h2>
            <div className="muted">{t('El equipo ya lo tiene. Te avisaremos cuando alguien vaya a atenderte.')}</div>
            <div className="row" style={{ gap: 10, justifyContent: 'center' }}>
              <button className="btn" onClick={again}>
                {t('Ver mis reportes')}
              </button>
              <button className="btn primary" onClick={onClose}>
                {t('Cerrar')}
              </button>
            </div>
          </div>
        )}

        {tab === 'new' && sent === null && (
          <>
            <div className="ticket-step">{t('¿Qué quieres reportar?')}</div>
            <div className="cats">
              {(data.categories || Object.keys(CATEGORIES)).map((id) => {
                const c = CATEGORIES[id];
                if (!c) return null;
                return (
                  <button key={id} className={`cat tone-${c.tone}${category === id ? ' on' : ''}`} onClick={() => pick(id)} aria-pressed={category === id}>
                    <span className="ticket-icon">
                      <Icon name={c.icon} size={20} />
                    </span>
                    <b>{t(c.name)}</b>
                    <span>{t(c.hint)}</span>
                  </button>
                );
              })}
            </div>

            {cat && (
              <div className="ticket-form">
                {category === 'player' && (
                  <div>
                    <div className="ticket-step">
                      {t('¿A quién?')} <span className="muted">· {t('opcional')}</span>
                    </div>
                    <div className="row" style={{ gap: 10, alignItems: 'flex-start' }}>
                      <input className="input" style={{ width: 190 }} placeholder={t('Nombre o ID')} value={query} onChange={(e) => setQuery(e.target.value)} />
                      <div className="ticket-players">
                        {shown.length === 0 && <span className="muted small">{t('Nadie con ese nombre.')}</span>}
                        {shown.map((p) => (
                          <button key={p.src} className={`btn small${target === p.src ? ' on' : ''}`} onClick={() => setTarget(target === p.src ? null : p.src)}>
                            #{p.src} {p.name}
                            {p.near && <em>{t('cerca')}</em>}
                          </button>
                        ))}
                      </div>
                    </div>
                  </div>
                )}
                <div>
                  <div className="ticket-step">{t('Cuéntanos qué pasa')}</div>
                  <textarea
                    className="textarea"
                    autoFocus
                    rows={4}
                    maxLength={max}
                    placeholder={t(cat.ask)}
                    value={text}
                    onChange={(e) => setText(e.target.value)}
                  />
                </div>
                <div className="ticket-foot">
                  <span className={error ? 'c-danger' : 'muted'}>{error || t('Se adjuntan tu posición y la hora automáticamente.')}</span>
                  <span className="muted small">
                    {length} / {max}
                  </span>
                  <button className="btn primary" disabled={sending || length < MIN} onClick={submit}>
                    {t(sending ? 'Enviando…' : 'Enviar reporte')}
                  </button>
                </div>
              </div>
            )}
          </>
        )}
      </div>
    </div>
  );
}
