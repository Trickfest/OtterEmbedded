# ``OtterEmbedded``

Predict human-like moves in standard chess, entirely on the player's device.

## Overview

Use ``OtterEngine`` to predict a legal distribution for a game snapshot,
then choose the likeliest move or sample another plausible reply.
Otter is not a search engine. Its probabilities predict move choice, not
who is winning or how good a move is.

Swift Package Manager supplies the runtime, vocabulary and FP16 network.
Start with ``OtterEngine/init()``. Inference never requires a network
connection, a sign-in or a separate download.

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
