import { useState } from 'react';
import { date, t } from '../i18n.js';
import { CopyButton, Empty, Field, Modal, Tabs, useApp, useLoad } from '../ui.jsx';

function status(ban) {
  if (ban.active) return ['Activo', 'c-danger'];
  if (ban.revokedBy) return ['Retirado', 'c-ok'];
  return ['Caducado', 'c-muted'];
}

function BanModal({ ban, onClose, onChange }) {
  const { call, can, toast } = useApp();
  const [reason, setReason] = useState(ban.reason);
  const [duration, setDuration] = useState('');
  const [showIds, setShowIds] = useState(false);
  const [label, cls] = status(ban);
  const ids = Array.isArray(ban.ids) ? ban.ids : [];

  const revoke = async () => {
    const res = await call('bans.revoke', { id: ban.id });
    if (res) {
      toast(t('Hecho'));
      onChange();
    }
  };

  const save = async () => {
    const args = { id: ban.id, reason };
    if (duration) args.duration = duration;
    const res = await call('bans.edit', args);
    if (res) {
      toast(t('Guardado'));
      onChange();
    }
  };

  return (
    <Modal
      title={`${ban.id} · ${ban.name}`}
      onClose={onClose}
      actions={
        <>
          {ban.active && can('sanction.unban') && (
            <button className="btn danger" onClick={revoke}>
              {t('Desbanear')}
            </button>
          )}
          {ban.active && can('bans.edit') && (
            <button className="btn primary" onClick={save}>
              {t('Guardar')}
            </button>
          )}
          <button className="btn" onClick={onClose}>
            {t('Cerrar')}
          </button>
        </>
      }
    >
      <div className="chips">
        <span className={`tag ${cls}`}>{t(label)}</span>
        <span className="tag">
          {t('Por')} {ban.by}
        </span>
        {ban.evasions > 0 && (
          <span className="tag c-warning">
            {t('Evasiones')} {ban.evasions}
          </span>
        )}
        {ban.revokedBy && (
          <span className="tag">
            {t('Retirado')} · {ban.revokedBy}
          </span>
        )}
      </div>
      <div className="kv">
        <div>
          <span className="muted small">{t('Fecha')}</span>
          <b style={{ fontSize: 14 }}>{date(ban.at)}</b>
        </div>
        <div>
          <span className="muted small">{t('Caduca')}</span>
          <b style={{ fontSize: 14 }}>{ban.expires ? date(ban.expires) : t('Permanente')}</b>
        </div>
      </div>
      <div>
        <div className="item">
          <button className="expand grow" aria-expanded={showIds} onClick={() => setShowIds(!showIds)}>
            <span className={`arrow${showIds ? ' open' : ''}`} />
            <span className="title">{t('Identificadores')}</span>
            <span className="muted small">
              {ids.length} + {ban.tokens} HW
            </span>
          </button>
          <CopyButton text={ids.join('\n')} />
        </div>
        {showIds && (
          <div className="mono selectable muted" style={{ lineHeight: 1.8, wordBreak: 'break-all', padding: '6px 10px 10px 34px' }}>
            {ids.map((id) => (
              <div key={id}>{id}</div>
            ))}
          </div>
        )}
      </div>
      {ban.active && can('bans.edit') ? (
        <div className="form">
          <Field label={t('Motivo')} wide>
            <input className="input" maxLength={300} value={reason} onChange={(e) => setReason(e.target.value)} />
          </Field>
          <Field label={t('Nueva duración desde ahora')} wide>
            <select className="select" value={duration} onChange={(e) => setDuration(e.target.value)}>
              <option value="">{t('Sin cambios')}</option>
              {['1h', '12h', '1d', '7d', '30d'].map((d) => (
                <option key={d} value={d}>
                  {d}
                </option>
              ))}
              <option value="perm">{t('Permanente')}</option>
            </select>
          </Field>
        </div>
      ) : (
        <div className="selectable">{ban.reason}</div>
      )}
    </Modal>
  );
}

export default function Bans() {
  const [data, reload] = useLoad('bans.list');
  const [filter, setFilter] = useState('active');
  const [query, setQuery] = useState('');
  const [open, setOpen] = useState(null);

  const q = query.trim().toLowerCase();
  const list = (data ? data.bans : []).filter(
    (b) =>
      (filter === 'all' || b.active) &&
      (!q || b.name.toLowerCase().includes(q) || b.id.toLowerCase().includes(q) || b.reason.toLowerCase().includes(q)),
  );

  return (
    <>
      <div className="head">
        <h1>
          {t('Baneos')} <span className="muted" style={{ fontWeight: 500, fontSize: 14 }}>· {list.length}</span>
        </h1>
        <Tabs
          tabs={[
            ['active', 'Activo'],
            ['all', 'Todas'],
          ]}
          value={filter}
          onChange={setFilter}
        />
        <input className="input" style={{ width: 220 }} placeholder={t('Buscar')} value={query} onChange={(e) => setQuery(e.target.value)} />
      </div>
      <section className="card grow">
        <div className="cols">
          <span className="w-sm">ID</span>
          <span className="w-md">{t('Jugador')}</span>
          <span className="grow">{t('Motivo')}</span>
          <span className="w-md">{t('Por')}</span>
          <span className="w-md">{t('Caduca')}</span>
          <span className="w-sm" />
        </div>
        <div className="list grow">
          {list.length === 0 && <Empty>{t('Sin baneos.')}</Empty>}
          {list.map((b) => {
            const [label, cls] = status(b);
            return (
              <button key={b.id} className="item" onClick={() => setOpen(b)}>
                <span className="w-sm mono">{b.id}</span>
                <span className="w-md title ellipsis">{b.name}</span>
                <span className="grow ellipsis muted">{b.reason}</span>
                <span className="w-md ellipsis muted">{b.by}</span>
                <span className="w-md muted small">{b.expires ? date(b.expires) : t('Permanente')}</span>
                <span className="w-sm" style={{ textAlign: 'right' }}>
                  <span className={`tag ${cls}`}>{t(label)}</span>
                </span>
              </button>
            );
          })}
        </div>
      </section>
      {open && (
        <BanModal
          ban={open}
          onClose={() => setOpen(null)}
          onChange={() => {
            setOpen(null);
            reload();
          }}
        />
      )}
    </>
  );
}
