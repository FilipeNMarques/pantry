// AI Wallet for the tests that hand the chat to a browser. It runs inside the page.

export interface Refusals {
  connect?: { code: string; status: number; reason?: string };
  chat?: { code: string; status: number };
  /** The model never ends its last sentence. */
  neverEnds?: boolean;
  /** The browser ends the wallet in the middle of an answer: of every one, or of the last sentence alone. */
  stops?: 'always' | 'after the order';
  /** The wallet hears nothing until someone opens it, which `isOpened` on the window stands for. */
  sleeps?: boolean;
}

/**
 * AI Wallet as the page sees it. Its model orders what the tools say is short on Friday, and looks it up first when they
 * do not say. `modelCalls` counts the trips to it, and `statusCalls` the times the page asked how the wallet is.
 */
export function standInWallet(refusals: Refusals): void {
  let connected = false;
  const link = () => (connected ? { connected, providerName: 'Grok', model: 'test' } : { connected });
  const refuse = (refusal?: object) => {
    if (refusal) {
      throw Object.assign(new Error('Refused'), refusal);
    }
  };
  const orderFrom = (tools: { name: string; description: string }[]) => {
    const said = tools.find(({ name }) => name === 'order_ingredients')?.description ?? '';
    const { order } = said.includes('{') ? JSON.parse(said.slice(said.indexOf('{'))).Friday : {};
    return order
      ? { name: 'order_ingredients', arguments: order }
      : { name: 'forecast_day', arguments: { day: 'Friday' } };
  };
  const page = Object.assign(window, { modelCalls: 0, statusCalls: 0, isOpened: false });
  const wallet = {
    isAIWallet: true,
    name: 'Stand-in',
    host: 'extension',
    onLink: () => () => {},
    async request(method: string, params: { messages: { role: string }[]; tools?: { name: string; description: string }[] }, onEvent: (event: object) => void, signal?: AbortSignal) {
      if (method === 'connect') {
        refuse(refusals.connect);
        connected = true;
      }
      page.statusCalls += method === 'status' ? 1 : 0;
      if (refusals.sleeps && !page.isOpened) {
        await new Promise(() => {});
      }
      if (method !== 'chat') {
        return link();
      }
      refuse(refusals.chat);
      page.modelCalls += 1;
      const isDone = params.messages.at(-1)?.role === 'tool';
      if (isDone && refusals.neverEnds) {
        await new Promise((_, stop) => signal?.addEventListener('abort', () => stop(signal.reason)));
      }
      const content = isDone ? 'All settled.' : 'Three things run out.';
      const toolCalls = isDone ? undefined : [{ id: `c${params.messages.length}`, ...orderFrom(params.tools ?? []) }];
      onEvent({ kind: 'start', providerName: 'Grok', model: 'test' });
      onEvent({ kind: 'text', delta: content });
      if (refusals.stops === 'always' || (isDone && refusals.stops)) {
        await new Promise((resolve) => setTimeout(resolve, 500));
        refuse({ code: 'wallet_stopped', status: 503, reason: 'interrupted' });
      }
      return { message: { role: 'assistant', content, toolCalls }, finishReason: toolCalls ? 'toolCalls' : 'stop', model: 'test' };
    },
  };
  Object.defineProperty(window, 'aiwallet', { value: Object.freeze(wallet) });
}
