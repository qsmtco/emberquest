# EmberQuest — Cinderville village, shops, embers, durability

Agent: read this whole file and implement it. Assets are in this zip.

## Prompt

Add the painted village and shops in emberquest-village.zip. Read SHOPS.md first; it is the design.

Village: new map east of clearing; walk right off clearing path -> village west entrance; walk west -> back to clearing. Whole-party transitions, existing door system/cooldown. village.png 1600x960 background, sprites Y-sort, collision from village-map.json/village-overlay.jpg aligned and verified with debug screenshot. West entrance walkable; block other edge paths.

Interiors (1600x960 each): inn.png (NW red-roof), weapon-shop.png (NE blue-awning), armory.png (SW forge), food-shop.png (market stall counter, press E). Building door enters interior, south interior door exits. Keeper sprite sheets keeper-weapon/food/blacksmith/inn.png: transparent 1024x1024 4x4, rows down/up/left/right. Place keeper behind counter, idle/walk in place.

Economy: shops spend existing shared embers. No separate currency. Embers also pay for revival, so shop UI must show embers balance and warn if a purchase would drop below revive cost. Items/prices exactly as SHOPS.md: arrows/bombs, sword tiers, bread/stew/feast healing, armor tiers, shield, inn rest heal+save. Interact E opens shop UI, buy deducts embers, consumables to shared stock, upgrades party-wide. Shops optional; do not gate quest 01 or change quest flow/names/tests.

Acceptance: screenshots village + each interior with keeper; walk clearing->village->each interior->back; buy one item per shop and show embers deducted; heroes cannot walk through buildings/fountain/stalls/counters; existing quest/tests pass.

Realm name is Cinderville. Rename party points display to "embers" everywhere (same shared pool for shops and revival; internal variable names may stay). Weapons/ammo are no longer infinite: arrows and bombs are finite consumable counts shown in HUD, spent per use, refilled by shop purchases and drops; zero ammo cannot fire. Prevent quest soft-lock: at a bow/bomb gate with zero ammo and insufficient embers, grant a small emergency refill (elder or shopkeeper). Update tests/walkthrough for finite ammo and embers naming.

Durability: things break/get lost. Arrows/bombs consumable counts. Boomerang returns per throw, breaks after 30 throws (buy another, 25 embers, crack warning at 5 left). Sword durability per hit (100/200/400 by tier), broken sword becomes weak stick until armory repair/replace. Shield durability per block, armor durability per hit taken (less protection as it wears), hookshot 50 uses then chain breaks, lantern oil burns in dark areas. Armory repairs all (cost scales with missing durability) and sells boomerangs/arrows/bombs/oil/tiers. HUD shows ammo and low-durability warnings. Anti-softlock: quest-gate tool broken/empty + cannot pay = emergency refill/repair loan. Update tests.

## Design (SHOPS.md)

# EmberQuest village shops

## Mapping (village painting -> interior)
- Inn: NW red-roof building -> inn.png, innkeeper keeper-inn.png
- Weapon shop: NE blue-awning building -> weapon-shop.png, keeper-weapon.png
- Armory / blacksmith: SW forge building -> armory.png, keeper-blacksmith.png
- Food shop: market stalls by plaza (interact at stall counter) -> food-shop.png, keeper-food.png
- SE cottages: homes, decor/NPC flavor only for now.
Walk into a building door = enter interior (whole party, existing door system); south door inside = exit to village. Food stall: press E at counter to open food shop (interior shown as shop screen/backdrop).

## Currency: embers (Jason decided 2026-12-27)
Shops spend the existing shared party pool, displayed as "embers". Same pool pays for revival and shops; no second currency.
Tradeoff to keep in mind: embers also pay for reviving dead teammates, so every purchase is embers not available for a revive. That is the design tension — prices stay modest, and the shop UI should always show current embers and warn when a purchase would drop the party below revive cost.

## Items and prices (embers)
Weapon shop:
- Arrows x10 — 5
- Bombs x5 — 8
- Sword tier 2 (more damage) — 60
- Sword tier 3 — 150
Food shop:
- Bread (heal 1 heart, one hero) — 4
- Stew (heal 3 hearts, one hero) — 10
- Feast (heal whole party full) — 25
Armory:
- Leather armor (take 25% less damage) — 50
- Chain armor (take 50% less damage) — 120
- Shield upgrade (block knockback) — 40
Inn:
- Rest (heal whole party + save point) — 15

## Rules
- Interact E at keeper/counter opens shop UI: item list, price in embers, embers balance, buy/close. No haggling, no selling (v1).
- Consumables go to shared party stock; weapon/armor upgrades apply party-wide (tools already divide by player, upgrades should not create a rich/poor hero split).
- Shops are optional: nothing in quest 01 requires buying. Do not gate quest progress behind embers.
- Embers are earned as now (kills/secrets/quest). If playtesting shows embers too scarce for both revives and shops, raise coin drops before lowering prices.

## Realm and currency (Jason, 2026-12-27)
- Realm/village name: **Cinderville**.
- Party points are renamed **embers** (display name only; same shared pool, pays for shops and revival).
- Weapons/ammo are no longer infinite: arrows and bombs are finite consumable counts, refilled by buying at shops (and drops). HUD shows counts; at zero the tool cannot fire. Quest-critical safety: if party reaches a bow/bomb gate with zero ammo and not enough embers, elder/shop gives a small emergency refill so the quest cannot soft-lock.

## Durability (Jason, 2026-12-27)
Things break or get lost, like normal life. Buy/repair at armory/weapon shop.
- Arrows/bombs: consumable counts.
- Boomerang: returns each throw but wears out — 30 throws, then breaks/lost; buy another (25 embers). HUD shows remaining throws when near break / crack warning at 5.
- Sword: durability per swing hit (basic 100, tier2 200, tier3 400); at zero it breaks to a weak stick (still usable, low damage) until repaired/replaced at armory. Repair cost scales with missing durability.
- Shield: durability per blocked hit; breaks to no shield until repaired/replaced.
- Hookshot: 50 uses, then chain breaks; repair at armory. Emergency refill rule also covers hookshot at pit gate.
- Lantern: oil burns down in dark areas; buy oil refills. Emergency oil at dark gallery entrance if empty and broke.
- Armor: durability per hit taken; worn armor protects less, broken protects none; repair at armory.
Armory services: repair all, buy boomerangs/arrows/bombs/oil, sword/armor/shield tiers. Weapon shop: arrows/bombs/boomerangs/swords. Anti-softlock emergency refill/repair loan if quest gate tool is broken/empty and party cannot pay.

## Regroup loop (Jason, 2026-12-27)
As quests get bigger, finite ammo/durability/food make returning to Cinderville to regroup part of the game: repair at armory, restock arrows/bombs/boomerangs/oil, eat/rest at inn, spend embers, swap tools at shrine, then head back out. Tune quest length so a prepared party can finish, but a careless one feels the pull back to town.

## Village map

# EmberQuest village

Painted village east of clearing. Walk right off clearing path -> village west entrance. Painting 1600x960, plaza fountain, inn, shop, blacksmith, two cottages, market stalls, well. Collision approximate in village-map.json; align/verify.

## Story beat — the big dragon (Jason, 2026-12-27)
Quest 01 (save the baby dragon) is the tutorial: the team learns to work together and use their divided tools. It ends in the cage room. New post-completion sequence — quest 01 flow, objectives, names, and tests stay unchanged up to freeing the dragon; this plays after the victory/reward:
1. **Cutscene (cage room):** party frees the baby dragon, a beat of calm — then a BIG dragon (big-dragon.png, dark red, wings; scale it large, several heroes tall) smashes in through the cage-room wall/ceiling, grabs the baby dragon in its claws, and flies away east. Screen shake, rubble, heroes knocked back (no damage/death). No fight — the party cannot hurt it yet. Baby dragon sprite leaves with it.
2. **Elder:** party exits the dungeon back to the clearing; elder dialogue (new lines after dragon-freed flag) tells them the big dragon flew east and sends them to town — Cinderville, right/east off the clearing path.
3. **Town hook:** in Cinderville, the traveling merchant villager by the fountain (villager-merchant.png) saw the big dragon fly toward the mountains. Talking to him continues the baby-dragon quest: he starts **quest 02 stub** with objective "Follow the dragon" (marker/dialogue only for now; quest 02 content comes later as its own quest plugin folder). Until talked to, merchant has a quest marker; elder's dialogue points to "ask around town."
Acceptance: freeing dragon triggers cutscene once (not on re-entry), elder east-to-town dialogue, merchant starts quest 02 objective, quest 01 tests still pass.

## Villagers (Jason, 2026-12-27)
Cinderville is lived-in: NPC villagers walk around the plaza and paths.
Sheets (transparent 1024x1024, 4x4 grid, rows walk down/up/left/right, 4 frames/row — same slicing as cast/keepers):
- villager-farmer.png — straw hat, overalls, pitchfork
- villager-woman.png — teal dress, basket of apples
- villager-kid.png — small kid, orange tunic
- villager-old-woman.png — grey bun, shawl, cane
- villager-guard.png — helmet, blue tabard, spear/shield; patrols plaza
- villager-merchant.png — feathered hat, big backpack; quest-giver by the fountain (see story beat)
Behavior:
- Wander: pick a nearby point on plaza/paths, walk there (walk anim, Y-sort by feet), idle a few seconds, repeat. Stay out of buildings/fountain/stalls (respect village collision). Guard patrols a loop around the plaza instead of random wander; merchant stays by the fountain.
- Talk: press E near a villager — they stop, face the hero, show 1–2 short flavour lines; then resume wandering. Lines teach the town: farmer/woman hint shops and that things wear out (durability/repair), guard hints the armory, kid hints the food stalls, old woman hints resting at the inn. Write lines in plain, warm language; no quest gating behind villager talk except the merchant hook above.
- No blocking: villagers never block doors, paths, counters, or the village entrances — if a hero walks into one, the villager steps aside; heroes can always pass.
- Villagers are decorative/social only: no combat, no embers, no inventory.
Acceptance: screenshot of plaza with villagers mid-wander; talk to each villager (lines show); walk through plaza/doors without getting stuck on an NPC; merchant quest hook works.

## Expanded villager cast — bustling Cinderville (Jason, 2026-12-27)
Supersedes the six-villager list above: **14 NPCs** total, town feels alive. Extra sheets (same format):
- villager-fighter1.png — young fighter, leather armor, practice sword/shield
- villager-fighter2.png — woman fighter, braid, breastplate, sword/kite shield
- villager-homeless.png — ragged cloak, bundle on a stick, kind tired eyes
- villager-bard.png — feathered cap, patchwork coat, lute
- villager-hunter.png — hooded green cloak, bow/quiver, beard
- villager-priest.png — white/gold robes, crystal staff, herb satchel (healer)
- villager-kid2.png — girl kid, red pigtails, yellow dress
- villager-dog.png — brown dog, red bandana (four-legged walk rows)
Plus earlier: farmer, woman, kid, old woman, guard, merchant.
Placement/behavior:
- Fighters train near the armory: sparring pair facing each other, practice swings, occasional walk-around; talk lines hint durability/repair and sword tiers.
- Homeless man sits/stands by the fountain/alley edge; sympathetic, knows all the rumors. **Quest-giver change:** he is the one who saw the big dragon — nobody in town believes him. Elder sends party to town; homeless man tells them it flew toward the mountains and starts quest 02 stub objective "Follow the dragon" (merchant by the fountain corroborates the mountain direction if talked to after). Quest marker on homeless man once elder has sent them.
- Bard plays by the inn/fountain, small crowd spot; lines hint inn rest and town lore.
- Hunter near village edge/market stalls; hints arrows/bombs, monsters outside town.
- Priest/healer near plaza; offers small heal for embers (cheaper than inn, one hero) or free flavour blessing in v1 — agent picks, keep simple; hints food/healing.
- Two kids chase each other around the fountain/plaza at run speed, loop with pauses; kid lines hint food stalls.
- Dog wanders plaza, follows kids sometimes, sits by fountain; E = pet (heart emote), no dialogue.
- Bustle rules: NPCs gather at market stalls and fountain, pairs stand chatting (face each other, idle bob), others wander paths. Stagger speeds/idle times so movement never looks synchronized. Still: never block doors/paths/counters/entrances, step aside for heroes, E to talk (stop, face hero, 1–2 lines, resume).
Acceptance: plaza screenshot visibly bustling (10+ NPCs on screen over time); fighters sparring by armory; kids chasing; dog pettable; homeless-man quest hook starts quest 02; no NPC blocks a door.

## Cutscene: big dragon takes the baby (staging)
Assets: `big-dragon.png` (transparent 1024x1024, 4x4: down/up/left/right fly frames; clean any magenta fringe), `dungeon-cage-smashed.png` (1600x960 smashed cage room).
Scale dragon 3-4x hero height — big and scary, fills the north half of the room.
Sequence (triggers once, right after cage opens / quest 01 complete, no player control, no fight):
1. Baby dragon steps out; brief happy beat.
2. Rumble: screen shake builds, dust falls from ceiling, torches flicker, heroes look north.
3. CRASH: big dragon smashes through north wall — swap background to `dungeon-cage-smashed.png` on impact frame, rubble/smoke particle burst, big shake, heroes knocked back/south and down briefly.
4. Dragon lands/rears over cage dais, roars (smoke/ember breath particles, no damage), snatches baby dragon in one claw (baby sprite attached in claw, struggling).
5. Dragon turns, launches out through the hole east/north-east, smoke trail, wing gusts scatter dust; background stays smashed.
6. Silence. Heroes get up. Objective updates: "Go talk to the elder." Elder dialogue then sends party east to Cinderville; homeless man by fountain starts quest 02.
Acceptance: screenshot mid-crash (smashed bg + dragon + smoke), screenshot dragon holding baby, cutscene skippable after first view, triggers once only, quest/tests still pass.

Big dragon is just a monster: it does not talk, no dialogue. Roar only.
