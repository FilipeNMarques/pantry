# Hosting the site

`npm start` is enough on a Mac. A phone needs the site over HTTPS, and a TensorPass site key needs an address that stays.

[`web/cloudflare/worker.ts`](../web/cloudflare/worker.ts) runs the same server on Cloudflare. One Durable Object holds it,
because the request that waits for an order must share memory with the one that places it.

| | Cloudflare Workers, free | Render, free |
| --- | --- | --- |
| Awake | Always | Sleeps after [15 minutes](https://render.com/docs/free), then takes about a minute |
| Orders | Kept | Lost when it sleeps |
| Daily limits | [100,000 requests, 13,000 GB-s](https://developers.cloudflare.com/durable-objects/platform/pricing), or about 29 hours of one object | None. 750 hours a month |
| Code | `worker.ts` and `wrangler.jsonc` | None |

```sh
cd web
npm run start:cloudflare             # The same runtime, on this computer
npx wrangler login                   # Once, in the browser
npm run deploy                       # Prints the address
npx wrangler secret put TENSORPASS_SITE_KEY
```

The free plan's daily limits belong to the whole Cloudflare account. An open app asks about 3,500 times a day, so a few
phones fit beside other sites. A link that spreads could use up the day for all of them.

Then set `SITE_URL` in Xcode to that address. `npx wrangler delete` takes the site down.
