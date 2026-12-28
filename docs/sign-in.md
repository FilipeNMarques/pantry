# Signing in to an AI account from a web view

AI Connect opens the sign in with `window.open('')`, then sends that window to the provider. Where a browser gives no
window back, the page goes to the provider itself. In a web view:

- SwiftUI's `WebView` never gives a window back: its `WebPage` has no way to answer one, where `WKWebView` has
  `WKUIDelegate`. So Pantry relies on AI Connect's path for a blocked popup.
- Google [refuses its sign in in any web view](https://developers.googleblog.com/2021/06/upcoming-security-changes-to-googles-oauth-2.0-authorization-endpoint.html),
  so a visitor whose OpenRouter account uses Google stays stuck even when the window opens.

## The approach

The provider's page never loads in the web view. The app shows it in the system's sign in sheet and brings the answer
back to AI Connect's own return page.

```mermaid
sequenceDiagram
    participant Page as Page (AI Connect)
    participant App
    participant Sheet as Sign in sheet
    Page->>Page: window.open('') gives null
    Page->>App: goes to the provider's address, which the app stops
    App->>Sheet: ASWebAuthenticationSession
    Sheet->>Sheet: the visitor signs in, back to /aiconnect/callback
    Sheet-->>App: aiconnecthost://signed-in?code&state
    App->>Page: loads /aiconnect/callback?code&state
    Page->>Page: finishSignIn(), then back to the chat
```

The page keeps the PKCE verifier and trades the code, so the app never holds a credential. The one addition to the site
is in [`callback.html`](../web/public/callback.html): when `finishSignIn()` finds no sign in waiting, the page passes the
answer to the app's scheme. The cost of this path is that the chat reloads once, at the end of a sign in.

A production app with an associated domain can use `ASWebAuthenticationSession.Callback.https` and drop that addition.

## Which account answers, and where

| Account | Inside Pantry | Outside |
| --- | --- | --- |
| None: free answers | Yes, with a site key | Yes |
| TensorPass | Yes, with a site key | Yes |
| OpenRouter | Yes | Yes |
| ChatGPT, Claude, Gemini, Grok | No. AI Wallet holds them, and no web view inside an app reaches it | In a browser with AI Wallet, or in the TensorPass app on an iPhone |

Whether a plan may be used this way is for its provider's terms to say.

With a site key, the chat answers before any sign in: [3 free answers in 24 hours](https://tensorpass.app/blog/announcements/products/free-answers)
for each visitor. They go to models that may train on them, so the chat says so. The restaurant is made up. A real back
office should turn them off, with `free-answers="false"` on the chat.

## The trip to your own AI

**Ask My Own AI** is on the question bar, under the chat and in the header's menu, and on a Mac also in the Kitchen menu. The first time, Pantry says what
will open and why.

```mermaid
sequenceDiagram
    participant App as Pantry
    participant Browser as Safari or Chrome, with AI Wallet
    participant Site
    App->>Browser: the chat's address, its visitor, the question in the fragment
    Browser->>Browser: the manager connects their AI and sends the question
    Browser->>Site: order_ingredients, once approved
    Site-->>App: the week, with the order
    Browser->>App: Back to Pantry
    App->>App: "Order placed with your own AI"
```

- **The question** is one Pantry wrote itself, never what the manager typed. It rides in `#aiconnect-draft=`, the fragment
  AI Connect uses, which a browser keeps from the server. AI Connect 0.1.27 reads it in Safari on an iPhone. On a computer it
  does not, so the page makes it the suggestion, one click away, and takes only Pantry's own two questions.
- **TensorPass's browser** is the second way on an iPhone. It goes without the question: a phone without that app would send
  the link to a server.
- **On a day that is covered**, the question is about the first day that is short, so the trip is worth an order.
- **Back to Pantry** shows as soon as an order lands, or once an answer ended with none, also when it failed. It shows only
  on a page Pantry opened, and never in Pantry's own web view. Its link carries nothing. Any page can open it, so all it
  does is bring Pantry to the front.
- **One trip to the model.** A plan's model may think for half a minute at a time. AI Connect reads the tools again at every
  question, so the description of `order_ingredients` holds what runs out at that moment with the whole order that covers
  each day, and the model answers and orders at once. The last sentence, after the approval, is a second trip that AI
  Connect always makes.
- **Awake on an iPhone.** Safari may end an extension that hears nothing for a while, also in the middle of an answer. While
  one runs, the page asks AI Wallet for its status every 5 seconds. When the wallet does not answer within 4 seconds, a
  line says how to wake it.

| What happens | Who says it | What the manager reads | Next step |
| --- | --- | --- | --- |
| No AI Wallet in the browser | The page | AI Connect's own offer | Add it, or sign in on the page |
| The site is declined, or the wallet closed | The page | AI Connect's words for each | Connect again |
| The wallet is locked, or has no account | The page | AI Connect's words for each | Try again |
| The plan reached its limit, or no internet | The page | AI Connect's words for each | Try again |
| The browser ends the wallet halfway | The page | AI Connect's words, and No order was sent | Try again, or Back to Pantry |
| The order is declined, or none was needed | The page | No order was sent | Back to Pantry, or ask again |
| An order arrived | Pantry | Order placed with your own AI | None |
| Back with no order | Nobody | Nothing | None |
| The browser did not open | Pantry | "Safari did not open" | The other way in the same menu |

Pantry cannot tell whether AI Wallet is installed. Only a page can.

## AI Wallet, beside the sign in

The chat also offers AI Wallet. On an iPhone it opens this same address in Safari or in the AI Wallet app. The address
names the app's visitor, so an order approved there lands in Pantry too. On a Mac the chat offers to install the wallet's
browser extension, which no web view can reach. AI Connect 0.1.27 has no setting that leaves that offer out, so the page
hides it with a style of its own inside the Mac app. Pantry's menu opens a browser that takes the extension: the default
one if it does, or else the first of Chrome, Edge, Brave, Opera and Firefox on this Mac.
