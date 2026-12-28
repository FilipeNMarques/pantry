import assert from 'node:assert/strict';
import { once } from 'node:events';
import type { AddressInfo } from 'node:net';
import { after, before, test } from 'node:test';
import { setTimeout } from 'node:timers/promises';
import { Client } from '@modelcontextprotocol/sdk/client/index.js';
import { StreamableHTTPClientTransport } from '@modelcontextprotocol/sdk/client/streamableHttp.js';
import { Orders } from '../src/orders.ts';
import { pantry } from '../src/server.ts';

const server = pantry({ siteKey: 'tpk_test' });
let origin = '';

before(async () => {
  await once(server.listen(0, '127.0.0.1'), 'listening');
  origin = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
});
after(() => {
  server.closeAllConnections();
  server.close();
});

/** A visitor who comes in as the app does: the week first, then the chat with the same cookie. */
async function visit() {
  const cookie = (await fetch(`${origin}/api/week`)).headers.get('set-cookie')!.split(';')[0];
  const client = new Client({ name: 'test', version: '0' });
  await client.connect(new StreamableHTTPClientTransport(new URL('/api/mcp', origin), {
    requestInit: { headers: { cookie } },
  }));
  const call = async (name: string, args = {}) => {
    const { content } = await client.callTool({ name, arguments: args });
    return JSON.parse((content as { text: string }[])[0].text);
  };
  const week = async (method = 'GET') => (await fetch(`${origin}/api/week`, { method, headers: { cookie } })).json();
  return { client, cookie, call, week };
}

const shortOn = (week: any, day: number) => (
  week.ingredients.filter((each: any) => each.levels[day].left < 0).map((each: any) => each.name)
);
const FRIDAY = 2;

test('only the tool that orders goes without readOnlyHint', async () => {
  const { tools } = await (await visit()).client.listTools();
  const writes = tools.filter((tool) => !tool.annotations?.readOnlyHint).map((tool) => tool.name);
  assert.deepEqual(writes, ['order_ingredients']);
});

test('the packs the forecast asks for cover Friday, and the app sees it', async () => {
  const { call, week } = await visit();
  assert.deepEqual(shortOn(await week(), FRIDAY), ['Salmon', 'Burrata', 'Basil']);
  const { runsOut } = await call('forecast_day');
  await call('order_ingredients', Object.fromEntries(runsOut.map((each: any) => [each.ingredient, each.packsToOrder])));
  const after = await week();
  assert.deepEqual(shortOn(after, FRIDAY), []);
  assert.equal(after.tickets.length, 3);
  assert.deepEqual((await call('forecast_day')).runsOut, []);
});

test('an order sent twice is one order', async () => {
  const { call, week } = await visit();
  await Promise.all([call('order_ingredients', { Salmon: 1 }), call('order_ingredients', { Salmon: 1 })]);
  const [ticket] = (await week()).tickets;
  assert.deepEqual(ticket.lines, [{ ingredient: 'Salmon', quantity: 5, unit: 'kg', price: 95 }]);
});

test('each reading of the tools says what runs out at that moment', async () => {
  const { call, client } = await visit();
  const packs = async (day: string) => {
    const { tools } = await client.listTools();
    const { description } = tools.find(({ name }) => name === 'order_ingredients')!;
    const said = JSON.parse(description!.slice(description!.indexOf('{')))[day];
    return said.order ?? said;
  };
  assert.equal(await packs('Wednesday'), 'covered');
  assert.deepEqual(await packs('Friday'), { Salmon: 1, Burrata: 3, Basil: 2 });
  await call('order_ingredients', await packs('Friday'));
  assert.equal(await packs('Friday'), 'covered');
  // What is on order counts, so these are totals too.
  await call('order_ingredients', await packs('Saturday'));
  assert.equal(await packs('Saturday'), 'covered');
});

test("Saturday's order costs the same alone or after Friday's", async () => {
  const cost = async (...days: string[]) => {
    const { call, client, week } = await visit();
    for (const day of days) {
      const { description } = (await client.listTools()).tools.find(({ name }) => name === 'order_ingredients')!;
      await call('order_ingredients', JSON.parse(description!.slice(description!.indexOf('{')))[day].order);
    }
    return (await week()).tickets.reduce((sum: number, { total }: any) => sum + total, 0);
  };
  assert.equal(await cost('Saturday'), 729);
  assert.equal(await cost('Friday', 'Saturday'), 729);
});

test('an order approved from an old forecast neither lowers nor doubles what is on order', async () => {
  const { call, week } = await visit();
  await call('order_ingredients', { Salmon: 3 });
  await call('order_ingredients', { Salmon: 1, Basil: 2 });
  const lines = (await week()).tickets.flatMap((ticket: any) => ticket.lines);
  assert.deepEqual(lines.map((line: any) => [line.ingredient, line.quantity]), [['Salmon', 15], ['Basil', 500]]);
  await call('order_ingredients', { Salmon: 0 });
  assert.deepEqual((await week()).tickets.map((ticket: any) => [ticket.supplier, ticket.total]), [['Green Valley', 18]]);
  await call('order_ingredients', { Basil: 0 });
  assert.deepEqual((await week()).tickets, []);
});

test('a request for the next change waits for the order', async () => {
  const { call, cookie, week } = await visit();
  const { version } = await week();
  const next = fetch(`${origin}/api/week?after=${version}`, { headers: { cookie } }).then((answer) => answer.json());
  assert.equal(await Promise.race([next, setTimeout(100, 'waiting')]), 'waiting');
  await call('order_ingredients', { Basil: 2 });
  assert.equal(((await next) as any).tickets.length, 1);
});

test('an order stays with its visitor, and starting over clears it', async () => {
  const [ana, bia] = [await visit(), await visit()];
  await ana.call('order_ingredients', { Lemons: 2 });
  assert.equal((await bia.week()).tickets.length, 0);
  assert.equal((await ana.week()).tickets.length, 1);
  assert.equal((await ana.week('DELETE')).tickets.length, 0);
});

test('starting over with nothing on order writes nothing', () => {
  const saved: string[] = [];
  const orders = new Orders([], (visitor) => saved.push(visitor));
  orders.clear('ana');
  assert.deepEqual(saved, []);
  orders.set('ana', { Rice: 1 });
  orders.clear('ana');
  assert.deepEqual(saved, ['ana', 'ana']);
  assert.deepEqual(orders.read('ana').order, {});
});

test('the page keeps the kitchen of the visitor its address names', async () => {
  const { cookie } = await visit();
  const cookieFor = async (query: string) => (await fetch(`${origin}/?${query}`)).headers.get('set-cookie')!.split(';')[0];
  assert.equal(await cookieFor(cookie), cookie);
  assert.match(await cookieFor('visitor=x;Domain=evil'), /^visitor=[\w-]{36}$/);
});

test('a page of another origin can neither call the tools nor start the week over', async () => {
  const { cookie } = await visit();
  const headers = { cookie, origin: 'https://evil.example' };
  assert.equal((await fetch(`${origin}/api/mcp`, { method: 'POST', headers })).status, 403);
  assert.equal((await fetch(`${origin}/api/week`, { method: 'DELETE', headers })).status, 403);
});

test('the tools take one message a request, and no batch or long body', async () => {
  const { cookie, week } = await visit();
  const headers = { cookie, 'content-type': 'application/json', accept: 'application/json, text/event-stream' };
  const order = { jsonrpc: '2.0', id: 1, method: 'tools/call', params: { name: 'order_ingredients', arguments: { Rice: 1 } } };
  const status = async (body: string) => (await fetch(`${origin}/api/mcp`, { method: 'POST', headers, body })).status;
  assert.equal(await status(JSON.stringify([order, order])), 400);
  assert.equal(await status(JSON.stringify({ ...order, filler: 'x'.repeat(2_000_000) })), 400);
  assert.equal(await status('{'), 400);
  assert.deepEqual((await week()).tickets, []);
  assert.equal(await status(JSON.stringify(order)), 200);
  assert.equal((await week()).tickets.length, 1);
});

test('no other site may show the page in a frame', async () => {
  assert.match((await fetch(origin)).headers.get('content-security-policy')!, /frame-ancestors 'none'/);
});

test('scripts are served from the packages and from nowhere else', async () => {
  assert.equal((await fetch(`${origin}/aiconnect-sdk/callback.js`)).status, 200);
  assert.equal((await fetch(`${origin}/elements/..%2fpackage.json`)).status, 404);
});

test('the visitor cookie is Secure over HTTPS alone', async () => {
  const cookie = async (headers = {}) => (await fetch(`${origin}/api/week`, { headers })).headers.get('set-cookie')!;
  assert.match(await cookie({ 'x-forwarded-proto': 'https' }), /; Secure$/);
  assert.doesNotMatch(await cookie(), /Secure/);
});
