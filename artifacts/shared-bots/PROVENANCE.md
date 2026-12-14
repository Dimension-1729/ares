# Shared bot UI proof provenance

These are **fixture UI/layout captures**, not live gateway inference, store assets or deployment receipts.

- Renderer: real `NgChatView`, inline child transcript/input components and `NgSharedBotSetup`.
- Harness: `test/shared_chat_bridge_ui_test.dart` with actual Dart clients against the strict loopback gateway and the separately captured native bridge-v1 response fixture.
- Native response source: isolated Hermes core `e71e564eb4db842e6bd6555649115b3cea978be8`; see `test/fixtures/shared_chat_bridge_wire_v1.json` and `tool/capture_shared_bridge_wire.py`.
- Font loaders: bundled Geist, GeistMono, Cinzel, MaterialIcons; harness aliases Geist for Material/system fallback families. No Ahem/block-font substitutions or synthetic UI replacement.
- Both images: 430×1100 pixels, ratio 1.
- `setup.png`: actual disabled describe → explicit target/consent/settings action → authenticated read-back → shared mode enabled. Applied consent remains checked and the enabled-state primary action says Save. Update/restart was not executed.
- `shared-reply.png`: separately rendered selected-model and Operations fixture replies, real captured source-snapshot receipt (3 stored rows, approximately 395 estimated tokens, 2 attachments), real action chips. The document chip is exercised through authorised byte retrieval and SHA-256 validation in the widget test.
- The fixture does not advertise Kanban and has no measured generation throughput; its unrelated unavailable notice and unknown tok/s remain visible rather than invented data.
- Review: full-image visual inspection confirmed readable fonts, separate replies, source receipt and file chips. Earlier review removed the harness debug banner, supplied the normal host header callback and clarified consent/Save state. No production header was mocked or changed for these captures.

SHA-256:

```text
474d4df2f0e184abe8d580249af6773c277b9086173479d28019dd5816f24f5f  setup.png
022af0d3f55e1bd3e444d5bef6ca31729323a94908e375be37dafb76c6131d54  shared-reply.png
```
