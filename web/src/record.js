import { getFrame, inGame, onFrame, send } from './api.js';

const WIDTH = 854;
const HEIGHT = 480;
const PART = 240000;

export const canRecord = typeof MediaRecorder !== 'undefined' && typeof HTMLCanvasElement.prototype.captureStream === 'function';

// Draws the live frames of one player on a canvas and records that canvas.
export function startRecording(src, { maxSeconds, maxBytes, onTick, onDone }) {
  const canvas = document.createElement('canvas');
  canvas.width = WIDTH;
  canvas.height = HEIGHT;
  const g = canvas.getContext('2d');
  g.fillStyle = '#000';
  g.fillRect(0, 0, WIDTH, HEIGHT);

  const image = new Image();
  image.onload = () => {
    const scale = Math.min(WIDTH / image.naturalWidth, HEIGHT / image.naturalHeight);
    const w = image.naturalWidth * scale;
    const h = image.naturalHeight * scale;
    g.fillRect(0, 0, WIDTH, HEIGHT);
    g.drawImage(image, (WIDTH - w) / 2, (HEIGHT - h) / 2, w, h);
  };
  const draw = () => {
    const frame = getFrame(src);
    if (frame) image.src = frame;
  };
  const off = onFrame((id) => id === src && draw());
  draw();

  const stream = canvas.captureStream(10);
  const mimeType = ['video/webm;codecs=vp9', 'video/webm;codecs=vp8', 'video/webm'].find((type) => MediaRecorder.isTypeSupported(type));
  const recorder = new MediaRecorder(stream, { mimeType, videoBitsPerSecond: 700000 });
  const chunks = [];
  const started = Date.now();
  let size = 0;

  const stop = () => {
    if (recorder.state !== 'inactive') recorder.stop();
  };
  const timer = setInterval(() => {
    const seconds = (Date.now() - started) / 1000;
    onTick(seconds);
    if (seconds >= maxSeconds) stop();
  }, 250);

  recorder.ondataavailable = (e) => {
    if (!e.data.size) return;
    chunks.push(e.data);
    size += e.data.size;
    if (size > maxBytes * 0.9) stop();
  };
  recorder.onstop = () => {
    off();
    clearInterval(timer);
    stream.getTracks().forEach((track) => track.stop());
    onDone(new Blob(chunks, { type: 'video/webm' }), Math.max(1, Math.round((Date.now() - started) / 1000)));
  };
  recorder.start(1000);
  return stop;
}

function toBase64(blob) {
  return new Promise((resolve, reject) => {
    const reader = new FileReader();
    reader.onload = () => resolve(String(reader.result).split(',')[1] || '');
    reader.onerror = reject;
    reader.readAsDataURL(blob);
  });
}

// The video travels to the server in pieces; the server is the one that knows the webhook.
export async function uploadRecording(token, blob, seconds) {
  if (!inGame) {
    if (import.meta.env.DEV) {
      const item = { id: Date.now(), t: Math.floor(Date.now() / 1000), src: 0, name: 'preview', by: 'preview', seconds, url: URL.createObjectURL(blob) };
      setTimeout(() => window.postMessage({ type: 'push', kind: 'recording', payload: { token, item } }, '*'), 600);
    }
    return;
  }
  const data = await toBase64(blob);
  const total = Math.ceil(data.length / PART);
  for (let i = 0; i < total; i += 1) {
    send('recording', { token, index: i + 1, total, seconds, data: data.slice(i * PART, (i + 1) * PART) });
  }
}
