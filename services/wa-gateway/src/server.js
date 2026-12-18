import http from 'node:http';

const port = Number(process.env.PORT || 3001);

const server = http.createServer((req, res) => {
  if (req.url === '/health' && req.method === 'GET') {
    res.writeHead(200, { 'Content-Type': 'application/json' });
    res.end(JSON.stringify({ status: 'ok', mode: 'phase1a_stub' }));
    return;
  }

  res.writeHead(501, { 'Content-Type': 'application/json' });
  res.end(JSON.stringify({ error: 'WA gateway aktif penuh pada Phase 1B' }));
});

server.listen(port, '0.0.0.0', () => {
  console.log(`wa-gateway stub listening on :${port}`);
});