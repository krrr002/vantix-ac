import { useState } from 'react';
import { send } from '../api.js';
import { t } from '../i18n.js';
import { CATEGORIES } from '../ReportMenu.jsx';
import { Ago, Empty, Icon, Tabs, useApp, useLoad } from '../ui.jsx';

function Row({ report, children }) {
  const cat = CATEGORIES[report.category] || CATEGORIES.other;
  return (
    <div className="report">
      <div className={`ticket-icon tone-${cat.tone}`} title={t(cat.name)}>
        <Icon name={cat.icon} size={18} />
      </div>
      <div className="grow" style={{ minWidth: 0 }}>
        <div className="report-top">
          <b className="ellipsis">{report.name}</b>
          {report.src ? <span className="muted">#{report.src}</span> : <span className="tag">{t('Desconectado')}</span>}
          {report.help && (
            <span className="tag c-danger">
              {t('Ayuda pedida por')} {report.help}
            </span>
          )}
          {report.attended && report.by && (
            <span className="tag c-ok">
              {t('Atendido por')} {report.by}
            </span>
          )}
          <span className="muted small">
            <Ago t={report.t} />
          </span>
        </div>
        <div className="report-text selectable">
          {report.target && (
            <span className="muted">
              {t('Sobre')} {report.target}:{' '}
            </span>
          )}
          {report.text}
        </div>
      </div>
      <div className="report-actions">{children}</div>
    </div>
  );
}

export default function Reports() {
  const { call, can, toast } = useApp();
  const [data] = useLoad('reports.list', null, ['report']);
  const [view, setView] = useState('pending');

  const all = data ? data.reports : [];
  const list = all.filter((r) => (view === 'attended') === r.attended);
  const handle = can('reports.handle');

  const attend = async (r) => {
    const res = await call('reports.attend', { id: r.id });
    if (!res) return;
    if (res.went) send('close');
    else toast(t('Ya no está conectado. El reporte queda como atendido.'), 'warning');
  };

  const reopen = async (r, help) => {
    const res = await call('reports.reopen', { id: r.id, help });
    if (res) toast(t(help ? 'Ayuda pedida al resto del equipo' : 'Reporte abierto de nuevo'));
  };

  return (
    <>
      <div className="head">
        <h1>{t('Reportes')}</h1>
        <Tabs
          tabs={[
            ['pending', data && data.open ? `${t('Pendientes')} · ${data.open}` : 'Pendientes'],
            ['attended', 'Atendidos'],
          ]}
          value={view}
          onChange={setView}
        />
      </div>
      <div className="scroll">
        {data && list.length === 0 && (
          <section className="card grow">
            <Empty>{t(view === 'attended' ? 'Todavía no se ha atendido ningún reporte.' : 'No hay reportes pendientes.')}</Empty>
          </section>
        )}
        {list.map((r) => (
          <Row key={r.id} report={r}>
            {handle && !r.attended && (
              <button className="btn primary" onClick={() => attend(r)}>
                {t('Atender')}
              </button>
            )}
            {handle && r.attended && (
              <>
                <button className="btn small" onClick={() => reopen(r, false)}>
                  {t('Reabrir')}
                </button>
                <button className="btn small danger" onClick={() => reopen(r, true)}>
                  {t('Pedir ayuda')}
                </button>
              </>
            )}
          </Row>
        ))}
        {view === 'pending' && handle && list.length > 0 && (
          <div className="muted small">{t('Al atender vas directo al jugador en noclip, sin que te vea llegar. Sal del noclip cuando quieras.')}</div>
        )}
      </div>
    </>
  );
}
