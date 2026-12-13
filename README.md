# OtterEmbedded

Offline prediction of human chess moves on Apple platforms. Development package;
no released version yet. Otter predicts likely human moves, not engine evaluations.

Run `Scripts/download-model.sh` on the development Mac. It downloads and verifies
the official FP16 Otter model under `Resources/Models`. Weights are not tracked
or fetched at runtime. See [provenance](Docs/Provenance.md) for source identities.
