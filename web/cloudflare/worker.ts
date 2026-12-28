// The same site on Cloudflare, awake at a fixed address. One Durable Object runs the server, since a request that waits for
// an order must share memory with the one that places it. It also keeps the orders, which outlive a quiet object.

import { handleAsNodeRequest } from 'cloudflare:node';
import { DurableObject } from 'cloudflare:workers';
import type { AddressInfo } from 'node:net';
import callback from '../public/callback.html';
import index from '../public/index.html';
import { Orders } from '../src/orders.ts';
import type { Placed } from '../src/orders.ts';
import { pantry } from '../src/server.ts';

const PAGES: Record<string, string> = { '/public/index.html': index, '/public/callback.html': callback };

interface Env {
  RESTAURANT: DurableObjectNamespace<Restaurant>;
  VISITS: RateLimit;
  TENSORPASS_SITE_KEY?: string;
}

export class Restaurant extends DurableObject<Env> {
  private readonly port: number;

  constructor(state: DurableObjectState, env: Env) {
    super(state, env);
    const { kv } = state.storage;
    const orders = new Orders(kv.list<Placed>(), (visitor, placed) => {
      placed ? kv.put(visitor, placed) : kv.delete(visitor);
    });
    const read = async (path: string) => PAGES[path] ?? Promise.reject(new Error(`No file ${path}`));
    // Any free port. Cloudflare may build the object again beside the old one, which still holds its own.
    const server = pantry({ siteKey: env.TENSORPASS_SITE_KEY, orders, read }).listen(0);
    this.port = (server.address() as AddressInfo).port;
  }

  override fetch(request: Request): Promise<Response> {
    return handleAsNodeRequest(this.port, request);
  }
}

export default {
  // The free plan counts requests and writes by the day, so one address alone may not use them up.
  async fetch(request, env) {
    const { success } = await env.VISITS.limit({ key: request.headers.get('cf-connecting-ip') ?? '' });
    return success ? env.RESTAURANT.getByName('casa-oliva').fetch(request) : new Response('Too many requests', { status: 429 });
  },
} satisfies ExportedHandler<Env>;
