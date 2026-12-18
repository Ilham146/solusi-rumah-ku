'use strict';

const crypto = require('node:crypto');
const fs = require('node:fs');
const path = require('node:path');
const express = require('express');
const QRCode = require('qrcode');
const { Client, LocalAuth } = require('whatsapp-web.js');

const PORT = Number(process.env.PORT || 3001);
const INTERNAL_TOKEN = (process.env.WA_INTERNAL_TOKEN || '').trim();
const SESSION_PATH = process.env.WA_SESSION_PATH || '/data/session';
const CLIENT_ID = process.env.WA_CLIENT_ID || 'srk-otp';
const EXECUTABLE_PATH = process.env.PUPPETEER_EXECUTABLE_PATH || undefined;

if (!INTERNAL_TOKEN) {
  console.error('[wa-gateway] WA_INTERNAL_TOKEN wajib diisi.');
  process.exit(1);
}

const app = express();
app.use(express.json({ limit: '16kb' }));

let state = 'initializing';
let lastQrRaw = null;
let lastQrDataUrl = null;
let lastError = null;
let reconnectTimer = null;

function constantTimeEquals(a, b) {
  const bufA = Buffer.from(a);
  const bufB = Buffer.from(b);
  if (bufA.length !== bufB.length) return false;
  return crypto.timingSafeEqual(bufA, bufB);
}

function requireInternalToken(req, res, next) {
  const authHeader = req.get('authorization') || '';
  const bearer = authHeader.startsWith('Bearer ') ? authHeader.slice(7).trim() : '';
  const headerToken = (req.get('x-internal-token') || '').trim();
  const candidate = bearer || headerToken;

  if (!candidate || !constantTimeEquals(candidate, INTERNAL_TOKEN)) {
    return res.status(401).json({ error: 'Unauthorized' });
  }
  return next();
}

function normalizeIndonesianPhone(input) {
  let digits = String(input || '').replace(/\D/g, '');
  if (digits.startsWith('0')) {
    digits = `62${digits.slice(1)}`;
  } else if (digits.startsWith('8')) {
    digits = `62${digits}`;
  }
  if (!/^628\d{7,13}$/.test(digits)) {
    return null;
  }
  return digits;
}

const client = new Client({
  authStrategy: new LocalAuth({
    clientId: CLIENT_ID,
    dataPath: SESSION_PATH,
  }),
  puppeteer: {
    executablePath: EXECUTABLE_PATH,
    headless: true,
    args: [
      '--no-sandbox',
      '--disable-setuid-sandbox',
      '--disable-dev-shm-usage',
      '--disable-gpu',
      '--no-zygote',
      '--disable-component-update',
    ],
  },
});

client.on('qr', async (qr) => {
  state = 'qr';
  lastQrRaw = qr;
  lastError = null;
  try {
    lastQrDataUrl = await QRCode.toDataURL(qr);
    const ascii = await QRCode.toString(qr, { type: 'terminal', small: true });
    console.log('\n[wa-gateway] Scan QR di WhatsApp -> Linked devices -> Link a device:');
    console.log(ascii);
  } catch (err) {
    console.error('[wa-gateway] Gagal render QR:', err.message);
  }
});

client.on('authenticated', () => {
  state = 'authenticated';
  lastQrRaw = null;
  lastQrDataUrl = null;
  lastError = null;
  console.log('[wa-gateway] Authenticated.');
});

client.on('ready', () => {
  state = 'ready';
  lastQrRaw = null;
  lastQrDataUrl = null;
  lastError = null;
  console.log('[wa-gateway] Client ready.');
});

client.on('auth_failure', (msg) => {
  state = 'auth_failure';
  lastError = String(msg || 'Authentication failure');
  console.error('[wa-gateway] Auth failure:', lastError);
});

client.on('disconnected', (reason) => {
  state = 'disconnected';
  lastError = String(reason || 'Disconnected');
  console.warn('[wa-gateway] Disconnected:', lastError);

  if (!reconnectTimer) {
    reconnectTimer = setTimeout(() => {
      reconnectTimer = null;
      client.initialize().catch((err) => {
        lastError = err.message;
        console.error('[wa-gateway] Re-init failed:', err.message);
      });
    }, 5000);
  }
});

app.get('/health', (req, res) => {
  res.status(200).json({ ok: true, status: state });
});

app.get('/status', requireInternalToken, (req, res) => {
  res.status(200).json({
    status: state,
    ready: state === 'ready',
    has_qr: Boolean(lastQrRaw),
    error: lastError,
  });
});

app.get('/qr', requireInternalToken, (req, res) => {
  if (state === 'ready') {
    return res.status(200).json({ status: state, qr_data_url: null });
  }
  if (!lastQrDataUrl) {
    return res.status(404).json({ status: state, error: 'QR belum tersedia' });
  }
  return res.status(200).json({ status: state, qr_data_url: lastQrDataUrl });
});

app.post('/send-otp', requireInternalToken, async (req, res) => {
  const { phone, message } = req.body || {};

  if (state !== 'ready') {
    return res.status(503).json({ error: 'WhatsApp gateway belum siap', status: state });
  }

  const normalized = normalizeIndonesianPhone(phone);
  if (!normalized) {
    return res.status(422).json({ error: 'Format nomor telepon tidak valid' });
  }

  const text = String(message || '').trim();
  if (!text || text.length > 500) {
    return res.status(422).json({ error: 'Isi pesan wajib diisi (maks 500 karakter)' });
  }

  const numberDetails = await client.getNumberId(normalized);
  if (!numberDetails) {
    return res.status(422).json({ error: 'Nomor tidak terdaftar di WhatsApp' });
  }

  await client.sendMessage(numberDetails._serialized, text);
  console.log(`[wa-gateway] OTP terkirim ke ${normalized.slice(0, 4)}****${normalized.slice(-3)}`);

  return res.status(200).json({ sent: true });
});

app.post('/send-message', requireInternalToken, async (req, res, next) => {
  try {
    const { phone, message } = req.body || {};

    if (state !== 'ready') {
      return res.status(503).json({ error: 'WhatsApp gateway belum siap', status: state });
    }

    const normalized = normalizeIndonesianPhone(phone);
    if (!normalized) {
      return res.status(422).json({ error: 'Format nomor telepon tidak valid' });
    }

    const text = String(message || '').trim();
    if (!text || text.length > 1000) {
      return res.status(422).json({ error: 'Isi pesan wajib diisi (maks 1000 karakter)' });
    }

    const numberDetails = await client.getNumberId(normalized);
    if (!numberDetails) {
      return res.status(422).json({ error: 'Nomor tidak terdaftar di WhatsApp' });
    }

    await client.sendMessage(numberDetails._serialized, text);
    console.log(`[wa-gateway] Notifikasi terkirim ke ${normalized.slice(0, 4)}****${normalized.slice(-3)}`);

    return res.status(200).json({ sent: true });
  } catch (err) {
    return next(err);
  }
});

app.use((req, res) => {
  res.status(404).json({ error: 'Not found' });
});

app.use((err, req, res, next) => {
  console.error('[wa-gateway] Unhandled error:', err.message);
  if (res.headersSent) return next(err);
  return res.status(500).json({ error: 'Internal server error' });
});

const server = app.listen(PORT, '0.0.0.0', () => {
  console.log(`[wa-gateway] Listening on port ${PORT}`);
  const profileDir = path.join(SESSION_PATH, `session-${CLIENT_ID}`);
  function cleanStaleChromiumLocks() {
    for (const fileName of ['SingletonLock', 'SingletonSocket', 'SingletonCookie']) {
      const target = path.join(profileDir, fileName);
      try {
        fs.unlinkSync(target);
        console.log(`[wa-gateway] Menghapus stale lock: ${fileName}`);
      } catch (err) {
        if (err && err.code !== 'ENOENT') {
          console.warn(`[wa-gateway] Gagal hapus lock ${fileName}: ${err.message}`);
        }
      }
    }
  }
  cleanStaleChromiumLocks();
  client.initialize().catch((err) => {
    state = 'disconnected';
    lastError = err.message;
    console.error('[wa-gateway] Initial startup failed:', err.message);
  });
});

async function shutdown(signal) {
  console.log(`[wa-gateway] Menerima ${signal}, menutup sesi...`);
  if (reconnectTimer) clearTimeout(reconnectTimer);
  try {
    await client.destroy();
  } catch (_) {}
  server.close(() => process.exit(0));
}

process.on('SIGTERM', () => shutdown('SIGTERM'));
process.on('SIGINT', () => shutdown('SIGINT'));