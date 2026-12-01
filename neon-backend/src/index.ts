import { app } from './app.js';

/**
 * Neon Function entry point.
 * Neon ka runtime default export ka `fetch(request)` call karta hai.
 */
const handler = {
  fetch: (request: Request): Response | Promise<Response> => app.fetch(request),
};

export default handler;
