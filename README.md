# EmberQuest

A shared-campaign top-down adventure in the 90s style — overworld, dungeons,
item progression — built for **1–4 players online**. One hero's toolkit is
divided among the party; quests are self-contained plugin folders.

- Concept + mockups: `docs/concept/`
- Implementation plan (approved): `docs/IMPLEMENTATION-PLAN.md`
- Toolchain + commands: `docs/TOOLCHAIN.md`

## Status

| milestone | state |
|---|---|
| M0 toolchain + skeleton | done — Godot 4.8-stable, gdUnit4 6.2.3 vendored, boot scene, headless test gate |
| M1 online foundation + solo slice | next |
| M2 party / toolkit / revival | not started |
| M3 quest system + validator | not started |
| M4 quest 01 content | not started |
| M5 art + audio pass | not started |
| M6 online hardening | not started |
| M7 exports | not started |

## Quick start

```bash
tools/run_tests.sh      # headless gate: gdUnit4 suites + quest validator
godot --path .          # run the game (boot screen until M1)
```
