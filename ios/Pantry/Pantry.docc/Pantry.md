# ``Pantry``

A restaurant's stock on an iPhone and a Mac, with an AI assistant that prepares the orders and waits for one approval.

## Overview

@Image(source: "pantry", alt: "On a Mac, Friday is three ingredients short. On an iPhone, one approved order later, Friday is covered.")

The manager asks what runs out on Friday. The assistant checks the stock against the bookings, prepares the order and
waits for an approval. Once the manager approves, the order goes to the suppliers, and every open screen shows it.

Pantry is one SwiftUI code base for iOS 26 and macOS 26, in Swift 6, with no third-party package.

### One app, two devices

The same views fit a phone, a phone on its side and a wide window, in light and dark.

@TabNavigator {
    @Tab("iPhone") {
        @Image(source: "iphone", alt: "Four iPhone screens. Saturday is short of four ingredients. The question opens in Safari, ready to send. The AI asks to approve one order. Back in Pantry, Saturday is covered, and a notice says the order was placed with your own AI.") {
            From short to covered: the question leaves, the manager approves once, and the stock counts the order.
        }
    }

    @Tab("Mac") {
        @Row {
            @Column {
                @Image(source: "mac-approve", alt: "The assistant asks to approve an order, beside the stock that is short.") {
                    The order waits beside the stock that is short.
                }
            }

            @Column {
                @Image(source: "mac-covered", alt: "Friday is covered, with the stock, the order tickets and the assistant side by side.") {
                    One approval later, the tickets print and Friday is covered.
                }
            }
        }

        The menu bar counts what is short, Command-J opens the assistant, and Command-1 to Command-4 pick the day.
    }
}

### The rules of the week

``Week`` holds the days ahead: who is booked, what is in stock and what is on order. Each ingredient has a
``Week/Level`` for each ``Weekday``. A level adds up the need of every service from today through that day, and counts an
order from the day it arrives. A level below zero is a shortage: the ingredient runs out by that day.

> Important: The assistant never adds to an order. Its tool sets the total to have on order, so an order sent twice is
> the same as one order sent once.

### How a change reaches the screens

The chat never talks to the app. Once the manager approves, the assistant changes the order on the restaurant's server,
and the app learns of it from there:

1. ``Kitchen/follow()`` asks the ``KitchenService`` for the week after the version on screen.
2. The server answers as soon as the order changes, or after a while with the same version, and the kitchen asks again.
3. ``Kitchen`` publishes the new week, and counts an order that grew in `ordersLanded`.
4. The views read the kitchen through Observation, so the stock, the tickets and the menu bar move at once.

A phone in the background stops waiting. ``Kitchen/catchUp()`` reads the week as soon as the app comes back.

### What the manager is told

Each event reaches the manager as a ``Notice``, in a banner that VoiceOver reads aloud:

| Kind | Meaning | How long it stays |
| --- | --- | --- |
| Success | Something worked, such as an order placed with the manager's own AI | 4 seconds |
| Warning | The app goes on with less, such as the last stock seen while the server is out of reach | 6 seconds, or less if the cause ends first |
| Error | Something did not work, and the banner says what to do next | Until it is dismissed |

A single failed request says nothing, since a network that has just come back may fail once. The second one in a row
becomes a warning, and the last week stays on screen.

### The architecture

Pantry is Model-View with Observation. ``Kitchen`` and ``HandOver`` are `@Observable`, the views read them from the
environment, and no screen has a view model.

Every outside service is a strategy behind a protocol, chosen in one place, ``PantryApp``:

| Protocol | What it hides | In the app | In the tests |
| --- | --- | --- | --- |
| ``KitchenService`` | The restaurant's server | ``KitchenAPI`` | A stand-in for each case: an order, a failure, a sleep |
| ``Assistant`` | The AI the manager talks to | ``AIConnectAssistant`` | The same type, with spies for the two below |
| ``SignInPresenter`` | The system's sign in sheet | ``SignInSheet`` | A spy that answers as the provider would |
| ``LinkOpener`` | Safari and the apps that claim a link | ``SystemLinkOpener`` | A spy that records each link it opens |

> Tip: To swap the AI, add one type that conforms to ``Assistant``, in a folder of its own, and choose it in
> ``PantryApp``. No screen changes.

### Asking the manager's own AI

Some AI accounts answer only outside the app. ``Assistant`` lists them as each ``WayOutside``, the best one first.
``HandOver`` takes the manager there with the kitchen's own question, and back again:

@Image(source: "flow", alt: "Pantry opens the browser with the question. The manager's own AI account answers. Once the manager approves, the order reaches the site through an MCP tool, the app receives the new week, and a link brings the manager back.")

1. ``HandOver/take(_:)`` explains the way the first time, and only then.
2. ``HandOver/proceed()`` opens it with the question. Words the manager typed never leave by this path.
3. ``HandOver/comeBack()`` tells the manager once, and only if an order landed while they were away.

> Important: The way back is a link that carries no data, and anyone can open it. It only brings the app to the front.
> What was ordered always comes from the server.

> Warning: Signing in to an account inside the app has tests, and is still to be completed on a real iPhone.

## Topics

### Business rules

- ``Week``
- ``Week/Level``
- ``Weekday``
- ``Kitchen``
- ``Notice``

### The trip to the manager's own AI

- ``HandOver``
- ``WayOutside``

### Strategies for outside services

- ``PantryApp``
- ``KitchenService``
- ``KitchenAPI``
- ``Assistant``

### The assistant through AI Connect

- ``AIConnectAssistant``
- ``AIConnectOutcome``
- ``AIConnectAccount``
- ``SignInRequest``
- ``SignInPresenter``
- ``SignInSheet``
- ``Destination``
- ``LinkOpener``
- ``SystemLinkOpener``

### Screens

- ``ContentView``
- ``KitchenView``
- ``ServiceHeader``
- ``StockList``
- ``TicketRail``
- ``AssistantBar``
- ``AssistantView``
- ``HandOverSheet``
- ``NoticeBanner``

### On a Mac

- ``KitchenCommands``
- ``MenuBarView``
