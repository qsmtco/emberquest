# Credits & licences

EmberQuest — a shared-campaign top-down adventure for 1–4 heroes.

| what | where | licence / terms |
| --- | --- | --- |
| Game code, quest scripts, tools (`src/`, `quests/`, `tools/`) | this repo | **MIT** — see `LICENSE` |
| Original art: hero sheets + recolours, enemies, tiles, decor set pieces, Elder + baby dragon, HUD icons, logo (`assets/`, `quests/*/sprites/`) | this repo | original project assets |
| Original audio: 26 SFX + 3 music loops (`assets/audio/`) | this repo | original project assets, produced by `tools/gen_audio.py` (pure-Python chiptune synth, no samples) |
| Quest content: "Save the Baby Dragon", "Demo: Clear the Clearing", dialogue, maps | `quests/` | original project content, MIT alongside the code |
| Engine | Godot Engine 4.8-stable (MIT), https://godotengine.org | MIT |
| Default UI font | Godot's built-in theme font (Open Sans SemiBold, SIL Open Font License 1.1) as shipped inside the engine | SIL OFL 1.1 |
| Test framework (dev only, not in exports) | gdUnit4 v6.2.3 (MIT), vendored in `addons/gdUnit4/` | MIT |
| Dev-time Python tooling | Pillow (HPND) for `tools/ai_art.py`, `tools/gen_placeholder_art.py` | HPND (dev only) |

## AI-generated art — provenance and terms

The shipped pixel art is **original work generated for this project** with the
[Retro Diffusion](https://retrodiffusion.ai) v2 API (Astropulse LLC), using the
project's own palette and two hand-made concept mockups as `input_palette` /
`reference_images` (see `docs/AI-ART.md`, `tools/art_jobs.json`). Outputs were
then sliced, palette-quantised, recoloured and composed into sprite sheets by
`tools/ai_art.py` and the install scripts. `tools/gen_placeholder_art.py` is the
fully procedural fallback that produced the first-pass art.

Per Retro Diffusion's Terms of Service (reviewed 2026-12):

- **§6 Outputs** — subject to compliance with the terms and full payment of
  applicable fees, the customer owns the outputs they generate, and Astropulse
  assigns any assignable rights in those specific outputs (excluding the models,
  weights, styles and software). Depending on jurisdiction AI-generated content
  may not be eligible for copyright; other users may generate identical or
  similar outputs; no warranty is given that an output is free of third-party
  claims.
- **§5 Building on Retro Diffusion** — you may build and commercialise apps and
  products that integrate Retro Diffusion through its approved access points
  (API/MCP/apps), provided the product adds substantial independent value and
  you don't resell the raw generations themselves. EmberQuest is a game built
  on top of generated assets, not a resale of generations.

No third-party sprites, tilesets, music or sound effects are bundled: every
sheet, icon, WAV and map in this repository was made for EmberQuest (the quest
maps come from `tools/gen_quest01_maps.py` and `tools/gen_dev_room.py`).

## Assets not generated here

None. If you add third-party assets later, list them in this file with their
licence and source.
