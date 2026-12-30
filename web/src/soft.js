import { inGame, send } from './api.js';

// A rough picture of the machine that survives a hardware-id spoofer: graphics card, fonts, time zone.
// Only a short hash of it leaves the game, and the server uses it for one thing:
// noticing that a brand new account looks like the computer of a banned one.
const FONTS = [
  'Arial Black', 'Bahnschrift', 'Calibri', 'Cambria', 'Candara', 'Century Gothic', 'Comic Sans MS', 'Consolas',
  'Constantia', 'Corbel', 'Ebrima', 'Franklin Gothic Medium', 'Gabriola', 'Garamond', 'Gill Sans MT', 'Impact',
  'Ink Free', 'Lucida Console', 'Lucida Sans Unicode', 'Malgun Gothic', 'Montserrat', 'MS Gothic', 'Myriad Pro',
  'Open Sans', 'Palatino Linotype', 'Roboto', 'Rockwell', 'Segoe Print', 'Segoe Script', 'Source Sans Pro',
  'Sylfaen', 'Tahoma', 'Trebuchet MS', 'Ubuntu', 'Verdana', 'Yu Gothic',
];

function gpu() {
  const gl = document.createElement('canvas').getContext('webgl');
  const info = gl && gl.getExtension('WEBGL_debug_renderer_info');
  if (!gl) return '';
  return [info ? gl.getParameter(info.UNMASKED_RENDERER_WEBGL) : '', gl.getParameter(gl.MAX_TEXTURE_SIZE)].join('/');
}

function fonts(ctx) {
  const text = 'mmmmmmmmmmlli';
  ctx.font = '72px monospace';
  const base = ctx.measureText(text).width;
  return FONTS.map((name) => {
    ctx.font = `72px '${name}', monospace`;
    return ctx.measureText(text).width !== base ? 1 : 0;
  }).join('');
}

function drawing(canvas, ctx) {
  canvas.width = 220;
  canvas.height = 40;
  ctx.textBaseline = 'top';
  ctx.font = '15px Arial';
  ctx.fillStyle = '#f60';
  ctx.fillRect(100, 1, 62, 20);
  ctx.fillStyle = '#069';
  ctx.fillText('Vantix AC <1.0>', 2, 12);
  ctx.fillStyle = 'rgba(102, 204, 0, 0.7)';
  ctx.fillText('Vantix AC <1.0>', 4, 14);
  return canvas.toDataURL();
}

async function digest(text) {
  const hash = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text));
  return [...new Uint8Array(hash)].map((b) => b.toString(16).padStart(2, '0')).join('').slice(0, 32);
}

export async function soft() {
  if (!inGame) return;
  try {
    const canvas = document.createElement('canvas');
    const ctx = canvas.getContext('2d');
    const parts = [
      gpu(),
      navigator.hardwareConcurrency,
      navigator.deviceMemory,
      Intl.DateTimeFormat().resolvedOptions().timeZone,
      navigator.language,
      fonts(ctx),
      drawing(canvas, ctx),
    ];
    send('soft', { hash: await digest(parts.join('|')) });
  } catch {
    // No fingerprint is not a problem: it is only ever an extra hint.
  }
}
