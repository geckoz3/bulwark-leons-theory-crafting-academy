# Glossary

| Term | Meaning |
|---|---|
| **Leon's Academy** | The public name of the project and the addon's window title. |
| **Bulwark** | The code name: addon folder, `/blw`, `BulwarkDB`, the web planner's original name. |
| **Plan** | The gear set the player is working towards, one item per slot (`DB.plan` in the addon, `S.eq` on the page). |
| **Wearing** | What's equipped right now, read live from the game. |
| **Goal** | What the optimiser gears for: EHP, Threat, Aggressive Threat, Dungeon, Holy, Ret, Shockadin (`tools/goals.json`), plus Avoidance in the addon and Custom weights on the page. |
| **Crit immune** | Defense high enough that a boss can't crit you: 440 vs a level 63 raid boss, 435 vs a level 62 dungeon boss. |
| **Uncrushable** | Miss + dodge + parry + block at 102.4% or more vs a level 63 boss: no crushing blows. |
| **EHP** | Effective health: health divided by the share of a physical hit that gets through armor. |
| **Live numbers** | Values read from the game's API at the moment (`Live.lua`), never estimated from item data. |
| **Secret value** | A number or aura the game hides from addons in combat. Bulwark shows its last reading. |
| **Stat sheet** | The pop-out panel of every tank number, talents and procs; also docked beside the character screen. |
| **Best run** | The dungeon (or wing) with the most expected wanted drops per clear. |
| **Accuracy check** | `/blw check`: the game's own item stats against Bulwark's database, for what you wear. |
| **Theme** | The window's accent colour and tint: a class colour or a Forever theme. |
