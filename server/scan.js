// Reads the scripts of every resource once to learn what this server does on purpose:
// admin tools that look like cheats, blacklisted models a job really uses, events that exist.
const fs = require('fs');
const path = require('path');

const SKIP_DIRS = new Set(['node_modules', '.git', 'dist', 'build', 'html', 'web', 'ui', 'nui', 'assets', 'stream', 'data']);
const MAX_FILE = 600 * 1024;
const MAX_FILES = 6000;

const FEATURES = {
  noclip: /no[_-]?clip/i,
  invisible: /SetEntityVisible\s*\(|SetEntityAlpha\s*\(|SetPlayerInvisibleLocally\s*\(/,
  godmode: /SetEntityInvincible\s*\(|SetPlayerInvincible\s*\(|SetEntityProofs\s*\(/,
  spectate: /NetworkSetInSpectatorMode\s*\(/,
  freecam: /free[_-]?cam/i,
  vision: /SetSeethrough\s*\(|SetNightvision\s*\(/,
  damage: /SetPlayerWeaponDamageModifier\s*\(|SetWeaponDamageModifier\s*\(|SetPlayerMeleeWeaponDamageModifier\s*\(/,
  bullets: /ShootSingleBulletBetweenCoords/,
  ammo: /SetPedInfiniteAmmo(Clip)?\s*\(/,
  jump: /SetSuperJumpThisFrame\s*\(/,
  focus: /SetFocusPosAndVel\s*\(|SetFocusEntity\s*\(|SetFocusArea\s*\(/,
  boost: /SetVehicleCheatPowerIncrease\s*\(|ModifyVehicleTopSpeed\s*\(|SetVehicleEnginePowerMultiplier\s*\(/,
  recoil: /SetWeaponRecoilShakeAmplitude\s*\(/,
  ragdoll: /SetPedCanRagdoll\s*\(/,
  stamina: /RestorePlayerStamina\s*\(|ResetPlayerStamina\s*\(|SetPlayerStamina\s*\(|MP\d_STAMINA/i,
  blips: /AddBlipForEntity\s*\(\s*(?:GetPlayerPed\s*\(|\w*[pP]ed\w*\s*\))/,
};

const EVENT = /Register(?:Net|Server)Event\s*\(\s*['"]([^'"]+)['"]|onNet\s*\(\s*['"]([^'"]+)['"]/g;

function walk(dir, out) {
  let entries;
  try {
    entries = fs.readdirSync(dir, { withFileTypes: true });
  } catch {
    return;
  }
  for (const entry of entries) {
    if (out.length >= MAX_FILES) return;
    const full = path.join(dir, entry.name);
    if (entry.isDirectory()) {
      if (!SKIP_DIRS.has(entry.name.toLowerCase()) && !entry.name.startsWith('.')) walk(full, out);
    } else if (/\.(lua|js)$/i.test(entry.name)) {
      out.push(full);
    }
  }
}

function add(map, key, resource) {
  const list = (map[key] = map[key] || []);
  if (!list.includes(resource)) list.push(resource);
}

function quoted(name) {
  return new RegExp('[\'"`]' + name.replace(/[.*+?^${}()|[\]\\]/g, '\\$&') + '[\'"`]', 'i');
}

function scanText(text, resource, lists, result) {
  for (const [feature, pattern] of Object.entries(FEATURES)) {
    if (pattern.test(text)) add(result.features, feature, resource);
  }
  for (const kind of ['vehicles', 'peds', 'objects', 'weapons']) {
    for (const item of lists[kind]) {
      if (item.pattern.test(text)) add(result.used[kind], item.name, resource);
    }
  }
  EVENT.lastIndex = 0;
  let match;
  while ((match = EVENT.exec(text))) {
    const name = match[1] || match[2];
    if (lists.traps.has(name)) add(result.traps, name, resource);
  }
}

// resources: [{ name, path }]
async function scan(resources, wanted, skip) {
  const started = Date.now();
  const lists = { traps: new Set(wanted.traps || []) };
  for (const kind of ['vehicles', 'peds', 'objects', 'weapons']) {
    lists[kind] = (wanted[kind] || []).map((name) => ({ name, pattern: quoted(String(name)) }));
  }
  const result = {
    at: Math.floor(started / 1000),
    resources: 0,
    files: 0,
    unreadable: [],
    features: {},
    used: { vehicles: {}, peds: {}, objects: {}, weapons: {} },
    traps: {},
  };

  for (const resource of resources) {
    if (resource.name === skip || !resource.path) continue;
    const files = [];
    walk(resource.path, files);
    if (!files.length) continue;
    result.resources += 1;
    let locked = false;

    for (const file of files) {
      let text;
      try {
        if (fs.statSync(file).size > MAX_FILE) continue;
        text = await fs.promises.readFile(file, 'utf8');
      } catch {
        continue;
      }
      // Escrowed files are encrypted: nothing to read in them.
      if (text.startsWith('FXAP')) {
        locked = true;
        continue;
      }
      result.files += 1;
      scanText(text, resource.name, lists, result);
    }
    if (locked) result.unreadable.push(resource.name);
  }
  result.ms = Date.now() - started;
  return result;
}

if (typeof GetNumResources === 'function') {
  let running = false;
  on('vantix:scan:run', async (wantedJson) => {
    if (running) return;
    running = true;
    try {
      const resources = [];
      for (let i = 0; i < GetNumResources(); i++) {
        const name = GetResourceByFindIndex(i);
        if (name && GetResourceState(name) !== 'stopped' && GetResourceState(name) !== 'missing') {
          resources.push({ name, path: GetResourcePath(name) });
        }
      }
      const result = await scan(resources, JSON.parse(wantedJson), GetCurrentResourceName());
      emit('vantix:scan:done', JSON.stringify(result));
    } catch (err) {
      emit('vantix:scan:done', JSON.stringify({ error: String(err && err.message) }));
    }
    running = false;
  });
}

if (typeof module !== 'undefined' && module.exports) {
  module.exports = { scan };
}
