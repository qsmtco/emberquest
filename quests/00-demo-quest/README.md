# 00-demo-quest — the M3 reference demo

Temporary scaffolding quest that proves the pipeline end to end (the real
quest 01 arrives in M4). It runs on a copy of the sandbox clearing:

1. `slay-slimes` — `enemy_defeated` counter (`core:slime`, count 3)
2. `open-gate`   — `switch_activated` tag `gate-a` (stand on the plate)
3. `blessing`    — `flag` `gate-opened`, set by `quest.gd` when `open-gate`
   completes (`ctx.set_flag`)

Reward: +25 party points. `quest.gd` only uses `ctx` (`ctx.say`,
`ctx.set_flag`) — the linter in `QuestValidator` enforces that.
