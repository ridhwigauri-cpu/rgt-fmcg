/**
 * Local HTTP server — Neon CLI ke bina backend laptop par chalane ke liye.
 *
 *   npm run build
 *   DATABASE_URL='postgresql://...' node dist/src/dev.js
 *   → http://localhost:8787/api/health
 *
 * (Neon par deploy karte waqt iski zaroorat nahi — `neon dev` ya `neon deploy` use karein.)
 */
import { createServer } from 'node:http';

import { app } from './app.js';

const port = Number(process.env.PORT ?? 8787);

const server = createServer(async (req, res) => {
  try {
    const chunks: Buffer[] = [];
    for await (const chunk of req) chunks.push(chunk as Buffer);
    const payload = Buffer.concat(chunks);
    const host = req.headers.host ?? `localhost:${port}`;
    const url = `http://${host}${req.url ?? '/'}`;
    const method = req.method ?? 'GET';
    const request = new Request(url, {
      method,
      headers: req.headers as Record<string, string>,
      body: ['GET', 'HEAD'].includes(method) || payload.length === 0 ? undefined : payload,
    });
    const response = await app.fetch(request);
    res.statusCode = response.status;
    response.headers.forEach((value, key) => res.setHeader(key, value));
    res.end(Buffer.from(await response.arrayBuffer()));
  } catch (err) {
    console.error('[dev] error', err);
    res.statusCode = 500;
    res.setHeader('content-type', 'application/json');
    res.end(JSON.stringify({ detail: String(err) }));
  }
});

server.listen(port, () => {
  console.log(`RGT API local: http://localhost:${port}/api/health`);
});
