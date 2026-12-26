# AI art pipeline (Retro Diffusion v2)

Concept-alignment art generation for EmberQuest. Tools:

- `tools/ai_art.py` — stdlib(+Pillow) client: job catalogue runner, free price
  checks, cost estimates, idempotent submissions, polling, base64/URL image
  extraction, palette quantisation, grid slicing, contact sheets, offline
  selftest (runs inside `tools/run_tests.sh`).
- `tools/art_jobs.json` — the prompt catalogue (13 jobs for the overworld
  concept-alignment pass, ~$2.40 at RD Core prices).
- `art_src/` — `palette.png` (32-colour project palette sent as
  `input_palette`) and `refs/{overworld,dungeon}.png` (the two concept mockups,
  512px RGB PNGs sent as `reference_images`).
- `art_out/` — git-ignored raw outputs (`<job>/raw_*.png`), quantised copies
  (`*_q.png`), `cells/` from sliced sheets, `meta.json`.

## Key

Stored outside the repo in `~/.config/emberquest/rd_key` (chmod 600), or
`RETRO_DIFFUSION_API_KEY` in the environment. Never commit it. Create keys at
retrodiffusion.ai → Developer Tools (`rdpk-…`). Balance is prepaid: the API
does **not** use the website's free daily generations — top up a balance (or a
plan) before running jobs.

## Commands

```bash
python3 tools/ai_art.py sources            # rebuild palette.png + refs/*.png
python3 tools/ai_art.py list               # jobs, sizes, est. cost
python3 tools/ai_art.py credits            # account balance
python3 tools/ai_art.py check all          # free check_cost dry run
python3 tools/ai_art.py run all --yes      # generate (prints estimate first)
python3 tools/ai_art.py run hero_sheet dragon --yes
python3 tools/ai_art.py sheet              # art_out/_contact_sheet.png for review
python3 tools/ai_art.py selftest           # offline pipeline test
```

## Job fields

`id, prompt, style, width, height, num_images, seed?, refs[] (art_src/refs
names), palette? (default true → input_palette), remove_bg?, tile? ("x"|"y"|
"xy" → tile_x/tile_y), input?+"strength?" (img2img, e.g. rd_pro__pixelate /
rd_pro__edit), atlas? (include_downloadable_data), slice? {cols, rows},
quantize? (default true when palette is on)`.

Prompts describe the subject and composition only — never write "pixel art"
(Retro Diffusion prompts are captions for its styles; the style does the
pixel work).

Styles used: `rd_core__default` ($0.10/img), `rd_core__spritesheet`,
`rd_core__inventory_items` (item atlases), `rd_tile__tileset` ($0.10/run,
seamless connected tiles). References: overworld + dungeon mockups; palette:
`art_src/palette.png`.

## Findings from the first generation round (2026-12)

- `rd_tile__tileset`: `width`/`height` is the **tile size** (16–32 px), not the
  sheet size — 128×128 is rejected with `invalid_style_dimensions`. Output is a
  128×160 wang sheet (dirt+grass pairs / block walls + flagstones + ember
  cracks).
- `rd_core__spritesheet`: minimum size 128×128 (`?tab=tab:image` via
  `GET /v2/styles/selector` lists per-style limits). It does **not** reliably
  follow a requested cell grid (hero came back 5×5; enemies 3×3 with loose
  spacing) and returns a cream backdrop unless `remove_bg` is set.
  `rd_pro__spritesheet` (128×128, $0.18/img) obeyed a strict 4×4 hero grid
  with transparent background.
- `key_bg: true` (job flag) flood-fills an opaque flat backdrop to transparent
  when a sheet comes back on cream; `autoslice: {min_px}` crops loose sprites
  from atlases into `sprites/`. Elder, dragon, cottage, cliff entrance, trees,
  bridge, prop atlas and HUD icon atlas all came back clean in round 1.
- Failed tasks keep their idempotency key server-side: retries must use a
  fresh key (pipeline appends `_r<n>` derived from recorded failures).

## Workflow after a run

1. `python3 tools/ai_art.py sheet` → look at `art_out/_contact_sheet.png`.
2. Pick the best raw/cell per slot; copy it into `assets/…` at the exact
   sheet geometry the code expects (hero 4×4 32px cells, enemies 64×32 2-frame,
   64×32 two-frame props, tileset 256×32 → edit `core.json` if the layout
   changes, etc.).
3. `tools/run_tests.sh` (test_art_assets enforces sizes) and
   `tools/shoot_maps.gd` to re-shoot maps for comparison with the mockup.
4. Iterate: tweak prompts/seeds in `tools/art_jobs.json`, or use
   `rd_pro__edit` / `rd_pro__pixelate` jobs on a chosen image.

## Install pass — what round 1 became (2026-12-25)

Chosen: hero_sheet raw_0 (RD Pro 4×4 grid; rows already down/left/right/up,
col 3 sword swings) → `hero.png` + hue-recoloured `hero_0..3.png` (tunic+cap
hue → green/red/blue/purple, skin/boots untouched). Enemy crops e00+e02
(slime), e03+e04 (skeleton), e06+e07 (pig) fitted bottom-aligned into 64×32
two-frame sheets (skeleton 43px → scaled 0.70). HUD atlas raw_1: heart c01 →
`heart_s0..3` (+ `heart_full`), empty c02 → `heart_empty*`, icons c00 bombs,
c03 split → bow (top) + lantern (bottom), c04 boomerang, c05 hookshot, c07
hammer, c08 key, c09 gem, c12 flame, c11 coin. Props atlas raw_1 → fence(c01),
signpost(c03), fence_b(c04), stump(c05), boulder(c06), flowers(c08), bench(c09).
Singles: tree_pine raw_0, tree_round raw_0, cottage raw_0, cliff_entrance raw_0,
bridge raw_0 → `bridge_wood.png`, elder raw_0 → `world/npc.png`, dragon raw_0 →
32×32 quest sprite. Tileset crops: grass ow(2,1) [g=1.00 seam 0], dirt ow(0,0),
dungeon floor dg(3,1) [low ember speckle], wall dg(0,0), brick dg(3,0); water
and stone_floor stayed procedural. Tiles were picked by script stats (colour
fraction + self-seam diff) after two bad picks (ow(1,3) grass had a dirt edge;
dg(0,4) floor had a 10 % ember speckle that gridded visibly in-game).

Round 2 — water tile + bush (2026-12-25, $0.52):

- `water_tile` (rd_tile__single_tile, 32×32 ×3, tile xy, $0.18): **failed** —
  none of the three read as water (one noisy gravel-blue, two grass-like
  noise). Don't use `rd_tile__single_tile` at 32 px with tile flags for
  surfaces; the tiling flags seem to produce noise instead of a subject.
- `water_tileset` (rd_tile__tileset, 32×32, $0.10): **success** — a full pond
  wang sheet (water interior, grass interior, shoreline ring, lily-pad tiles).
  Interior tile c2r1 (blue 96 %, seam 129, sparse pale ripples) → core.png
  tile 3. c0r3 / c0r4 tile with a visible repeated speckle / pad grid. The
  sheet's shore tiles are kept for a future dual-grid pond.
- `bush` (rd_tile__tile_object, 32×32 ×4, remove_bg + key_bg, $0.24): four
  leafy bushes; raw_1 had an unkeyed white crescent at the base, raw_2
  installed → `assets/sprites/world/bush.png` (32×32 — the bush node draws the
  whole texture, no frame grid).
- HUD: quest tracker height now `8 + n*16.2` css px (font 8 lines are ~16 px
  apart), width estimate 4.6 px/char; earlier panels clipped the last lines.

Everything in the shipped set is now AI except `stone_floor` (unused) and
the small world items the atlases didn't cover (gate, plates, crystals,
projectiles).

## Round 3 — explosion VFX (2026-12-25, $0.07)

- `explosion_vfx` (rd_animation__vfx, 48×48, frames_duration 8, remove_bg,
  $0.07): the API returns a 16-frame GIF fireball loop (200 ms/frame, RGBA).
  Frames 0–7 read as flash → fireball, so those eight became
  `assets/sprites/fx/explosion_0..7.png`; the engine plays them at 20 fps with
  a slight grow and a fade on the last three frames (20 fps on purpose — the
  GIF's 200 ms/frame looks like slow motion in game).
- `rd_animation__vfx` is 24–96 px, batch 1; `rd_animation__*` costs $0.07/img
  (ai_art.py est_cost fixed to match; it previously fell back to $0.10).
- The GIF is the easiest output to slice: `PIL.ImageSequence.Iterator` gives
  each frame as RGBA; `return_spritesheet` would have needed layout guessing.

## Concept-alignment jobs in the catalogue

hero_sheet (4×4 spritesheet, sliced), enemies_sheet (2×3 slime/skeleton/pig,
sliced), tileset_overworld + tileset_dungeon (rd_tile__tileset), props_overworld
(inventory atlas: trees, fence, signpost, stump, boulder, flowers, bench),
tree_pine, tree_round, cottage, cliff_entrance, bridge, elder, dragon,
hud_icons (atlas: hearts, bow, bomb, hookshot, boomerang, lantern, hammer, key,
gem, coin, flame).

## Round 4 — HUD emblems (2026-12, $0.20)

- `hud_emblems` (rd_core__inventory_items, 256×256 ×2, remove_bg + key_bg +
  autoslice, $0.20): asked for six UI emblems (quest scroll with wax seal,
  shield with crossed swords, ember-eyed skull, flame, chest, gem) → 13 crops.
  Installed: raw_1_s00 → `hud_scroll.png` (scroll + quill), raw_1_s01 →
  `hud_party.png` (round shield + crossed swords), raw_1_s03 → `hud_skull.png`
  (skull with glowing ember eyes). The existing icon_gem / icon_flame stayed.
- Hand-pixelled (PIL, no AI): `check_off.png` / `check_on.png` (12×12 gold
  checkboxes) and `panel_tex.png` (32×32 tileable dark wood-plank texture used
  behind every HUD panel via TextureRect tiling).
