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

## Story beat + villagers (Jason, 2026-12-27)
See PROMPT.md "Story beat — the big dragon" and "Villagers" for full spec. Summary: quest 01 is the tutorial; after freeing the baby dragon a big dragon (big-dragon.png) smashes in, takes it, flies east; elder sends party east to Cinderville; traveling merchant by the fountain saw it fly to the mountains and starts quest 02 stub (objective "Follow the dragon"). Six wandering villagers (farmer, woman with basket, kid, old woman, guard, merchant) walk plaza/paths, E to talk, flavour lines hint shops/durability/armory/food/inn, never block doors/paths.
Expanded cast (Jason 2026-12-27): 14 NPCs — added 2 fighters training by armory, homeless man by fountain (saw the big dragon, nobody believes him; he is now the quest 02 giver, merchant corroborates), bard, hunter, priest/healer, second kid (kids chase), dog (pettable). Bustling behavior in PROMPT.md.
