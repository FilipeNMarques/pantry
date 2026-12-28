// What the app in ../ios relies on, checked in Chrome with a stand-in for OpenRouter: a provider's
// page that never opens in the web view, and an answer that comes back to it through the callback page.
// Chrome plays the web view here, so this covers the page's half. The app's half needs a simulator or a phone.

import assert from 'node:assert/strict';
import { once } from 'node:events';
import type { AddressInfo } from 'node:net';
import { after, before, test } from 'node:test';
import { chromium, devices } from 'playwright-core';
import type { Browser, Page } from 'playwright-core';
import { pantry } from '../src/server.ts';

const WEB_VIEW = 'Mozilla/5.0 (iPhone; CPU iPhone OS 26_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) '
  + 'Mobile/15E148';
const CORS = { 'access-control-allow-origin': '*', 'access-control-allow-headers': '*' };
const server = pantry();
let origin = '';
let browser: Browser;

before(async () => {
  await once(server.listen(0, '127.0.0.1'), 'listening');
  origin = `http://127.0.0.1:${(server.address() as AddressInfo).port}`;
  browser = await chromium.launch({ channel: 'chrome' });
});
after(async () => {
  await browser.close();
  server.closeAllConnections();
  server.close();
});

const chunk = (delta: object, finish: string | null = null) => (
  `data: ${JSON.stringify({ id: 'a', model: 'test', choices: [{ index: 0, delta, finish_reason: finish }] })}\n\n`
);
const callTool = (id: string, name: string, args: object) => chunk({
  tool_calls: [{ index: 0, id, type: 'function', function: { name, arguments: JSON.stringify(args) } }],
}) + chunk({}, 'tool_calls');

/** The model's part, scripted: check Friday, order what is short, say it is done. */
function answerTo({ messages }: { messages: { role: string }[] }): string {
  const results = messages.filter(({ role }) => role === 'tool').length;
  const steps = [
    callTool('c1', 'forecast_day', { day: 'Friday' }),
    chunk({ content: 'Three things run out on Friday: **salmon** (4.7 kg short), **burrata** (32 short) and **basil** (325 g short).' })
      + callTool('c2', 'order_ingredients', { Salmon: 1, Burrata: 3, Basil: 2 }),
    chunk({ content: 'Done. All three arrive on Thursday, so Friday is covered.' }) + chunk({}, 'stop'),
  ];
  return `${steps[results]}data: [DONE]\n\n`;
}

interface WebView {
  page: Page;
  /** The provider's address the app stopped, which it opens in the system's sign in sheet. */
  authorize: Promise<URL>;
}

async function openWebView(): Promise<WebView> {
  const context = await browser.newContext({ ...devices['iPhone 15'], userAgent: WEB_VIEW });
  context.setDefaultTimeout(5000);
  const { promise: authorize, resolve } = Promise.withResolvers<URL>();
  await context.route('https://openrouter.ai/**', async (route) => {
    const url = new URL(route.request().url());
    if (url.pathname === '/api/v1/chat/completions') {
      await route.fulfill({ body: answerTo(route.request().postDataJSON()), contentType: 'text/event-stream', headers: CORS });
    } else if (url.pathname === '/auth') {
      resolve(url);
      // The browser stays on its page after a 204, as a web view does when the app cancels the navigation.
      await route.fulfill({ status: 204 });
    } else {
      const found = url.pathname === '/api/v1/auth/keys';
      await route.fulfill({ status: found ? 200 : 404, json: { key: 'sk-or-test' }, headers: CORS });
    }
  });
  const page = await context.newPage();
  await page.goto(origin);
  return { page, authorize };
}

async function startSignIn({ page, authorize }: WebView): Promise<URL> {
  await page.getByRole('button', { name: 'Sign in with OpenRouter' }).click();
  return authorize;
}

const callback = (authorize: URL, answer: Record<string, string>) => (
  `${authorize.searchParams.get('callback_url')}?${new URLSearchParams({ state: authorize.searchParams.get('state')!, ...answer })}`
);

const signedIn = (page: Page) => page.waitForFunction(() => JSON.stringify(localStorage).includes('sk-or-test'), null, { timeout: 5000 });

test('the callback page hands an answer it did not ask for to the app', async () => {
  const context = await browser.newContext();
  const page = await context.newPage();
  const client = await context.newCDPSession(page);
  await client.send('Page.enable');
  const handed = new Promise<string>((resolve) => {
    client.on('Page.frameRequestedNavigation', ({ url }) => resolve(url));
  });
  // The load never ends for Chrome, which knows no app for the scheme.
  void page.goto(`${origin}/aiconnect/callback?code=c1&state=s1`).catch(() => {});
  assert.equal(await handed, 'aiconnecthost://signed-in?code=c1&state=s1');
  await context.close();
});

/** A web view that opens no popup, as SwiftUI's `WebView` does. */
const opensNoPopup = (page: Page) => page.evaluate(() => { window.open = () => null; });

test('a web view that opens no popup finishes the sign in in the page', async () => {
  const view = await openWebView();
  await opensNoPopup(view.page);
  const authorize = await startSignIn(view);
  await view.page.goto(callback(authorize, { code: 'c1' })).catch(() => {}); // The callback page goes on at once.
  await view.page.waitForURL(`${origin}/`);
  await signedIn(view.page);
  await view.page.context().close();
});

test('a dismissed sheet reads as a declined sign in', async () => {
  const view = await openWebView();
  await opensNoPopup(view.page);
  const authorize = await startSignIn(view);
  await view.page.goto(callback(authorize, { error: 'access_denied' })).catch(() => {});
  await view.page.waitForURL(`${origin}/`);
  await view.page.getByRole('button', { name: 'Sign in with OpenRouter' }).waitFor();
  assert.doesNotMatch(await view.page.evaluate(() => JSON.stringify(localStorage)), /sk-or/);
  await view.page.context().close();
});

test('the chat checks Friday, and the order goes out once the manager approves it', async () => {
  const view = await openWebView();
  const { page } = view;
  await opensNoPopup(page);
  const authorize = await startSignIn(view);
  await page.goto(callback(authorize, { code: 'c1' })).catch(() => {});
  await signedIn(page);
  await page.getByRole('button', { name: 'What runs out on Friday?' }).click();
  await page.getByRole('button', { name: 'Approve', exact: true }).click();
  await page.getByText('Friday is covered').waitFor();
  assert.equal(await page.evaluate(() => JSON.parse(localStorage.getItem('aiconnect:web-account')!).account), 'openrouter');
  const week = await page.evaluate(async () => (await fetch('/api/week')).json());
  assert.equal(week.tickets.length, 3);
  await page.context().close();
});

test('Open in Safari keeps the kitchen of the app', async () => {
  const context = await browser.newContext({ ...devices['iPhone 15'], userAgent: WEB_VIEW });
  const page = await context.newPage();
  const visitor = `visitor=${crypto.randomUUID()}`;
  await page.goto(`${origin}/?${visitor}`);
  const safari = page.getByRole('link', { name: 'Open in Safari' });
  assert.equal(await safari.getAttribute('href'), `x-safari-${origin}/?${visitor}`);
  await context.close();
});

test('the page names the account that answers to the app, and never its key', async () => {
  const context = await browser.newContext({ ...devices['iPhone 15'], userAgent: WEB_VIEW });
  await context.addInitScript(() => {
    const told: unknown[] = [];
    Object.assign(window, { told, webkit: { messageHandlers: { account: { postMessage: (each: unknown) => told.push(each) } } } });
  });
  const page = await context.newPage();
  await page.goto(origin);
  const told = () => page.evaluate(() => JSON.stringify((window as unknown as { told: unknown[] }).told));
  await page.waitForFunction(() => (window as unknown as { told: unknown[] }).told.length === 1);
  await page.evaluate(() => localStorage.setItem('aiconnect:web-account', '{"account":"openrouter","key":"sk-or-test"}'));
  await page.waitForFunction(() => (window as unknown as { told: unknown[] }).told.length === 2);
  assert.equal(await told(), '[null,"openrouter"]');
  await context.close();
});
