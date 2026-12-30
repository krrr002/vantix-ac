const resource = typeof window.GetParentResourceName === 'function' ? window.GetParentResourceName() : null;

export const inGame = resource !== null;

async function post(endpoint, data) {
  const res = await fetch(`https://${resource}/${endpoint}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json; charset=UTF-8' },
    body: JSON.stringify(data ?? {}),
  });
  return res.json();
}

let mock;

export async function rpc(name, args) {
  if (inGame) {
    try {
      return await post('rpc', { name, args });
    } catch {
      return { error: 'timeout' };
    }
  }
  if (import.meta.env.DEV) {
    mock ??= await import('./mock.js');
    return mock.rpc(name, args);
  }
  return { error: 'unavailable' };
}

// The report menu of a player talks to the server through its own narrow door.
export async function ticket(action, data) {
  if (inGame) {
    try {
      return await post('ticket', { action, data });
    } catch {
      return { error: 'timeout' };
    }
  }
  if (import.meta.env.DEV) {
    mock ??= await import('./mock.js');
    return mock.ticket(action, data);
  }
  return { error: 'unavailable' };
}

export function send(endpoint, data) {
  if (inGame) post(endpoint, data).catch(() => {});
}

const listeners = new Set();

export function onMessage(fn) {
  listeners.add(fn);
  return () => listeners.delete(fn);
}

window.addEventListener('message', (event) => {
  const message = event.data;
  if (message && message.type) listeners.forEach((fn) => fn(message));
});

// Live frames change several times a second, so they stay out of React state.
const frames = new Map();
const frameListeners = new Set();

onMessage((m) => {
  if (m.type !== 'frame') return;
  frames.set(m.src, m.image);
  frameListeners.forEach((fn) => fn(m.src));
});

export function getFrame(src) {
  return frames.get(src);
}

export function onFrame(fn) {
  frameListeners.add(fn);
  return () => frameListeners.delete(fn);
}

export function dropFrames() {
  frames.clear();
}

const pushListeners = new Set();

export function onPush(fn) {
  pushListeners.add(fn);
  return () => pushListeners.delete(fn);
}

onMessage((m) => {
  if (m.type === 'push') pushListeners.forEach((fn) => fn(m.kind, m.payload));
});
