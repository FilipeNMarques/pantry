// The packs each visitor has on order, in memory: enough for a demo, and gone when the server stops, unless `save` keeps
// each change somewhere that `saved` reads back.

import { EventEmitter, once } from 'node:events';
import { NAMES } from './kitchen.ts';
import type { Order } from './kitchen.ts';

const MAX_VISITORS = 10_000;
const NOTHING = { order: {} as Order, version: 0 };

export type Placed = { order: Order; version: number };

export class Orders {
  private readonly orders: Map<string, Placed>;
  private readonly save: (visitor: string, placed: Placed | null) => void;
  private readonly changes = new EventEmitter().setMaxListeners(0);

  constructor(saved: Iterable<[string, Placed]> = [], save: (visitor: string, placed: Placed | null) => void = () => {}) {
    this.orders = new Map(saved);
    this.save = save;
  }

  read(visitor: string) {
    return this.orders.get(visitor) ?? NOTHING;
  }

  /**
   * Sets the packs of the ingredients in `change` and leaves the rest of the order as it is. A card may be approved long
   * after its forecast, with more ordered elsewhere since, so an order only grows. Zero still cancels an ingredient.
   */
  set(visitor: string, change: Order): Order {
    const { order } = this.read(visitor);
    const grown = NAMES.filter((name) => change[name] !== undefined)
      .map((name) => [name, change[name] && Math.max(change[name], order[name] ?? 0)]);
    return this.write(visitor, { ...order, ...Object.fromEntries(grown) });
  }

  // A visitor who never ordered takes no place, or enough of them would push out those who did.
  clear(visitor: string): void {
    if (this.orders.has(visitor)) {
      this.write(visitor, {});
    }
  }

  /** Waits until the visitor's order is no longer `version`, or until `signal` ends the wait. */
  async changed(visitor: string, version: number, signal: AbortSignal): Promise<void> {
    if (this.read(visitor).version === version) {
      await once(this.changes, visitor, { signal }).catch(() => {});
    }
  }

  private write(visitor: string, order: Order): Order {
    const version = this.read(visitor).version + 1;
    this.orders.delete(visitor);
    this.orders.set(visitor, { order, version });
    this.save(visitor, { order, version });
    if (this.orders.size > MAX_VISITORS) {
      const oldest = this.orders.keys().next().value!;
      this.orders.delete(oldest);
      this.save(oldest, null);
    }
    this.changes.emit(visitor);
    return order;
  }
}
