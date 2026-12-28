// The restaurant's site: the page with the AI Connect chat, its MCP server at /api/mcp, the stock the app draws at
// /api/week, and the return page of the web sign ins.

import { randomUUID } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { createServer } from 'node:http';
import type { IncomingMessage, Server, ServerResponse } from 'node:http';
import { extname, join, normalize, sep } from 'node:path';
import { fileURLToPath } from 'node:url';
import { StreamableHTTPServerTransport } from '@modelcontextprotocol/sdk/server/streamableHttp.js';
import { week } from './kitchen.ts';
import { pantryServer } from './mcp.ts';
import { Orders } from './orders.ts';

const TYPES: Record<string, string> = {
  '.css': 'text/css', '.html': 'text/html', '.js': 'text/javascript', '.map': 'application/json',
};

// Both packages are served from node_modules, so the page runs the exact versions of package-lock.json.
const SCRIPTS: Record<string, string> = {
  '/elements/': '/node_modules/@tensorpass/aiconnect-elements/dist',
  '/aiconnect-sdk/': '/node_modules/@tensorpass/aiconnect/dist',
};

// Shorter than the 60 seconds after which the app and most proxies give up on an answer.
const WAIT_MS = 25_000;

// Far above what a call to a tool takes.
const MAX_CALL = 16_384;

// No other site may show the chat in a frame, where a click meant for that site could land on Approve.
const HEADERS = {
  'content-security-policy': "frame-ancestors 'none'; base-uri 'none'; object-src 'none'",
  'x-content-type-options': 'nosniff',
};

/** Reads a file of this folder. On Cloudflare there is no disk, so worker.ts brings its own. */
type Read = (path: string) => Promise<string | Buffer>;

interface Site {
  orders: Orders;
  siteKey: string;
  read: Read;
}

const fromDisk: Read = (path) => readFile(join(fileURLToPath(new URL('..', import.meta.url)), path));

function send(response: ServerResponse, status: number, type: string, body: string | Buffer): void {
  response.writeHead(status, { ...HEADERS, 'content-type': `${type}; charset=utf-8` });
  response.end(body);
}

function json(response: ServerResponse, value: unknown): void {
  response.setHeader('cache-control', 'no-store');
  send(response, 200, 'application/json', JSON.stringify(value));
}

const visitorOf = (request: IncomingMessage) => /(?:^|;\s*)visitor=([\w-]{36})/.exec(request.headers.cookie ?? '')?.[1];

/**
 * The visitor's id, given out on their first request. The app asks for the week first and names its visitor in the page's
 * address, so the chat keeps the same kitchen in the app, in Safari and in the AI Wallet app. In a product that address
 * would hold a code that works once.
 */
function welcome(request: IncomingMessage, response: ServerResponse, named: string | null = null): string {
  const known = visitorOf(request);
  const visitor = named && /^[\w-]{36}$/.test(named) ? named : known ?? randomUUID();
  if (visitor === known) {
    return visitor;
  }
  // Cloudflare and the tunnels name the visitor's own scheme. A plain localhost has none, and Safari drops a Secure cookie there.
  const secure = request.headers['x-forwarded-proto'] === 'https' ? '; Secure' : '';
  response.setHeader('set-cookie', `visitor=${visitor}; Path=/; Max-Age=2592000; HttpOnly; SameSite=Lax${secure}`);
  return visitor;
}

async function page(response: ServerResponse, { siteKey, read }: Site): Promise<void> {
  const html = await read('/public/index.html');
  send(response, 200, 'text/html', html.toString().replace('{{siteKey}}', siteKey));
}

async function script(pathname: string, response: ServerResponse, read: Read): Promise<boolean> {
  const prefix = Object.keys(SCRIPTS).find((each) => pathname.startsWith(each));
  if (!prefix) {
    return false;
  }
  const file = normalize(join(SCRIPTS[prefix], pathname.slice(prefix.length)));
  const body = file.startsWith(SCRIPTS[prefix] + sep) ? await read(file).catch(() => null) : null;
  if (body) {
    send(response, 200, TYPES[extname(file)] ?? 'application/octet-stream', body);
  } else {
    send(response, 404, 'text/plain', 'Not found');
  }
  return true;
}

// Another site's page may not call the tools with this visitor's cookie.
function sameOrigin({ headers }: IncomingMessage): boolean {
  return !headers.origin || (URL.canParse(headers.origin) && new URL(headers.origin).host === headers.host);
}

// One message a request, as AI Connect sends them. A batch could hold a hundred orders, each a write to the storage.
async function message(request: IncomingMessage): Promise<object | null> {
  let text = '';
  // Read to the end even when it is too long: leaving early breaks the connection, and the visitor's next request with it.
  for await (const chunk of request.setEncoding('utf8')) {
    text = text.length > MAX_CALL ? text : text + chunk;
  }
  if (text.length > MAX_CALL) {
    return null;
  }
  try {
    const value: unknown = JSON.parse(text);
    return value && typeof value === 'object' && !Array.isArray(value) ? value : null;
  } catch {
    return null;
  }
}

// Stateless: one server and one transport per request.
async function mcp(request: IncomingMessage, response: ServerResponse, orders: Orders): Promise<void> {
  const visitor = visitorOf(request);
  if (!visitor || !sameOrigin(request)) {
    send(response, 403, 'text/plain', 'Open the page first');
    return;
  }
  const call = request.method === 'POST' ? await message(request) : undefined;
  if (call === null) {
    send(response, 400, 'text/plain', 'Send one message');
    return;
  }
  const server = pantryServer(orders, visitor);
  const transport = new StreamableHTTPServerTransport({ sessionIdGenerator: undefined });
  response.on('close', () => void server.close());
  await server.connect(transport);
  await transport.handleRequest(request, response, call);
}

/**
 * The week as JSON. DELETE starts it over, with nothing on order. With `?after=<version>` the answer waits for the
 * next change, so the app shows an order as the chat sends it. The wait is a plain request, since some tunnels and
 * proxies hold a stream back.
 */
async function kitchen(request: IncomingMessage, response: ServerResponse, orders: Orders, after: string | null): Promise<void> {
  if (!sameOrigin(request)) {
    send(response, 403, 'text/plain', 'Another site asked');
    return;
  }
  const visitor = welcome(request, response);
  if (request.method === 'DELETE') {
    orders.clear(visitor);
  } else if (after) {
    const left = new AbortController();
    response.on('close', () => left.abort());
    await orders.changed(visitor, Number(after), AbortSignal.any([left.signal, AbortSignal.timeout(WAIT_MS)]));
  }
  const { order, version } = orders.read(visitor);
  json(response, { version, ...week(order) });
}

async function route(request: IncomingMessage, response: ServerResponse, site: Site): Promise<void> {
  const { orders, read } = site;
  const { pathname, searchParams } = new URL(request.url ?? '/', 'http://localhost');
  if (pathname === '/') {
    welcome(request, response, searchParams.get('visitor'));
    await page(response, site);
  } else if (pathname === '/api/mcp') {
    await mcp(request, response, orders);
  } else if (pathname === '/api/week') {
    await kitchen(request, response, orders, searchParams.get('after'));
  } else if (pathname === '/aiconnect/callback') {
    send(response, 200, 'text/html', await read('/public/callback.html'));
  } else if (!(await script(pathname, response, read))) {
    send(response, 404, 'text/plain', 'Not found');
  }
}

export function pantry({ siteKey = '', orders = new Orders(), read = fromDisk }: Partial<Site> = {}): Server {
  if (siteKey && !/^tpk_[\w-]+$/.test(siteKey)) {
    throw new Error('TENSORPASS_SITE_KEY must start with tpk_');
  }
  const site = { orders, siteKey, read };
  return createServer((request, response) => {
    route(request, response, site).catch((error: unknown) => {
      console.error(error);
      if (!response.headersSent) {
        response.writeHead(500);
      }
      response.end();
    });
  });
}

if (import.meta.main) {
  const port = Number(process.env.PORT ?? 7107);
  pantry({ siteKey: process.env.TENSORPASS_SITE_KEY }).listen(port, 'localhost', () => console.log(`Pantry on http://localhost:${port}`));
}
