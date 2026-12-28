# EmberQuest props pack

Agent: read this whole file and implement it. Assets are in this zip.

Replace the placeholder prop art (grey blocks / icons) with these painted sprites. The clearing shrine is the worst offender — fix that first.

## Assets (transparent PNGs, trimmed)
- `shrine.png` — stone flame shrine (clearing `shrine-ow`, cage-room `shrine-d6`, any shrine)
- `chest.png` — treasure chest (`d1-chest`)
- `signpost.png`, `bush.png` (`bush-1..4`), `boulder.png`
- `crystal-switch.png` — bow crystal (`d2-crystal`, `d4-crystal`, `d5-crystal`)
- `gate.png` — iron gate (`d1-gate`, `d2-gate`, `d4-gate`, `d5-gate`); hide/slide when opened, collision toggles with it
- `cracked-wall.png` — `d3-wall`; removed permanently when bombed
- `pot.png`, `barrel.png` — dungeon dressing, breakable if pots already break
- `torch.png` — wall torch, dungeon walls
- `hookshot-post.png` — `d4-hook` latch post on the pit-room north ledge
- `cage.png` — `dragon-cage` (baby dragon sprite inside; bent/open state after freeing if easy)
- `market-stall.png`, `fountain.png` — Cinderville plaza dressing if the painted ones need sprites over them
- `campfire.png` — rest/save points, village, camps
- `props-sheet.png` — full 4x4 sheet if you prefer slicing it yourself

## Rules
- Sprites only: do not change quest flow, object names/tags, positions, or mechanics. `world.chests["d1-chest"]`, gates, crystals, `world.cracked["d3-wall"]`, `world.crystals["d4-hook"]`, `world.cages["dragon-cage"]`, shrines, bushes — all names and tests stay exactly as they are.
- Y-sort by base/feet line so heroes walk behind tall props (bush, boulder, stall, fountain, gate, cage) and in front when below them.
- Collision at the base footprint only (bottom ~1/3), not the full sprite rectangle. Heroes must be able to walk up to interact range of chest/shrine/cage/signpost.
- Scale against hero height and door width: chest/shrine/crystal about waist-to-chest height on a hero, gate fills the doorway, cage big enough to hold the baby dragon sprite, bush about hero height. Report the scale factor you used; keep it consistent across props.
- Clean any magenta fringe on edges; nearest-neighbor scaling, no blur.
- Gate/cracked-wall/cage state changes keep working exactly as before (unlock spends key, bomb destroys wall, E opens cage).

## Acceptance
- Screenshot: clearing with painted shrine, signpost, bushes — no grey placeholder blocks anywhere.
- Screenshots: dungeon entry (chest + gate), bow room (crystal + gate), bombwall room (cracked wall), pit room (hookshot post), cage room (cage + shrine).
- Walk behind and in front of a bush/shrine to prove Y-sort; bump collision at bases.
- Existing quest walkthrough and tests pass unchanged.

## State variants (swap sprite on state change)
- `chest-open.png` — swap `chest.png` -> `chest-open.png` when the chest is looted (e.g. `d1-chest` after E gives the key); stays open permanently, no re-loot.
- `gate-open.png` — swap `gate.png` -> `gate-open.png` when a gate unlocks/opens (`d1-gate`, `d2-gate`, `d4-gate`, `d5-gate`); collision off while open, doorway walkable. If a gate can close again, swap back and restore collision.
- `crystal-lit.png` — swap `crystal-switch.png` -> `crystal-lit.png` when the crystal is shot/activated (`d2-crystal`, `d4-crystal`, `d5-crystal`, hook latch if it uses the crystal art); lit = switch already triggered, stays lit.
- `cracked-wall-broken.png` — swap `cracked-wall.png` -> `cracked-wall-broken.png` (rubble) when bombed (`d3-wall`); collision off / walkable through the rubble, permanent.
- `cage-open.png` — swap `cage.png` -> `cage-open.png` when E opens `dragon-cage`; baby dragon steps out, cage stays open/empty (and bent/smashed after the big-dragon cutscene if that background swap is in).
- `pot-broken.png` — swap `pot.png` -> `pot-broken.png` when a pot breaks; drop loot/embers at break moment, shards non-blocking, respawn only if pots already respawn.
- `shrine-unlit.png` / `shrine.png` — shrine lit (`shrine.png`, flame) when active/available as save/tool-swap point; `shrine-unlit.png` before activation or after use if shrines are one-use. Pick one rule and keep it consistent (`shrine-ow`, `shrine-d6`).
- `door-open.png` — open-door sprite for building/dungeon doors that have a visible door leaf; swap on open, collision/transition behavior unchanged.
- General: state swaps are visual only — same object names/tags/positions/mechanics/tests. Persist swapped state in save data the same way the underlying state already persists (looted chest, open gate, lit crystal, broken wall, open cage must still look that way after reload/re-entering the room).
- `props-variants-sheet.png` — full keyed 4x2 variant sheet if you prefer slicing it yourself.
