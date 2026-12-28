<div align="center">

# 🔥 EmberQuest

### A 90s-style top-down adventure for 1–4 players — one shared campaign, one hero's toolkit, divided among friends.

**Save the baby dragon. Then find out who took it.**

![The village clearing](docs/images/overworld.jpg)

</div>

---

## The quest

A baby dragon is caged deep in the cliff dungeon. Getting it out is the easy
part — and the tutorial. The moment you free it, something much bigger comes
through the wall, takes the baby, and flies east. The elder sends you to
**Cinderville**, where the only person who saw where it went is the homeless
man by the fountain. Nobody in town believes him. You should.

## How it plays

- **One toolkit, split by party size.** Solo, you carry everything. Bring
  friends and the bow, bombs, hookshot, and lantern divide among you — every
  puzzle becomes a conversation. Swap tools at shrines.
- **Death costs embers.** Fall in the dungeon and you stay a ghost until your
  party spends the embers you've collected together to bring you back. Every
  purchase in town is embers you can't spend on a revive.
- **Nothing is infinite.** Arrows and bombs run out. Boomerangs break.
  Swords dull, shields crack, lantern oil burns down in the dark. As quests
  grow, regrouping in town becomes part of the game.
- **A living town.** Weapon shop, food stalls, armory, inn — plus guards,
  sparring fighters, kids chasing each other around the fountain, a bard, a
  priest, and a dog you can pet.
- **Quests are plugins.** Each quest is a self-contained folder — maps,
  enemies, dialogue, objectives. Drop one in, it plays. Write your own.

![Cinderville](docs/images/cinderville.jpg)

![The dragon's cage](docs/images/dungeon.jpg)

## Play it

Built with **Godot 4 + GDScript**. Online co-op over ENet, with a dedicated
server mode.

```bash
# host a game (quest 01)
godot --path . -- --host

# join a friend
godot --path . -- --join <host-address>

# dedicated server
godot --path . -- --server
```

Exports for Linux, Linux server, and Windows are configured in
`export_presets.cfg`. See `docs/RUNBOOK.md` for the full operations guide and
`docs/TOOLCHAIN.md` for building and testing.

## Project layout

| folder | what's inside |
|---|---|
| `quests/` | quest plugins — `01-save-the-baby-dragon`, `02-follow-the-dragon` |
| `src/` | game code: core, entities, net, quest system, UI, world |
| `assets/` | shipped art and audio |
| `packs/` | source asset packs with integration notes |
| `docs/` | design, status, runbook, toolchain |
| `tests/` | gdUnit4 test suites |

Development status and milestone history live in
[`docs/STATUS.md`](docs/STATUS.md).

## License

MIT — see [`LICENSE`](LICENSE). Art provenance in
[`CREDITS.md`](CREDITS.md).
