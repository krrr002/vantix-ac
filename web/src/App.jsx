import { useCallback, useEffect, useMemo, useRef, useState } from 'react';
import { dropFrames, inGame, onMessage, rpc, send } from './api.js';
import { errorText, setLang, t } from './i18n.js';
import { AppContext, Icon } from './ui.jsx';
import Home from './sections/Home.jsx';
import Players from './sections/Players.jsx';
import PlayerModal from './sections/PlayerModal.jsx';
import Detections, { DetectionModal } from './sections/Detections.jsx';
import Screens from './sections/Screens.jsx';
import Visual from './sections/Visual.jsx';
import Bans from './sections/Bans.jsx';
import Logs from './sections/Logs.jsx';
import Rules from './sections/Rules.jsx';
import Discord from './sections/Discord.jsx';
import Search from './sections/Search.jsx';
import Settings from './sections/Settings.jsx';
import Reports from './sections/Reports.jsx';
import TeamSection from './sections/Team.jsx';
import ReportMenu from './ReportMenu.jsx';
import { useLoad } from './ui.jsx';

const BRAND = 'Vantix AC';
const RESOURCE = 'vantix-ac';

export const SECTIONS = [
  { id: 'home', label: 'Inicio', perm: 'panel.open', view: Home },
  { id: 'players', label: 'Jugadores', perm: 'players.view', view: Players },
  { id: 'search', label: 'Buscador', perm: 'players.view', view: Search },
  { id: 'detections', label: 'Detecciones', perm: 'detections.view', view: Detections },
  { id: 'reports', label: 'Reportes', perm: 'reports.view', view: Reports },
  { id: 'screens', label: 'Pantallas', perm: 'players.screenshot', view: Screens },
  { id: 'visual', label: 'Visual', perm: 'panel.open', view: Visual },
  { id: 'bans', label: 'Baneos', perm: 'bans.view', view: Bans },
  { id: 'logs', label: 'Registro', perm: 'logs.view', view: Logs },
  { id: 'team', label: 'Equipo', perm: 'roles.manage', view: TeamSection },
  { id: 'rules', label: 'Reglas', perm: 'rules.edit', view: Rules },
  { id: 'discord', label: 'Discord', perm: 'discord.edit', view: Discord },
  { id: 'settings', label: 'Ajustes', perm: 'system.manage', view: Settings },
];

function Pending() {
  const [data] = useLoad('reports.count', null, ['report']);
  if (!data || !data.open) return null;
  return <span className="count">{data.open}</span>;
}

function Panel({ boot }) {
  const [section, setSection] = useState('home');
  const [me, setMe] = useState(boot.me);
  const [toasts, setToasts] = useState([]);
  const [player, setPlayer] = useState(null);
  const [detection, setDetection] = useState(null);
  const [clipTarget, setClipTarget] = useState(null);
  const toastId = useRef(0);

  const toast = useCallback((text, kind = 'ok') => {
    const id = ++toastId.current;
    setToasts((list) => [...list.slice(-3), { id, text, kind }]);
    setTimeout(() => setToasts((list) => list.filter((x) => x.id !== id)), 3500);
  }, []);

  const call = useCallback(
    async (name, args, quiet) => {
      const res = await rpc(name, args);
      if (res && res.error) {
        if (!quiet) toast(errorText(res.error), 'danger');
        return null;
      }
      return res || {};
    },
    [toast],
  );

  const ctx = useMemo(
    () => ({
      boot,
      me,
      call,
      toast,
      can: (perm) => me.perms[perm] === true,
      label: (kind, id) => boot.labels[`${kind}.${id}`] || id,
      go: setSection,
      openPlayer: setPlayer,
      openDetection: setDetection,
      clipTarget,
      clearClip: () => setClipTarget(null),
      // A clip needs the live view, so it happens in the Screens section.
      clip: (src) => {
        setPlayer(null);
        setDetection(null);
        setClipTarget(src);
        setSection('screens');
      },
    }),
    [boot, me, call, toast, clipTarget],
  );

  const visible = SECTIONS.filter((s) => me.perms[s.perm]);
  const View = (visible.find((s) => s.id === section) || visible[0]).view;

  const toggleDuty = async () => {
    const res = await call('duty.toggle');
    if (!res) return;
    setMe({ ...me, duty: res.duty });
    if (!res.duty) {
      setPlayer(null);
      setDetection(null);
      setSection('home');
    }
  };

  if (!me.duty) {
    return (
      <div className="stage">
        <div className="gate">
          <div className="brand-mark" />
          <h1>{BRAND}</h1>
          <div className="muted">
            {me.name} · {me.roleName}
          </div>
          <button className="btn primary" autoFocus onClick={toggleDuty}>
            {t('Entrar de servicio')}
          </button>
          <div className="muted small">{t('El panel solo se puede usar estando de servicio.')}</div>
        </div>
        <div className="toasts">
          {toasts.map((x) => (
            <div key={x.id} className={`toast c-${x.kind}`}>
              {x.text}
            </div>
          ))}
        </div>
      </div>
    );
  }

  return (
    <AppContext.Provider value={ctx}>
      <div className="stage">
        <div className="shell">
          <aside className="side">
            <div className="brand">
              <div className="brand-mark" />
              <div className="brand-name">{BRAND}</div>
            </div>
            <nav className="nav">
              {visible.map((s) => (
                <button key={s.id} className={s.id === section ? 'on' : ''} onClick={() => setSection(s.id)}>
                  <Icon name={s.id} />
                  <span>{t(s.label)}</span>
                  {s.id === 'reports' && <Pending />}
                </button>
              ))}
            </nav>
            <div className="me">
              <div className="row" style={{ gap: 10 }}>
                <div className="avatar">{(me.name || '?').slice(0, 1).toUpperCase()}</div>
                <div style={{ minWidth: 0 }}>
                  <div className="me-name ellipsis">{me.name}</div>
                  <div className="me-role ellipsis">{me.roleName}</div>
                </div>
              </div>
              <button className="btn small off-duty" onClick={toggleDuty}>
                {t('Salir de servicio')}
              </button>
            </div>
          </aside>
          <main className="main">
            <View />
          </main>
          {player !== null && <PlayerModal src={player} onClose={() => setPlayer(null)} />}
          {detection !== null && <DetectionModal id={detection} onClose={() => setDetection(null)} />}
        </div>
        <div className="toasts">
          {toasts.map((x) => (
            <div key={x.id} className={`toast c-${x.kind}`}>
              {x.text}
            </div>
          ))}
        </div>
      </div>
    </AppContext.Provider>
  );
}

export default function App() {
  const [boot, setBoot] = useState(null);
  const [report, setReport] = useState(null);

  useEffect(() => {
    const off = onMessage((m) => {
      if (m.type === 'open') {
        setLang(m.boot.lang);
        setBoot(m.boot);
      } else if (m.type === 'close') {
        setBoot(null);
        dropFrames();
      } else if (m.type === 'ticket') {
        setLang(m.data.lang);
        setReport(m.data);
      }
    });
    if (!inGame && import.meta.env.DEV) {
      document.body.classList.add('preview');
      import('./mock.js').then((mock) => {
        setLang(mock.boot.lang);
        if (window.location.hash.startsWith('#report')) setReport(mock.ticketData);
        else setBoot(mock.boot);
      });
    }
    return off;
  }, []);

  useEffect(() => {
    if (!boot) return undefined;
    const onKey = (e) => {
      if (e.key === 'Escape') send('close');
    };
    window.addEventListener('keydown', onKey);
    return () => window.removeEventListener('keydown', onKey);
  }, [boot]);

  if (report) {
    const close = () => {
      setReport(null);
      send('ticketClose');
    };
    return <ReportMenu data={report} onClose={close} />;
  }
  if (!boot) return null;

  const genuine = boot.brand && boot.brand.name === BRAND && boot.brand.resource === RESOURCE;
  if (!genuine) {
    return (
      <div className="stage">
        <div className="modal">
          <h2>{BRAND}</h2>
          <div className="muted">This copy has been modified. The panel only runs as {BRAND}.</div>
        </div>
      </div>
    );
  }
  return <Panel boot={boot} />;
}
