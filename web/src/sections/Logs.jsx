import { useState } from 'react';
import { date, t } from '../i18n.js';
import { Empty, Tabs, useApp, useLoad } from '../ui.jsx';

export default function Logs() {
  const { boot } = useApp();
  const [data] = useLoad('audit.list');
  const [tab, setTab] = useState('audit');
  const [query, setQuery] = useState('');

  const q = query.trim().toLowerCase();
  const match = (row) => !q || JSON.stringify(row).toLowerCase().includes(q);
  const entries = (data ? data.entries : []).filter(match);
  const kills = (data ? data.kills : []).filter(match);

  return (
    <>
      <div className="head">
        <h1>{t('Registro')}</h1>
        <Tabs
          tabs={[
            ['audit', 'Administración'],
            ['kills', 'Muertes'],
          ]}
          value={tab}
          onChange={setTab}
        />
        <input className="input" style={{ width: 220 }} placeholder={t('Buscar')} value={query} onChange={(e) => setQuery(e.target.value)} />
      </div>
      <section className="card grow">
        {tab === 'audit' ? (
          <>
            <div className="cols">
              <span className="w-md">{t('Fecha')}</span>
              <span className="w-md">{t('Por')}</span>
              <span className="w-lg">{t('Acción')}</span>
              <span className="w-lg">{t('Objetivo')}</span>
              <span className="grow">{t('Detalles')}</span>
            </div>
            <div className="list grow">
              {entries.length === 0 && <Empty>{t('Sin registros.')}</Empty>}
              {entries.map((e) => (
                <div key={e.id} className="item">
                  <span className="w-md muted small">{date(e.t)}</span>
                  <span className="w-md title ellipsis">{e.actor}</span>
                  <span className="w-lg mono c-accent ellipsis">{e.action}</span>
                  <span className="w-lg ellipsis">{e.target || '-'}</span>
                  <span className="grow mono muted ellipsis selectable">{e.data ? JSON.stringify(e.data) : ''}</span>
                </div>
              ))}
            </div>
          </>
        ) : (
          <>
            <div className="cols">
              <span className="w-md">{t('Fecha')}</span>
              <span className="grow">{t('Muertes')}</span>
              <span className="w-lg">{t('Arma')}</span>
              <span className="w-sm">{t('Distancia')}</span>
            </div>
            <div className="list grow">
              {kills.length === 0 && <Empty>{t('Sin registros.')}</Empty>}
              {kills.map((k) => (
                <div key={k.id} className="item">
                  <span className="w-md muted small">{date(k.t)}</span>
                  <span className="grow ellipsis">
                    <b>{k.killer}</b> <span className="muted">→</span> {k.victim}
                    {k.head && <span className="tag c-warning" style={{ marginLeft: 8 }}>{boot.lang === 'es' ? 'cabeza' : 'headshot'}</span>}
                  </span>
                  <span className="w-lg mono muted ellipsis">{String(k.weapon)}</span>
                  <span className="w-sm muted">{k.dist} m</span>
                </div>
              ))}
            </div>
          </>
        )}
      </section>
    </>
  );
}
