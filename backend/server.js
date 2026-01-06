import http from 'node:http';
import { WebSocket, WebSocketServer } from 'ws';

const PORT = Number(process.env.PORT || 3001);
const WS_PATH = process.env.WS_PATH || '/ws';

// Binance Futures has contract multipliers for some meme perps.
// We normalize them back into "1 token" spot-like prices for the UI.
const SYMBOLS = {
  '1000PEPEUSDT': { asset: 'PEPE', divisor: 1000 },
  '1000000MOGUSDT': { asset: 'MOG', divisor: 1_000_000 },
  'FARTCOINUSDT': { asset: 'FARTCOIN', divisor: 1 },
};

/** @type {{ PEPE: number; MOG: number; FARTCOIN: number }} */
let latestPrices = {
  PEPE: 0.00001,
  MOG: 0.000001,
  FARTCOIN: 0.01,
};
let latestTs = Date.now();

function json(res, status, body) {
  res.writeHead(status, {
    'Content-Type': 'application/json; charset=utf-8',
    'Access-Control-Allow-Origin': '*',
  });
  res.end(JSON.stringify(body));
}

const server = http.createServer((req, res) => {
  if (!req.url) return json(res, 400, { error: 'Bad request' });

  if (req.method === 'GET' && req.url === '/health') {
    return json(res, 200, { ok: true, ts: Date.now() });
  }

  if (req.method === 'GET' && req.url === '/api/markets') {
    return json(res, 200, { markets: ['PEPE-PERP', 'MOG-PERP', 'FARTCOIN-PERP'] });
  }

  if (req.method === 'GET' && req.url === '/api/prices') {
    return json(res, 200, { prices: latestPrices, timestamp: latestTs });
  }

  // Minimal CORS preflight support (nice for future endpoints).
  if (req.method === 'OPTIONS') {
    res.writeHead(204, {
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'GET,POST,PATCH,OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type, Authorization',
    });
    return res.end();
  }

  return json(res, 404, { error: 'Not found' });
});

const wss = new WebSocketServer({ server, path: WS_PATH });

function broadcast(msgObj) {
  const msg = JSON.stringify(msgObj);
  for (const client of wss.clients) {
    if (client.readyState === WebSocket.OPEN) client.send(msg);
  }
}

wss.on('connection', (ws) => {
  // Send an immediate snapshot.
  ws.send(
    JSON.stringify({
      type: 'prices',
      ts: latestTs,
      prices: latestPrices,
    })
  );
});

let binanceWs = null;
let reconnectTimer = null;

function connectBinance() {
  if (reconnectTimer) {
    clearTimeout(reconnectTimer);
    reconnectTimer = null;
  }

  const streams = Object.keys(SYMBOLS).map((s) => `${s.toLowerCase()}@miniTicker`);
  const url = `wss://fstream.binance.com/stream?streams=${streams.join('/')}`;

  console.log('🔌 Connecting to Binance Futures streams:', streams.join(', '));
  binanceWs = new WebSocket(url);

  binanceWs.on('open', () => {
    console.log('✅ Binance Futures connected');
  });

  binanceWs.on('message', (data) => {
    try {
      const jsonMsg = JSON.parse(data.toString());
      const payload = jsonMsg?.data;
      const symbol = payload?.s;
      const closeStr = payload?.c;
      if (!symbol || !closeStr) return;

      const meta = SYMBOLS[symbol];
      if (!meta) return;

      const raw = Number.parseFloat(closeStr);
      if (!Number.isFinite(raw) || raw <= 0) return;

      const normalized = raw / meta.divisor;
      latestPrices = { ...latestPrices, [meta.asset]: normalized };
      latestTs = Date.now();

      broadcast({
        type: 'prices',
        ts: latestTs,
        prices: latestPrices,
      });
    } catch {
      // Ignore malformed messages
    }
  });

  binanceWs.on('close', () => {
    console.log('⚠️ Binance Futures disconnected. Reconnecting...');
    reconnectTimer = setTimeout(connectBinance, 2000);
  });

  binanceWs.on('error', (err) => {
    console.error('❌ Binance WS error:', err?.message || err);
    try {
      binanceWs?.close();
    } catch {
      // ignore
    }
  });
}

connectBinance();

server.listen(PORT, () => {
  console.log(`🚀 Local backend listening on http://localhost:${PORT}`);
  console.log(`🔁 Price WS listening on ws://localhost:${PORT}${WS_PATH}`);
});


