# ``OtterEmbedded``

Predict human-like moves in standard chess, entirely on the player's device.

## Overview

Use ``OtterEngine`` to predict a legal distribution for a game snapshot,
then choose the likeliest move or sample another plausible reply.
Otter is not a search engine. Its probabilities predict move choice, not
who is winning or how good a move is.

The runtime and vocabulary come through Swift Package Manager. A client app
supplies its own verified copy of the published FP16 network. The package
does not download files, require sign-in, or provide a board UI.

## Topics

### Getting started

- <doc:PlayAnOpening>
- <doc:ManageSessions>

### Build a request

- ``OtterRequest``
- ``OtterRating``
- ``OtterClock``

### Predict and select

- ``OtterEngine``
- ``OtterPrediction``
- ``OtterMove``
- ``OtterError``
