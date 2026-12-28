// The restaurant's tools. The two that only read run at once. Sending an order has no `readOnlyHint`, so the chat's
// `approval="ask"` shows the manager a card first. It takes the final number of packs and not packs to add, so a call
// that a browser sends twice leaves the same order.
//
// A model may think for half a minute, so each trip to it counts. AI Connect reads this list again at every question. The
// description of the order therefore holds what runs out at that moment, and the model answers and orders in one trip.

import { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';
import { z } from 'zod';
import { DAYS, forecast, NAMES, outlook, stock, week } from './kitchen.ts';
import type { Orders } from './orders.ts';

const json = (value: unknown) => ({ content: [{ type: 'text' as const, text: JSON.stringify(value) }] });

export function pantryServer(orders: Orders, visitor: string): McpServer {
  const server = new McpServer({ name: 'pantry', version: '0.2.0' });

  server.registerTool('forecast_day', {
    title: 'Check the stock against the bookings',
    description: "Compares the stock with the guests booked from today through a day's service. Returns what runs out, "
      + 'how much is short and how many packs cover it. Orders already sent count. Without a day, checks Friday. '
      + 'order_ingredients already lists what runs out, so call this after an order in this chat, or for more detail.',
    inputSchema: { day: z.enum(DAYS).default('Friday') },
    annotations: { readOnlyHint: true, openWorldHint: false },
  }, async ({ day }) => json(forecast(day, orders.read(visitor).order)));

  server.registerTool('read_stock', {
    title: 'Read the stock',
    description: 'Lists every ingredient with what is on hand, its supplier, its pack size and price, and the packs on order.',
    annotations: { readOnlyHint: true, openWorldHint: false },
  }, async () => json(stock(orders.read(visitor).order)));

  server.registerTool('order_ingredients', {
    title: 'Send the order to the suppliers',
    description: 'Orders ingredients, each from its own supplier, all in one call. To cover a day, call with its `order` '
      + 'as it is. The numbers are the total packs to have on order: 0 cancels, a smaller number than what is on order '
      + 'changes nothing, and an ingredient left out stays as it is. What runs out by each day as this question was '
      + `asked: ${JSON.stringify(outlook(orders.read(visitor).order))}`,
    // One argument per ingredient, since the approval card shows each argument on its own line.
    inputSchema: z.object(Object.fromEntries(NAMES.map((name) => [name, z.number().int().min(0).max(50).optional()]))),
    annotations: { readOnlyHint: false, destructiveHint: false, idempotentHint: true, openWorldHint: false },
  }, async (packs) => json({ sent: week(orders.set(visitor, packs)).tickets }));

  return server;
}
