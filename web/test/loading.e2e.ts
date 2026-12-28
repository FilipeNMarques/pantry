// The page while AI Connect's script is on its way, late or missing, checked in Chrome.

import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { once } from 'node:events';
import type { AddressInfo } from 'node:net';
import { after, before, test } from 'node:test';
import type { TestContext } from 'node:test';
import { chromium } from 'playwright-core';
import type { Browser, Page } from 'playwright-core';
import { pantry } from '../src/server.ts';

const SCRIPT = '**/elements/aiconnect-elements.js';
const MISSING = 'The assistant could not load. Check your connection and try again.';
const FOOTER = 'Free answers may be used to train AI models.';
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

async function newPage(t: TestContext): Promise<Page> {
  const page = await browser.newPage();
  t.after(() => page.close());
  return page;
}

/** Holds AI Connect's script back until the function it returns is called. */
async function holdScript(page: Page): Promise<() => void> {
  let arrive = () => {};
  const held = new Promise<void>((resolve) => { arrive = resolve; });
  await page.route(SCRIPT, async (route) => {
    await held;
    await route.continue();
  });
  return arrive;
}

test('while the chat still loads, its footer does not show alone', async (t) => {
  const page = await newPage(t);
  const arrive = await holdScript(page);
  await page.goto(origin, { waitUntil: 'commit' });
  const line = page.getByText(FOOTER);
  await line.waitFor({ state: 'attached' });
  assert.equal(await line.isVisible(), false);
  arrive();
  await line.waitFor();
});

test('when AI Connect fails to load, the page says so, and Try Again brings the chat', async (t) => {
  const page = await newPage(t);
  await page.route(SCRIPT, (route) => route.abort());
  await page.goto(`${origin}/?visitor=${randomUUID()}`);
  await page.getByText(MISSING).waitFor();
  assert.equal(await page.getByRole('link', { name: 'Back to Pantry' }).isVisible(), true);

  await page.unroute(SCRIPT);
  await page.getByRole('button', { name: 'Try Again' }).click();
  await page.getByText(FOOTER).waitFor();
  assert.equal(await page.getByText(MISSING).isVisible(), false);
});

test('when AI Connect is late, the page says so after 8 seconds, and stops once it arrives', async (t) => {
  const page = await newPage(t);
  await page.clock.install();
  const arrive = await holdScript(page);
  await page.goto(origin, { waitUntil: 'commit' });
  const message = page.getByText(MISSING);
  await message.waitFor({ state: 'attached' });
  await page.clock.runFor(7000);
  assert.equal(await message.isVisible(), false);
  await page.clock.runFor(1500);
  await message.waitFor();
  assert.equal(await page.getByRole('link', { name: 'Back to Pantry' }).count(), 0);

  arrive();
  await page.getByText(FOOTER).waitFor();
  assert.equal(await message.isVisible(), false);
});
