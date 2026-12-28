# ``Pantry``

A restaurant's stock on an iPhone and a Mac, with an AI assistant that prepares the orders.

## Overview

The manager asks what runs out on Friday. The assistant checks the stock against the bookings, prepares the order and
waits for an approval. Once the manager approves, the order goes to the suppliers and the native screens show it.

The app is Model-View with Observation: ``Kitchen`` is the model, and the views read it with no view model between
them. Every outside service is a strategy behind a protocol, chosen in one place, ``PantryApp``.

## Topics

### Business rules

- ``Week``
- ``Kitchen``
- ``Notice``

### Strategies for outside services

- ``Assistant``
- ``KitchenService``

### The assistant through AI Connect

- ``AIConnectAssistant``
- ``AIConnectOutcome``
- ``AIConnectAccount``
- ``SignInRequest``
- ``SignInPresenter``
- ``Destination``
- ``LinkOpener``
