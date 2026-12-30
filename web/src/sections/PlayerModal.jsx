import { useState } from 'react';
import { date, playtime, t } from '../i18n.js';
import { GROUPS, groupName } from '../names.js';
import { Ago, CopyButton, Empty, Field, Modal, riskClass, useApp, useLoad } from '../ui.jsx';

const DURATIONS = ['1h', '12h', '1d', '3d', '7d', '30d'];

function ActionForm({ action, player, onClose, onDone }) {
  const { call, can, toast } = useApp();
  const [values, setValues] = useState({ duration: '1d', what: '*', minutes: 10 });
  const set = (key) => (e) => setValues({ ...values, [key]: e.target.value });

  const submit = async () => {
    const args = { src: player.src, action: action.id, ...values };
    if (action.id === 'watch') args.on = true;
    if (action.id === 'ban' && values.duration === 'perm') args.duration = null;
    const res = await call('players.action', args);
    if (res) {
      toast(t('Hecho'));
      onDone(action.gone);
    }
  };

  return (
    <Modal
      title={`${t(action.label)} · ${player.name}`}
      onClose={onClose}
      actions={
        <>
          <button className="btn" onClick={onClose}>
            {t('Cancelar')}
          </button>
          <button className={`btn ${action.gone ? 'danger' : 'primary'}`} onClick={submit}>
            {t('Confirmar')}
          </button>
        </>
      }
    >
      {action.fields.includes('duration') && (
        <Field label={t('Duración')}>
          <select className="select" value={values.duration} onChange={set('duration')}>
            {DURATIONS.map((d) => (
              <option key={d} value={d}>
                {d}
              </option>
            ))}
            {can('sanction.permban') && <option value="perm">{t('Permanente')}</option>}
          </select>
        </Field>
      )}
      {action.fields.includes('what') && (
        <Field label={t('Regla o grupo')}>
          <select className="select" value={values.what} onChange={set('what')}>
            {GROUPS.map((g) => (
              <option key={g} value={g}>
                {groupName(g)}
              </option>
            ))}
          </select>
        </Field>
      )}
      {action.fields.includes('minutes') && (
        <Field label={t('Minutos')}>
          <input className="input" type="number" min="1" max="720" value={values.minutes} onChange={set('minutes')} />
        </Field>
      )}
      {action.fields.includes('reason') && (
        <Field label={t('Motivo')}>
          <input className="input" autoFocus maxLength={200} value={values.reason || ''} onChange={set('reason')} />
        </Field>
      )}
      {action.fields.includes('text') && (
        <Field label={t('Texto')}>
          <textarea className="textarea" autoFocus rows={3} maxLength={400} value={values.text || ''} onChange={set('text')} />
        </Field>
      )}
    </Modal>
  );
}

const ACTIONS = [
  { id: 'warn', label: 'Advertir', perm: 'sanction.warn', fields: ['text'] },
  { id: 'kick', label: 'Expulsar', perm: 'sanction.kick', fields: ['reason'], gone: true },
  { id: 'ban', label: 'Banear', perm: 'sanction.tempban', fields: ['duration', 'reason'], gone: true },
  { id: 'exempt', label: 'Eximir', perm: 'players.exempt', fields: ['what', 'minutes'] },
  { id: 'note', label: 'Añadir nota', perm: 'players.notes', fields: ['text'] },
  { id: 'watch', label: 'Vigilar', perm: 'players.watch', fields: ['reason'] },
];

export default function PlayerModal({ src, onClose }) {
  const { call, can, toast, label, me, openDetection, clip } = useApp();
  const [p, reload] = useLoad('players.get', { src }, ['detection']);
  const [form, setForm] = useState(null);

  if (!p) return null;

  const quick = async (action, extra) => {
    const res = await call('players.action', { src, action, ...extra });
    if (res) {
      toast(t('Hecho'));
      reload();
    }
  };

  const spectate = async () => {
    const res = await call('spectate.start', { src });
    if (res) onClose();
  };

  const shot = async () => {
    const res = await call('screens.shot', { src });
    if (res) toast(t('Captura pedida'));
  };

  const notes = Array.isArray(p.notes) ? p.notes : [];
  const info = Array.isArray(p.info) ? p.info : [];
  const signals = p.fp && Array.isArray(p.fp.reasons) ? p.fp.reasons : [];

  return (
    <Modal wide onClose={onClose}>
      <div className="head">
        <div className="avatar">{p.name.slice(0, 1).toUpperCase()}</div>
        <h1>
          {p.name} <span className="muted" style={{ fontWeight: 500 }}>#{p.src}</span>
        </h1>
        {p.role && <span className="tag c-accent">{p.role}</span>}
        {p.staff && <span className="tag c-ok">{t('Staff de Discord')}</span>}
        {p.observed && <span className="tag c-warning">{t('observado')}</span>}
        {p.watch && <span className="tag c-danger">{t('Vigilar')}</span>}
        {p.frozen && <span className="tag c-info">{t('Congelado')}</span>}
        <button className="btn small" onClick={onClose}>
          {t('Cerrar')}
        </button>
      </div>

      <div className="kv">
        <div>
          <span className="muted small">{t('Riesgo')}</span>
          <b className={riskClass(p.risk)}>{p.risk}</b>
        </div>
        <div>
          <span className="muted small">{t('Ping')}</span>
          <b>{p.ping} ms</b>
        </div>
        <div>
          <span className="muted small">{t('Detecciones totales')}</span>
          <b>{p.totalDetections}</b>
        </div>
        <div>
          <span className="muted small">{t('Entradas')}</span>
          <b>{p.joins || 1}</b>
        </div>
        <div>
          <span className="muted small">{t('Tiempo en el servidor')}</span>
          <b style={{ fontSize: 14 }}>{playtime(p.playtime)}</b>
        </div>
        <div>
          <span className="muted small">{t('Primera vez')}</span>
          <b style={{ fontSize: 14 }}>{date(p.first)}</b>
        </div>
      </div>

      <div className="chips">
        {ACTIONS.filter((a) => can(a.perm) && !(a.id === 'watch' && p.watch)).map((a) => (
          <button key={a.id} className={`btn small${a.gone ? ' danger' : ''}`} onClick={() => setForm(a)}>
            {t(a.label)}
          </button>
        ))}
        {can('players.watch') && p.watch && (
          <button className="btn small" onClick={() => quick('watch', { on: false })}>
            {t('Dejar de vigilar')}
          </button>
        )}
        {can('players.spectate') && p.src !== me.src && (
          <button className="btn small" onClick={spectate}>
            {t('Espectar')}
          </button>
        )}
        {can('players.freeze') && (
          <button className={`btn small${p.frozen ? ' on' : ''}`} onClick={() => quick('freeze')}>
            {t(p.frozen ? 'Descongelar' : 'Congelar')}
          </button>
        )}
        {can('players.teleport') && p.src !== me.src && (
          <>
            <button className="btn small" onClick={() => quick('goto')}>
              {t('Ir')}
            </button>
            <button className="btn small" onClick={() => quick('bring')}>
              {t('Traer')}
            </button>
            {p.back && (
              <button className="btn small" onClick={() => quick('return')}>
                {t('Devolver')}
              </button>
            )}
          </>
        )}
        {can('players.screenshot') && (
          <button className="btn small" onClick={shot}>
            {t('Captura')}
          </button>
        )}
        {can('players.record') && can('players.screenshot') && (
          <button className="btn small" onClick={() => clip(src)}>
            {t('Clip 20 s')}
          </button>
        )}
        {can('detections.falsepositive') && p.risk > 0 && (
          <button className="btn small" onClick={() => quick('calm')}>
            {t('Poner riesgo a cero')}
          </button>
        )}
      </div>

      <div className="row">
        <div className="grow" style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
          {info.length > 0 && (
            <div className="small" style={{ lineHeight: 1.8 }}>
              {info.map((row) => (
                <div key={row.label}>
                  <span className="muted">{row.label}</span> · <b>{row.value}</b>
                </div>
              ))}
            </div>
          )}
          <h3 className="row" style={{ margin: 0, alignItems: 'center' }}>
            <span className="grow">{t('Identificadores')}</span>
            <CopyButton text={p.ids.join('\n')} />
          </h3>
          <div className="mono selectable muted" style={{ lineHeight: 1.7, wordBreak: 'break-all' }}>
            {p.ids.map((id) => (
              <div key={id}>{id}</div>
            ))}
          </div>
          {signals.length > 0 && (
            <>
              <h3 style={{ margin: 0 }}>{t('Señales de cuenta')}</h3>
              <div className="chips">
                {signals.map((r) => (
                  <span key={r} className="tag c-warning">
                    {r}
                  </span>
                ))}
              </div>
            </>
          )}
          {p.exempt.length > 0 && (
            <div className="chips">
              {p.exempt.map((e) => (
                <span key={e.what} className="tag c-ok">
                  {groupName(e.what)} · {Math.ceil(e.seconds / 60)} min
                </span>
              ))}
            </div>
          )}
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
        </div>
        <div className="grow" style={{ display: 'flex', flexDirection: 'column', gap: 6 }}>
          <h3 style={{ margin: 0 }}>{t('Historial')}</h3>
          <div className="list" style={{ maxHeight: 260 }}>
            {p.history.length === 0 && <Empty>{t('Sin historial.')}</Empty>}
            {p.history.map((d) => (
              <button key={d.id} className="item" onClick={() => can('detections.view') && openDetection(d.id)}>
                <span className={`tag c-${d.severity}`}>{label('sev', d.severity)}</span>
                <span className="grow title ellipsis">{label('rule', d.rule)}</span>
                <span className="muted small">
                  <Ago t={d.t} />
                </span>
              </button>
            ))}
          </div>
        </div>
      </div>

      {form && (
        <ActionForm
          action={form}
          player={p}
          onClose={() => setForm(null)}
          onDone={(gone) => {
            setForm(null);
            if (gone) onClose();
            else reload();
          }}
        />
      )}
    </Modal>
  );
}
