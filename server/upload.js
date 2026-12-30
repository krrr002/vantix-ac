// Discord wants files as multipart and the Lua HTTP client is not safe with binary bodies.
const https = require('https');

const HOSTS = ['discord.com', 'ptb.discord.com', 'canary.discord.com', 'discordapp.com'];

function send(url, payload, file) {
  return new Promise((resolve) => {
    const boundary = '----vantix' + Date.now().toString(16) + Math.random().toString(16).slice(2);
    const head = Buffer.from(
      `--${boundary}\r\nContent-Disposition: form-data; name="payload_json"\r\nContent-Type: application/json\r\n\r\n${payload}\r\n` +
        `--${boundary}\r\nContent-Disposition: form-data; name="files[0]"; filename="${file.name}"\r\nContent-Type: ${file.type}\r\n\r\n`
    );
    const tail = Buffer.from(`\r\n--${boundary}--\r\n`);
    const target = new URL(url);

    const req = https.request(
      {
        method: 'POST',
        hostname: target.hostname,
        path: target.pathname + '?wait=true',
        timeout: 45000,
        headers: {
          'Content-Type': 'multipart/form-data; boundary=' + boundary,
          'Content-Length': head.length + file.data.length + tail.length,
        },
      },
      (res) => {
        let body = '';
        res.on('data', (chunk) => (body += chunk));
        res.on('end', () => {
          let link = null;
          try {
            const message = JSON.parse(body);
            link = (message.attachments && message.attachments[0] && message.attachments[0].url) || null;
          } catch {}
          resolve({ status: res.statusCode || 0, link });
        });
      }
    );
    req.on('timeout', () => req.destroy(new Error('timeout')));
    req.on('error', () => resolve({ status: 0, link: null }));
    req.write(head);
    req.write(file.data);
    req.write(tail);
    req.end();
  });
}

if (typeof on === 'function') {
  on('vantix:upload', async (id, url, payload, name, type, base64) => {
    let host = '';
    try {
      host = new URL(url).hostname;
    } catch {}
    if (!HOSTS.includes(host) || !/^[\w.-]+$/.test(name)) {
      emit('vantix:upload:done', id, 0, null);
      return;
    }
    const result = await send(url, payload, { name, type, data: Buffer.from(base64, 'base64') });
    emit('vantix:upload:done', id, result.status, result.link);
  });
}

if (typeof module !== 'undefined' && module.exports) {
  module.exports = { send };
}
