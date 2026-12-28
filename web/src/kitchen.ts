// The restaurant: its stock, the guests booked for the days ahead, and what is left after each day. The week is a
// sample that never moves on, so a recording and a test see the same numbers on any date.

export const DAYS = ['Wednesday', 'Thursday', 'Friday', 'Saturday'] as const;
export type Day = (typeof DAYS)[number];

const GUESTS: Record<Day, number> = { Wednesday: 62, Thursday: 78, Friday: 134, Saturday: 142 };

interface Ingredient {
  unit: string;
  onHand: number;
  /** What a guest uses on average, across the whole menu. */
  perGuest: number;
  dish: string;
  supplier: string;
  /** Suppliers sell whole packs. */
  pack: number;
  packPrice: number;
}

const INGREDIENTS = {
  Salmon: { unit: 'kg', onHand: 9, perGuest: 0.05, dish: 'Grilled salmon', supplier: 'Harbor Fish', pack: 5, packPrice: 95 },
  Burrata: { unit: 'pcs', onHand: 64, perGuest: 0.35, dish: 'Burrata and tomato', supplier: 'Bianchi Dairy', pack: 12, packPrice: 54 },
  Basil: { unit: 'g', onHand: 1100, perGuest: 5.2, dish: 'Margherita', supplier: 'Green Valley', pack: 250, packPrice: 9 },
  Tomatoes: { unit: 'kg', onHand: 26, perGuest: 0.075, dish: 'Burrata and tomato', supplier: 'Green Valley', pack: 6, packPrice: 21 },
  Chicken: { unit: 'kg', onHand: 34, perGuest: 0.075, dish: 'Roast chicken', supplier: 'Oak Farm', pack: 5, packPrice: 40 },
  Mushrooms: { unit: 'kg', onHand: 15, perGuest: 0.03, dish: 'Mushroom risotto', supplier: 'Green Valley', pack: 3, packPrice: 24 },
  Rice: { unit: 'kg', onHand: 18, perGuest: 0.0225, dish: 'Mushroom risotto', supplier: 'Dry Goods Co', pack: 5, packPrice: 19 },
  Lemons: { unit: 'pcs', onHand: 160, perGuest: 0.22, dish: 'Grilled salmon', supplier: 'Green Valley', pack: 40, packPrice: 16 },
} satisfies Record<string, Ingredient>;

export type IngredientName = keyof typeof INGREDIENTS;
export const NAMES = Object.keys(INGREDIENTS) as [IngredientName, ...IngredientName[]];

/** The packs on order, one count per ingredient. */
export type Order = Partial<Record<IngredientName, number>>;

// An order sent today arrives before Thursday's service.
const ARRIVES = 1;

// Kilos keep one decimal. Grams and pieces are whole.
const round = (value: number, unit: string) => (unit === 'kg' ? Math.round(value * 10) / 10 : Math.round(value));

/** What a day's service needs since today, and what is left after it. Below zero, it runs out. */
export interface Level {
  day: Day;
  needed: number;
  left: number;
}

function levels(name: IngredientName, order: Order): Level[] {
  const { unit, onHand, perGuest, pack } = INGREDIENTS[name];
  let needed = 0;
  return DAYS.map((day, index) => {
    needed += GUESTS[day] * perGuest;
    const arrived = index >= ARRIVES ? (order[name] ?? 0) * pack : 0;
    return { day, needed: round(needed, unit), left: round(onHand + arrived - needed, unit) };
  });
}

function tickets(order: Order) {
  const suppliers = Map.groupBy(NAMES.filter((name) => order[name]), (name) => INGREDIENTS[name].supplier);
  return [...suppliers].map(([supplier, names]) => {
    const lines = names.map((name) => {
      const { unit, pack, packPrice } = INGREDIENTS[name];
      const packs = order[name]!;
      return { ingredient: name, quantity: packs * pack, unit, price: packs * packPrice };
    });
    return { supplier, arrives: DAYS[ARRIVES], lines, total: lines.reduce((sum, { price }) => sum + price, 0) };
  });
}

/** Everything the app draws. */
export function week(order: Order) {
  return {
    days: DAYS.map((name) => ({ name, guests: GUESTS[name] })),
    ingredients: NAMES.map((name) => {
      const { unit, onHand, dish, supplier } = INGREDIENTS[name];
      return { name, unit, onHand, dish, supplier, levels: levels(name, order) };
    }),
    tickets: tickets(order),
  };
}

/** What runs out by the end of a day's service, with the packs that cover it. */
export function forecast(day: Day, order: Order) {
  const index = DAYS.indexOf(day);
  return {
    today: DAYS[0],
    day,
    guests: GUESTS[day],
    runsOut: NAMES.flatMap((name) => {
      const { unit, dish, supplier, pack, packPrice } = INGREDIENTS[name];
      const { needed, left } = levels(name, order)[index];
      return left >= 0 ? [] : [{
        ingredient: name, dish, needed, short: -left, unit, supplier,
        packSize: pack, packPrice, packsToOrder: Math.ceil(-left / pack) + (order[name] ?? 0),
      }];
    }),
  };
}

/** What runs out by each day, and the whole order that covers it, so that a model has nothing left to work out. */
export function outlook(order: Order) {
  return Object.fromEntries(DAYS.map((day) => {
    const { runsOut } = forecast(day, order);
    return [day, runsOut.length === 0 ? 'covered' : {
      short: Object.fromEntries(runsOut.map(({ ingredient, short, unit }) => [ingredient, `${short} ${unit}`])),
      order: Object.fromEntries(runsOut.map(({ ingredient, packsToOrder }) => [ingredient, packsToOrder])),
    }];
  }));
}

export function stock(order: Order) {
  return NAMES.map((name) => {
    const { unit, onHand, dish, supplier, pack, packPrice } = INGREDIENTS[name];
    return { ingredient: name, onHand, unit, dish, supplier, packSize: pack, packPrice, packsOnOrder: order[name] ?? 0 };
  });
}
