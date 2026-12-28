<img src="ios/Pantry/Assets.xcassets/AppIcon.appiconset/mac-256.png" width="96" alt="">

# Pantry

**The restaurant stock app that answers "What runs out on Friday?", and then orders it.**

A native app for iPhone and Mac. Its assistant checks the stock against the bookings, prepares the order and waits for one
tap. It runs on the AI account you already have, through [AI Connect](https://github.com/tensorpass/aiconnect), so an answer
costs Pantry's maker **$0**.

**[Read the documentation](https://filipenmarques.github.io/pantry/documentation/pantry/)** · [See what is native](#native-piece-by-piece) · [Run it](#run-it)

![On a Mac, Friday is three ingredients short. On an iPhone, one approved order later, Friday is covered](docs/pantry.png)

## From short to covered

<p align="center">
  <a href="https://filipenmarques.github.io/pantry/pantry.mp4"><img src="docs/pantry.gif" width="320" alt="On an iPhone, Friday is three ingredients short. The question opens in Safari, AI Wallet is unlocked, Grok asks to approve one order, and back in Pantry the tickets print and Friday is covered"></a>
</p>

<p align="center"><b><a href="https://filipenmarques.github.io/pantry/pantry.mp4">Watch the video</a></b>, 54 seconds, with Saturday's order too. The picture above is sped up.</p>

![Four screens on an iPhone. Saturday is short of four ingredients. The chat opens in Safari with the question ready. Grok asks to approve one order. Back in Pantry, Saturday is covered, and a notice says the order was placed with your own AI](docs/iphone.png)

A real iPhone, with a real Grok account answering through AI Wallet. The restaurant is made up, and no supplier receives its
orders. The site's address and the password are blurred.

## At home on a Mac

![Pantry on a Mac: Friday is covered, with the stock, the order tickets and the assistant side by side](docs/mac-covered.png)

| The order waits beside the stock | In the dark |
| :---: | :---: |
| <img src="docs/mac-approve.png" width="410" alt="The assistant asks to approve an order, beside the stock that is short"> | <img src="docs/mac-dark.png" width="410" alt="Pantry on a Mac in dark mode"> |

The same views, with room for the assistant. The menu bar counts what is short, <kbd>⌘J</kbd> opens the assistant, and
<kbd>⌘1</kbd> to <kbd>⌘4</kbd> pick the day. The chat inside the app answers here with a scripted stand-in. A real Grok
account orders through Chrome.

## Native, piece by piece

One SwiftUI code base for iPhone and Mac, in Swift 6, with no third-party package. The chat is the one web page in it, since
AI Connect is made for websites. Everything around it is native:

| Piece | How it is done |
| --- | --- |
| **State** | Model-View with Observation. [`Kitchen`](ios/Pantry/Models/Kitchen.swift) and [`HandOver`](ios/Pantry/Models/HandOver.swift) are `@Observable`, and no screen has a view model |
| **Live data** | [One async loop](ios/Pantry/Models/Kitchen.swift) waits on the server for each change. Coming back to the app cancels the wait and reads at once |
| **Outside services** | Strategies behind protocols: [`Assistant`](ios/Pantry/Services/Assistant.swift), [`KitchenService`](ios/Pantry/Services/KitchenService.swift), [`SignInPresenter`](ios/Pantry/Services/AIConnect/SignInPresenter.swift), [`LinkOpener`](ios/Pantry/Services/AIConnect/LinkOpener.swift) |
| **Web content** | [SwiftUI's own `WebView` and `WebPage`](ios/Pantry/Services/AIConnect/AIConnectAssistant.swift). The app decides each navigation, and reloads the page if its process ends |
| **Sign in** | [`ASWebAuthenticationSession`](ios/Pantry/Services/AIConnect/SignInSheet.swift) behind an `async` function. The app never holds a credential |
| **Motion** | [Day tabs](ios/Pantry/Views/ServiceHeader.swift) slide like one sheet of paper, amounts roll, and [order tickets](ios/Pantry/Views/TicketRail.swift) print with a spring, on a torn edge drawn as a `Shape` |
| **Touch** | An approved order, a new day and each notice have their own haptic |
| **Accessibility** | Dynamic Type changes the layout, not only the size. VoiceOver labels, spoken notices and Reduce Motion |
| **Layout** | [One screen](ios/Pantry/Views/KitchenView.swift) for a phone, a phone on its side and a wide window, in light and dark |
| **iPhone** | The assistant is a sheet that steps down as an order lands, so the stock rises behind it |
| **Mac** | An inspector, a [menu bar item](ios/Pantry/Mac/MenuBarView.swift) and [menu commands with shortcuts](ios/Pantry/Mac/KitchenCommands.swift), in the App Sandbox |
| **Tests** | [33 in Swift Testing](ios/PantryTests), with a stand-in for each service |

## The documentation

[![The architecture page: each protocol, what it hides, what the app uses and what the tests use](docs/documentation.png)](https://filipenmarques.github.io/pantry/documentation/pantry/)

The app is documented in DocC, in Xcode and [on the web](https://filipenmarques.github.io/pantry/documentation/pantry/): the rules of the week, how a change reaches the screens, what
the manager is told, and each strategy with its stand-in. Every push that changes the app builds it again.

## How it works

![Pantry opens the browser with the question. AI Wallet answers with your own AI account. Once you approve, the order reaches the site through an MCP tool, the app receives the new week, and a link brings you back](docs/flow.svg)

## Two ways to ask

| | Where it runs | Whose AI |
| --- | --- | --- |
| **Ask My Own AI** | Safari on an iPhone, Chrome on a Mac | Your ChatGPT, Claude, Gemini or Grok, held by AI Wallet. [How the trip works](docs/sign-in.md#the-trip-to-your-own-ai) |
| **Free Answer** | A chat inside the app | TensorPass's, 3 answers in 24 hours. They may be used to train AI models, and the chat says so |

You can also sign in to an account inside the app. That path has tests, and is still to be completed on a real iPhone.

## The interesting parts

AI Connect is made for websites. Bringing it into a native app raised five questions:

| Question | Answer |
| --- | --- |
| No web view reaches AI Wallet. How does your own AI answer? | The question travels to the browser, the order is approved there, and a link that carries no data brings you back |
| How do you sign in, when Google refuses web views? | The provider opens in the system's sheet, and the app carries the answer back to the chat. [The full path](docs/sign-in.md) |
| How does the app learn what the AI changed? | It waits on the server for the next change, so every open device follows |
| What if the AI, or the network, repeats an order? | The tool takes the total to have on order, not an amount to add. Twice is the same as once |
| What if Safari puts AI Wallet to sleep in the middle of an answer? | The page asks the wallet for its status every 5 seconds, and says so if it goes silent. It is new, and not yet tested with a long answer |

## How it is built

| Folder | What it holds |
| --- | --- |
| `ios/` | The app, for iOS 26 and macOS 26. `PantryApp` chooses each service, and the complex files open with [DocC](https://filipenmarques.github.io/pantry/documentation/pantry/) |
| `web/` | The chat's page, its three MCP tools and the stock the app draws |

To swap the AI, add one type that conforms to `Assistant`. Everything about AI Connect is in `Services/AIConnect`, and
`AIConnectOutcome.swift` lists every success, warning and error.

## Run it

Node.js 22.18 or later, and Xcode 26 or later.

```bash
cd web && npm install && npm start      # http://localhost:7107
open ios/Pantry.xcodeproj               # Run on My Mac or a simulator
```

A [site key](https://github.com/tensorpass/aiconnect#the-site-key) adds the free answers and the TensorPass account:
`TENSORPASS_SITE_KEY=tpk_... npm start`. A real iPhone needs the site [over HTTPS](docs/hosting.md): set its address as
`SITE_URL` in the build settings.

```bash
cd web && npm test && npm run test:e2e   # the second needs Google Chrome
xcodebuild test -project ios/Pantry.xcodeproj -scheme Pantry -destination 'platform=macOS'
```

---

By [Filipe Marques](https://github.com/FilipeNMarques).

Apache License 2.0. AI Connect, AI Wallet and TensorPass are names of their owner. This project is not affiliated.
