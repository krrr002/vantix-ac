import { t } from './i18n.js';

const perms = {
  'panel.open': ['Abrir el panel', 'Open the panel'],
  'players.view': ['Ver jugadores', 'View players'],
  'players.spectate': ['Espectar', 'Spectate'],
  'players.screenshot': ['Pedir capturas', 'Request screenshots'],
  'players.live': ['Ver pantallas en vivo', 'Watch live screens'],
  'players.record': ['Grabar pantallas', 'Record screens'],
  'players.freeze': ['Congelar', 'Freeze'],
  'players.teleport': ['Teletransportar', 'Teleport'],
  'players.notes': ['Escribir notas', 'Write notes'],
  'players.watch': ['Lista de vigilancia', 'Watchlist'],
  'players.exempt': ['Eximir de detecciones', 'Exempt from detections'],
  'sanction.warn': ['Advertir', 'Warn'],
  'sanction.kick': ['Expulsar', 'Kick'],
  'sanction.tempban': ['Baneo temporal', 'Temporary ban'],
  'sanction.permban': ['Baneo permanente', 'Permanent ban'],
  'sanction.unban': ['Desbanear', 'Unban'],
  'detections.view': ['Ver detecciones', 'View detections'],
  'detections.falsepositive': ['Marcar falsos positivos', 'Mark false positives'],
  'bans.view': ['Ver baneos', 'View bans'],
  'bans.edit': ['Editar baneos', 'Edit bans'],
  'logs.view': ['Ver el registro', 'View logs'],
  'reports.view': ['Ver reportes', 'View reports'],
  'reports.handle': ['Atender reportes', 'Handle reports'],
  'visual.esp': ['ESP', 'ESP'],
  'visual.blips': ['Jugadores en el mapa', 'Players on the map'],
  'visual.inspector': ['Inspector de entidades', 'Entity inspector'],
  'visual.freecam': ['Cámara libre', 'Free camera'],
  'rules.edit': ['Editar reglas y listas', 'Edit rules and lists'],
  'discord.edit': ['Configurar Discord', 'Configure Discord'],
  'roles.manage': ['Gestionar el equipo', 'Manage the team'],
  'panic.use': ['Modo pánico', 'Panic mode'],
  'system.manage': ['Ajustes del sistema', 'System settings'],
  'bypass.detections': ['Sin detecciones en servicio', 'No detections while on duty'],
};

export function permName(id) {
  const names = perms[id];
  if (!names) return id;
  return t('Inicio') === 'Inicio' ? names[0] : names[1];
}

export const GROUPS = ['*', 'movement', 'weapons', 'entities', 'explosions', 'health', 'camera', 'visibility', 'griefing', 'events', 'integrity'];

const groups = {
  '*': ['Todo', 'Everything'],
  movement: ['Movimiento', 'Movement'],
  weapons: ['Armas y daño', 'Weapons and damage'],
  entities: ['Entidades', 'Entities'],
  explosions: ['Explosiones', 'Explosions'],
  health: ['Vida', 'Health'],
  camera: ['Cámara', 'Camera'],
  visibility: ['Visibilidad', 'Visibility'],
  griefing: ['Molestias', 'Griefing'],
  events: ['Eventos', 'Events'],
  integrity: ['Integridad', 'Integrity'],
  identity: ['Identidad', 'Identity'],
};

export function groupName(id) {
  const names = groups[id];
  if (!names) return id;
  return t('Inicio') === 'Inicio' ? names[0] : names[1];
}
