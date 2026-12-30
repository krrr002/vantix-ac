const now = () => Math.floor(Date.now() / 1000);

const perms = {};
[
  'panel.open', 'players.view', 'players.spectate', 'players.screenshot', 'players.live', 'players.record', 'players.freeze',
  'players.teleport', 'players.notes', 'players.watch', 'players.exempt', 'sanction.warn', 'sanction.kick',
  'sanction.tempban', 'sanction.permban', 'sanction.unban', 'detections.view', 'detections.falsepositive',
  'bans.view', 'bans.edit', 'logs.view', 'visual.esp', 'visual.blips', 'visual.inspector', 'visual.freecam', 'rules.edit',
  'discord.edit', 'roles.manage', 'panic.use', 'system.manage', 'bypass.detections', 'reports.view', 'reports.handle',
].forEach((p) => {
  perms[p] = true;
});

const labels = {
  'sev.low': 'Baja', 'sev.medium': 'Media', 'sev.high': 'Alta', 'sev.critical': 'Crítica',
  'act.log': 'Registrado', 'act.notify': 'Avisado sin sanción (staff)', 'act.warn': 'Advertencia',
  'act.kick': 'Expulsión', 'act.ban': 'Baneo',
  'rule.explosion_blacklist': 'Explosión no permitida', 'rule.teleport': 'Teletransporte imposible',
  'rule.weapon_blacklist': 'Arma en lista negra', 'rule.alt_account': 'Posible cuenta alternativa',
  'rule.entity_spam': 'Spam de entidades', 'rule.godmode': 'Invencibilidad', 'rule.c_noclip': 'Noclip o vuelo',
  'rule.weapon_mismatch': 'Disparos con un arma que no lleva', 'rule.c_silent_aim': 'Impactos sin apuntar (silent aim)',
  'rule.multi_signal': 'Varias detecciones distintas seguidas', 'rule.fly': 'Subida imposible a pie',
  'rule.entity_blacklist': 'Entidad en lista negra', 'rule.explosion_spam': 'Spam de explosiones', 'rule.speed_foot': 'Velocidad a pie imposible',
};

export const boot = {
  brand: { name: 'Vantix AC', resource: 'vantix-ac', version: '0.1.1' },
  lang: 'es',
  me: { src: 1, name: 'Alex', role: 'owner', roleName: 'Dev', rank: 1000, perms, duty: true },
  labels,
  maxPlayers: 64,
};

const names = ['Dario_77', 'nuevo_user', 'Sergio_M', 'Ainhoa', 'Nerea_G', 'Pablo_RS', 'LunaVK', 'Marcos_R', 'K1ller', 'Irene_P', 'Adri', 'Zuri'];
const risks = [72, 55, 40, 18, 12, 9, 6, 4, 0, 0, 0, 0];
const players = names.map((name, i) => ({
  src: [8, 52, 31, 12, 5, 19, 41, 23, 17, 3, 27, 44][i],
  name,
  key: `license:${(i + 10).toString(16).repeat(20)}`,
  risk: risks[i],
  observed: risks[i] >= 40,
  duty: false,
  role: i === 9 ? 'mod' : null,
  joined: now() - 600 * (i + 1),
  ping: 28 + i * 7,
}));

const det = (id, ago, rule, severity, p, action, fp) => ({
  id, t: now() - ago, rule, severity, src: p.src, name: p.name, license: p.key, action, risk: p.risk, fp: !!fp,
});
const detections = [
  det(11, 5, 'multi_signal', 'high', players[0], 'log'),
  det(10, 8, 'c_silent_aim', 'high', players[0], 'log'),
  det(9, 12, 'explosion_blacklist', 'critical', players[7], 'ban'),
  det(8, 60, 'teleport', 'high', players[0], 'log'),
  det(7, 240, 'weapon_blacklist', 'high', players[6], 'kick'),
  det(6, 540, 'alt_account', 'medium', players[1], 'log'),
  det(5, 900, 'entity_spam', 'critical', players[8], 'ban'),
  det(4, 1800, 'godmode', 'medium', players[2], 'notify', true),
  det(3, 4000, 'c_noclip', 'low', players[0], 'log'),
];

const bans = [
  { id: 'VX-7KQ2MA', name: 'Marcos_R', reason: 'Detección automática del anticheat', by: 'Vantix AC', at: now() - 12, expires: null, active: true, evasions: 0, rule: 'explosion_blacklist', ids: ['license:4f1c9a7be2d05c318a6f4b9d2e7c1a05f3b8d6e2', 'discord:312345678901234567', 'fivem:1234567', 'steam:11000010a2b3c4d'].slice(0, 4), tokens: 6 },
  { id: 'VX-PL93XD', name: 'K1ller', reason: 'Spam de vehículos', by: 'Vantix AC', at: now() - 900, expires: null, active: true, evasions: 2, rule: 'entity_spam', ids: ['license:4f1c9a7be2d05c318a6f4b9d2e7c1a05f3b8d6e2', 'discord:312345678901234567', 'fivem:1234567', 'steam:11000010a2b3c4d'].slice(0, 5), tokens: 9 },
  { id: 'VX-2HT8RW', name: 'Tomas_L', reason: 'Insultos reiterados', by: 'Alex', at: now() - 86400 * 2, expires: now() + 86400 * 5, active: true, evasions: 0, ids: ['license:4f1c9a7be2d05c318a6f4b9d2e7c1a05f3b8d6e2', 'discord:312345678901234567', 'fivem:1234567', 'steam:11000010a2b3c4d'].slice(0, 3), tokens: 5 },
  { id: 'VX-9ZB4NC', name: 'Rober', reason: 'Prueba', by: 'Alex', at: now() - 86400 * 9, expires: null, active: false, revokedBy: 'Alex', evasions: 0, ids: ['license:4f1c9a7be2d05c318a6f4b9d2e7c1a05f3b8d6e2', 'discord:312345678901234567', 'fivem:1234567', 'steam:11000010a2b3c4d'].slice(0, 3), tokens: 4 },
];

const rules = {
  entity_blacklist: { on: true, severity: 'critical', action: 'ban', score: 80, group: 'entities' },
  entity_spam: { on: true, severity: 'high', action: 'kick', score: 50, group: 'entities' },
  explosion_spam: { on: true, severity: 'high', action: 'kick', score: 60, group: 'explosions', limit: 6, seconds: 10 },
  teleport: { on: true, severity: 'medium', action: 'log', score: 25, group: 'movement', speed: 200 },
  speed_foot: { on: true, severity: 'medium', action: 'log', score: 25, group: 'movement', max: 14, samples: 4 },
  godmode: { on: false, severity: 'medium', action: 'log', score: 30, group: 'health', samples: 15 },
  weapon_mismatch: { on: true, severity: 'high', action: 'log', score: 35, group: 'weapons' },
  multi_signal: { on: true, severity: 'high', action: 'log', score: 40, group: 'integrity' },
  c_silent_aim: { on: true, severity: 'high', action: 'log', score: 45, group: 'weapons' },
  weapon_blacklist: { on: true, severity: 'high', action: 'kick', score: 60, group: 'weapons' },
};

const lists = {
  vehicles: ['rhino', 'khanjali', 'hydra', 'lazer', 'oppressor2'],
  peds: ['a_c_humpback'],
  objects: ['prop_windmill_01'],
  weapons: ['weapon_rpg', 'weapon_minigun'],
  explosions: [4, 5, 25],
  traps: ['antilynx8:anticheat'],
  watched: { 'rp_bank:deposit': [10, 10] },
  protectedBags: [],
};

const roles = [
  { id: 'dev', name: 'Dev', rank: 100 },
  { id: 'headadmin', name: 'Head Admin', rank: 80 },
  { id: 'admin', name: 'Admin', rank: 60 },
  { id: 'mod', name: 'Moderador', rank: 40 },
  { id: 'helper', name: 'Ayudante', rank: 20 },
];

let visual = { on: false, boxes: true, lines: false, names: true, distance: true, health: true, invisible: true, blips: false, inspector: false, freecam: false, maxDistance: 300 };
let connect = { discord: false, steam: false, blockAlts: false, hardware: true, newDiscord: false, vpn: false, lock: false };

const reports = [
  { id: 14, t: now() - 40, category: 'player', attended: false, text: 'Va volando por encima del banco central y mata a la gente sin apuntar. Lleva así diez minutos.', name: 'Ainhoa', src: 12, target: 'Dario_77' },
  { id: 13, t: now() - 420, category: 'bug', attended: false, help: 'Irene_P', text: 'La puerta del taller de Sandy no se abre aunque tengo el trabajo de mecánico.', name: 'Pablo_RS', src: 19 },
  { id: 12, t: now() - 1500, category: 'help', attended: false, text: 'Me he quedado atascado debajo del mapa en el puerto, ¿alguien me puede sacar?', name: 'LunaVK', src: 41 },
  { id: 11, t: now() - 5200, category: 'other', attended: true, by: 'Alex', text: 'Sugerencia: estaría bien un mercado de segunda mano para los coches.', name: 'Zuri' },
  { id: 10, t: now() - 9000, category: 'player', attended: true, by: 'Irene_P', text: 'Me ha atropellado sin motivo en la plaza y se ha ido.', name: 'Nerea_G', src: 5, target: 'K1ller' },
];
let tagOn = false;
let vpn = {
  rejected: [
    { key: 'license:aa11', name: 'Marta_L', ip: '83.45.x.x', kind: 'VPN', t: now() - 600 },
    { key: 'license:bb22', name: 'xX_Ghost_Xx', ip: '185.220.x.x', kind: 'TOR', t: now() - 4000 },
  ],
  allowed: [{ key: 'license:cc33', name: 'Sergio_M', by: 'Alex', t: now() - 90000 }],
  ready: !location.hash.includes('novpn'),
  left: 4812,
};
const myTickets = [
  { id: 13, t: now() - 420, category: 'bug', text: 'La puerta del taller de Sandy no se abre aunque tengo el trabajo de mecánico.', state: 'open' },
  { id: 7, t: now() - 86400, category: 'player', text: 'Un jugador con moto me ha robado dentro de zona segura.', state: 'attended', by: 'Irene_P' },
];

export const ticketData = {
  lang: 'es',
  brand: { name: 'Vantix AC', resource: 'vantix-ac', version: '0.1.1' },
  categories: ['player', 'bug', 'help', 'other'],
  players: players.map((p, i) => ({ src: p.src, name: p.name, near: i < 3 })),
  mine: myTickets,
  max: 600,
};

export async function ticket(action, data) {
  if (action === 'mine') return { mine: myTickets };
  if ((data.text || '').length < 10) return { error: 'short' };
  myTickets.unshift({ id: 15, t: now(), category: data.category, text: data.text, state: 'open' });
  return { ok: true, id: 15, mine: myTickets };
}
let staff = { guild: '', role: '', roleName: '', panelRole: '', token: true, ready: false, online: 0, roles };
const recordings = [];

const offline = [
  { name: 'Tomas_L', last: 86400 * 2, playtime: 86400 * 3 + 7200, detections: 0, job: 'Mecánico · Aprendiz' },
  { name: 'Rober', last: 86400 * 9, playtime: 5400, detections: 1, job: 'Desempleado · Sin empleo' },
  { name: 'xX_Ghost_Xx', last: 3600 * 5, playtime: 1500, detections: 6, job: 'Desempleado · Sin empleo' },
];
const profiles = [
  ...players.map((p, n) => ({ key: p.key, name: p.name, last: now(), src: p.src, detections: n < 3 ? 4 - n : 0, playtime: 3600 * (40 - n * 3), watch: false, job: n === 0 ? 'Policía · Oficial' : 'Taxista · Conductor' })),
  ...offline.map((o, n) => ({ key: `license:${(n + 40).toString(16).repeat(20)}`, name: o.name, last: now() - o.last, detections: o.detections, playtime: o.playtime, watch: n === 2, job: o.job })),
];
let frameTimer;
const bansLinked = true;

window.addEventListener('message', (event) => {
  const message = event.data;
  if (message && message.type === 'push' && message.kind === 'recording' && message.payload.item) {
    recordings.unshift(message.payload.item);
  }
});

function fakeFrames(srcs) {
  clearInterval(frameTimer);
  if (!srcs.length) return;
  const canvas = document.createElement('canvas');
  canvas.width = 320;
  canvas.height = 180;
  const g = canvas.getContext('2d');
  let n = 0;
  frameTimer = setInterval(() => {
    n += 1;
    srcs.forEach((src) => {
      const hue = (src * 47) % 360;
      const grad = g.createLinearGradient(0, 0, 320, 180);
      grad.addColorStop(0, `hsl(${hue} 35% 22%)`);
      grad.addColorStop(1, `hsl(${(hue + 60) % 360} 30% 12%)`);
      g.fillStyle = grad;
      g.fillRect(0, 0, 320, 180);
      g.fillStyle = 'rgba(255,255,255,.25)';
      g.fillRect(((n * 9 + src * 13) % 360) - 40, 120, 40, 22);
      window.postMessage({ type: 'frame', src, image: canvas.toDataURL('image/jpeg', 0.5) }, '*');
    });
  }, 1000);
}

const handlers = {
  dashboard: () => ({
    stats: { players: players.length, detections: 12, critical: 3, bans: 3, evasions: 1, observed: 3 },
    feed: detections,
    players: [...players].sort((a, b) => b.risk - a.risk),
    status: { lock: false, discord: true, heartbeat: players.length, staff: staff.ready },
  }),
  'players.list': () => ({ players: [...players].sort((a, b) => a.src - b.src) }),
  'players.get': ({ src }) => {
    const p = players.find((x) => x.src === src);
    if (!p) return { error: 'gone' };
    return {
      ...p,
      ids: [p.key, 'discord:312345678901234567', 'fivem:1234567'],
      tokens: 7, first: now() - 86400 * 40, joins: 23, totalDetections: 4, playtime: 3600 * 31 + 900, staff: src === 3,
      info: [{ label: 'Personaje', value: 'Darío Montes' }, { label: 'Trabajo', value: 'Policía · Oficial' }, { label: 'Dinero', value: '1250 / 48200' }],
      notes: [{ t: now() - 86400, by: 'Alex', text: 'Avisado por conducción temeraria.' }],
      watch: null,
      fp: p.risk >= 50 ? { score: 55, reasons: ['shared_hardware', 'discord_new'] } : null,
      history: detections.filter((d) => d.src === src),
      exempt: [], trail: [], frozen: false, back: src === 8,
    };
  },
  'players.action': () => ({ ok: true, data: {} }),
  'detections.list': () => ({ detections }),
  'detections.get': ({ id }) => ({
    ...detections.find((d) => d.id === id),
    details: { model: 'rhino', count: 9 },
    shot: id === 9 ? 1 : undefined,
    snapshot: { events: [{ t: now() - 20, kind: 'vehicle', data: 'rhino' }], trail: [] },
  }),
  'detections.fp': () => ({ ok: true }),
  'bans.list': () => ({ bans }),
  'bans.revoke': () => ({ ok: true }),
  'bans.edit': () => ({ ok: true }),
  'audit.list': () => ({
    entries: [
      { id: 3, t: now() - 30, actor: 'Alex', action: 'player.kick', target: 'LunaVK [41]', data: { reason: 'Arma prohibida' } },
      { id: 2, t: now() - 400, actor: 'Alex', action: 'rule.edit', target: 'teleport', data: { score: 25 } },
      { id: 1, t: now() - 900, actor: 'console', action: 'scan.run' },
    ],
    kills: [{ id: 1, t: now() - 50, killer: 'Dario_77', victim: 'Ainhoa', weapon: 'weapon_pistol', dist: 34, head: true }],
  }),
  'rules.get': () => ({ rules, lists, learned: { teleport: { total: 14, fp: 3 }, entity_spam: { total: 2, fp: 0 } } }),
  'rules.set': () => ({ ok: true }),
  'lists.set': () => ({ ok: true }),
  'lists.watch': () => ({ ok: true }),
  'discord.get': () => ({
    username: 'Vantix AC', mention: '',
    webhooks: { detections: 'https://discord.com/api/webhooks/1234567890/••••••••', bans: '', sanctions: '', admin: '', connections: '', config: '', system: '', media: '' },
  }),
  'discord.set': () => ({ ok: true }),
  'team.get': () => ({
    roles,
    admins: [{ identifier: players[9].key, role: 'mod', by: 'Alex', at: now() - 9000, name: 'Irene_P' }],
    rank: 1000,
  }),
  'admins.set': () => ({ ok: true }),
  'settings.get': () => ({ locale: 'es', cooldown: 8, appealUrl: 'https://discord.gg/ejemplo', risk: { observe: 40, kick: 90, ban: 140 }, connect }),
  'settings.set': ({ patch }) => {
    if (patch.connect) connect = { ...connect, ...patch.connect };
    return { ok: true };
  },
  'staff.get': () => staff,
  'staff.roles': () => ({ roles: [{ id: '900', name: 'Equipo Staff' }, { id: '901', name: 'Moderación' }, { id: '902', name: 'Soporte' }] }),
  'staff.set': (args) => {
    staff = { ...staff, ...args, ready: Boolean(args.guild && args.role), online: args.role ? 2 : 0 };
    return { ok: true, staff };
  },
  'scan.get': () => ({
    busy: false,
    scan: {
      at: now() - 1800, resources: 29, files: 113, ms: 45, unreadable: [],
      features: { noclip: ['rp_admin'], spectate: ['rp_admin'], invisible: ['spawnmanager', 'rp_admin', 'rp_core'], godmode: ['spawnmanager', 'rp_admin', 'rp_core'] },
      used: { vehicles: {}, peds: {}, objects: {}, weapons: { weapon_stungun: ['rp_jobs'] } },
      traps: {},
    },
  }),
  'scan.run': () => ({ ok: true }),
  'harden.get': () => ({
    checks: [
      { id: 'onesync', level: 'must', value: 'on', ok: true, fix: 'set onesync on' },
      { id: 'sv_scriptHookAllowed', level: 'must', value: 'false', ok: true, fix: 'sv_scriptHookAllowed 0' },
      { id: 'sv_filterRequestControl', level: 'good', value: '0', ok: false, fix: 'set sv_filterRequestControl 2' },
      { id: 'sv_enableNetworkedSounds', level: 'good', value: 'true', ok: false, fix: 'set sv_enableNetworkedSounds false' },
      { id: 'sv_enableNetworkedScriptEntityStates', level: 'good', value: 'true', ok: false, fix: 'set sv_enableNetworkedScriptEntityStates false' },
      { id: 'sv_enableNetworkedPhoneExplosions', level: 'good', value: 'false', ok: true, fix: 'set sv_enableNetworkedPhoneExplosions false' },
      { id: 'sv_endpointPrivacy', level: 'good', value: 'true', ok: true, fix: 'set sv_endpointPrivacy true' },
      { id: 'sv_enforceGameBuild', level: 'careful', value: '', ok: false, fix: 'sv_enforceGameBuild <build>' },
      { id: 'sv_entityLockdown', level: 'careful', value: 'inactive', ok: false, fix: 'set sv_entityLockdown relaxed' },
      { id: 'sv_pureLevel', level: 'careful', value: '0', ok: false, fix: 'set sv_pureLevel 1' },
    ],
  }),
  'search.players': ({ query }) => {
    const q = (query || '').toLowerCase();
    const list = profiles.filter((x) => !q || x.name.toLowerCase().includes(q) || x.key.includes(q) || x.job.toLowerCase().includes(q));
    return { players: list, total: profiles.length };
  },
  'search.get': ({ key }) => {
    const x = profiles.find((item) => item.key === key);
    if (!x) return { error: 'gone' };
    return {
      ...x, names: x.src ? [] : ['Ghost', 'gh0st_01'],
      ids: [x.key, 'discord:312345678901234567', 'fivem:1234567', 'steam:11000010a2b3c4d'],
      tokens: 7, first: now() - 86400 * 40, joins: 23,
      info: [{ label: 'Personaje', value: 'Darío Montes' }, { label: 'Trabajo', value: x.job }, { label: 'Dinero', value: '1250 / 48200' }],
      notes: x.watch ? [{ t: now() - 86400, by: 'Alex', text: 'Sospecha de aimbot, revisar si vuelve.' }] : [],
      bans: x.detections > 4 ? [{ id: 'VX-2HT8RW', reason: 'Detección automática del anticheat', by: 'Vantix AC', at: now() - 86400 * 2, expires: null, active: true }] : [],
      history: x.detections ? detections.slice(0, 3) : [],
    };
  },
  'screens.record': ({ seconds }) => (bansLinked ? { ok: true, token: String(Date.now()), maxSeconds: seconds || 60, maxBytes: 9000000 } : { error: 'discord' }),
  'search.ban': () => ({ ok: true, ban: 'VX-4MD8QK' }),
  'reports.count': () => ({ open: reports.filter((r) => !r.attended).length }),
  'reports.list': () => ({ reports, open: reports.filter((r) => !r.attended).length }),
  'reports.attend': ({ id }) => {
    const r = reports.find((x) => x.id === id);
    Object.assign(r, { attended: true, by: 'Alex', help: undefined });
    window.postMessage({ type: 'push', kind: 'report' }, '*');
    return { ok: true, went: false };
  },
  'reports.reopen': ({ id, help }) => {
    const r = reports.find((x) => x.id === id);
    Object.assign(r, { attended: false, by: undefined, help: help ? 'Alex' : undefined });
    window.postMessage({ type: 'push', kind: 'report' }, '*');
    return { ok: true };
  },
  'tag.get': () => ({ on: tagOn, command: 'tag' }),
  'tag.toggle': () => {
    tagOn = !tagOn;
    return { ok: true, on: tagOn };
  },
  'vpn.list': () => vpn,
  'vpn.allow': ({ key }) => {
    const row = vpn.rejected.find((r) => r.key === key);
    vpn.rejected = vpn.rejected.filter((r) => r !== row);
    vpn.allowed.unshift({ key, name: row.name, by: 'Alex', t: now() });
    return { ok: true };
  },
  'vpn.remove': ({ key }) => {
    vpn.allowed = vpn.allowed.filter((r) => r.key !== key);
    return { ok: true };
  },
  'screens.recordings': () => ({ recordings, linked: bansLinked }),
  'panic.lock': () => ({ ok: true }),
  'duty.toggle': () => {
    boot.me.duty = !boot.me.duty;
    return { ok: true, duty: boot.me.duty };
  },
  'screens.watch': ({ srcs }) => {
    fakeFrames(srcs);
    return { ok: true };
  },
  'screens.shot': () => ({ ok: true }),
  'spectate.start': () => ({ ok: true }),
  'screens.shots': () => ({ shots: [{ id: 1, t: now() - 200, src: 8, name: 'Dario_77', by: 'Alex' }] }),
  'visual.get': () => ({ config: visual }),
  'visual.set': ({ config }) => {
    visual = config;
    return { ok: true, config };
  },
};

export async function rpc(name, args) {
  const handler = handlers[name];
  return handler ? handler(args || {}) : { error: 'unavailable' };
}

// Preview only: #report=player opens the report menu with that category already filled in.
const demo = window.location.hash.match(/^#report=(\w+)$/);
if (demo) {
  setTimeout(() => {
    const index = ticketData.categories.indexOf(demo[1]);
    if (demo[1] === 'mine') document.querySelectorAll('.seg button')[1]?.click();
    document.querySelectorAll('.cat')[index]?.click();
    setTimeout(() => {
      const area = document.querySelector('.ticket textarea');
      if (!area) return;
      Object.getOwnPropertyDescriptor(HTMLTextAreaElement.prototype, 'value').set.call(area, 'Va volando por encima del banco central y dispara sin apuntar.');
      area.dispatchEvent(new Event('input', { bubbles: true }));
      document.querySelector('.ticket-players .btn')?.click();
    }, 200);
  }, 400);
}

if (window.location.hash === '#gate') boot.me.duty = false;
const jump = window.location.hash.match(/^#go=(.+)$/);
if (jump) {
  const [name, tab] = decodeURIComponent(jump[1]).split('/');
  const press = (selector, text) => [...document.querySelectorAll(selector)].find((b) => b.innerText.trim().startsWith(text))?.click();
  setTimeout(() => press('.nav button', name), 500);
  if (tab) setTimeout(() => press('.head .btn', tab), 900);
}
