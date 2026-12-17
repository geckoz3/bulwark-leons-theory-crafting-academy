# Glossary

| Term | Meaning |
|---|---|
| **Leon's Academy** | The public name of the project and the addon's window title, in a script font (Great Vibes) over "Bulwark - Theory Crafting" (`NS.BRAND`). |
| **Bulwark** | The code name: addon folder, `BulwarkDB`. The command is `/lab` (`/blw` still works). |
| **Plan** | The gear set the player is working towards (shown on Character as Theory), one item per slot (`DB.plan`): always the picked spec's gear; the other specs' gear waits in `DB.specGear`. |
| **Gear set** | One of the game's Equipment Manager sets (character screen, Equipment tab), read live (`NS.Live.gearSets()`). Not an item set (tier set). |
| **Equipped** | What's equipped right now, read live from the game (Character's Equipped view, once called Wearing). |
| **Spec** | Your talent tree: the one with the most points in the picked spec (Auto) or the one you picked (`NS.spec()`, `/lab spec`). Decides which goals show and the stat sheet's role. With no points, your stance and gear pick it (`NS.guessRole`). `key` is the tree (`holy`), `id` adds the class (`priest_holy`). |
| **Goal** | What the optimiser gears for, per class and spec (`W.specKey()`, the spec's `id`: `paladin_protection`): Paladin Protection EHP, Threat, Dungeon, Avoid; Retribution DPS, Holy Shock; Holy Healing, Shockadin; one or more for every other spec (WoWSims Forever's shipped weights, or Mage and Warlock weights we simmed with it); Custom (440 Defense) for every spec (`tools/goals.json`). |
| **Theory** | Character's view of your plan (once called Plan): the gear in `DB.plan` on the doll. **Equip theory** puts it on from your bags. |
| **Sim** | Character's toggle (`NS.sim`, `cfg.simOn`): your theory follows a sim and the Character stat strip shows its gain or loss against what you wear, counting the picked spec's talents (`NS.statMult(ranks)`). While Sim is on, the stat sheet's headline tiles and Attributes show the sim'd numbers with their change (2.9.21); its other tabs stay live. **Best** fills every slot with the goal's BiS and follows the goal; a **custom sim** (`DB.sims`) keeps the items you picked and can be renamed. Farm follows the sim. |
| **BiS list** | Your goal's best item per slot (Character, Top 15 / BiS list): the selected slot, or every slot when none is selected. **Top 15** is the 15 best per slot (the same ranks Gear Hunter uses), in sections by slot when none is selected. |
| **WoWSims data** | The Tools page with every raw WoWSims number and the math from it to each goal's weights (`tools/sims_math.py`, `docs/research/wowsims-math.md`). |
| **SIMS tab** | The window-edge tab with the WoWSims Forever data behind the goals. |
| **Game spec** | Primary or Secondary: your two talent specs in the game, read from their configs (`NS.specList`, ids `g1`, `g2`). Read-only in Leon's Academy. |
| **Saved spec** | A spec planned on paper (`DB.specs`, ids `s1`...): its own talent ranks and its own gear. Replaces the old talent plan (`DB.talentPlan`, turned into a saved spec called My plan). |
| **Picked spec** | The spec chosen under Talents in the sidebar (`DB.cfg.specSel`, `NS.selectedSpec()`); defaults to your active game spec. Drives Spec, goals and Plan. |
| **Ready to swap** | A spec whose gear you own in full, whose talents fit the rules, and whose goal's key number holds with that gear (`NS.specReady`). |
| **Crit immune** | Defense high enough that a boss can't crit you: 440 vs a level 63 raid boss, 435 vs a level 62 dungeon boss. |
| **Dual wield** | A weapon in each hand (Warrior, Rogue, Hunter). Auto attacks miss 19% more: white hits cap at 27% vs a level 63 boss, specials at 8%. |
| **Avoid** | Miss + dodge + parry: swings that do nothing. "With block" adds block chance, shown apart because a block still lands. |
| **Caps (weights)** | Hit counts to 8% (16% spell; ranged goals read ranged hit), `hi2` from 8% to 27% for dual-wield goals, expertise to 6.5% (`ex2` to 14%), Defense to the crit-immune target (`dfx` after). |
| **Expertise units** | Percent (10 rating = 1%, as items show it), rating, or points (1 point = 0.25% = 2.5 rating). |
| **Uncrushable** | Miss + dodge + parry + block at 102.4% or more vs a level 63 boss: no crushing blows. |
| **EHP** | Effective health: health divided by the share of a physical hit that gets through armor. |
| **Live numbers** | Values read from the game's API at the moment (`Live.lua`), never estimated from item data. |
| **Secret value** | A number or aura the game hides from addons in combat. Bulwark shows its last reading. |
| **Stat sheet** | The tabbed panel (Overview, Defense, Offense, Healing, Gear, Talents) of live numbers; pops out of the window and docks beside the character screen. |
| **Burst (HPS, DPS)** | Healing or spell damage per second over your first 10 seconds, every cooldown used, mana not counted (stat sheet). |
| **Sustained (HPS, DPS)** | The same over a 1, 3 or 5 minute fight, keeping to what your mana and regen can pay for. |
| **Top, Crit top** | A spell's or swing's biggest roll without a crit, and with one (150% spells and heals, 200% melee and ranged). |
| **Show as** | The stat sheet's role (Auto, Tank, DPS, Healer): picks its three headline tiles. DPS shows melee, ranged or caster (`NS.sheetDpsKind`). Only the roles your class plays show (`NS.canPlay`). |
| **Weights** | Points per stat for a goal (`NS.W`): per 1% for hit, crit, expertise, dodge, parry and block, per point otherwise. Defaults from `goals.json`. Built-in goals are locked (2.9.96, `W.locked`); **your own sets** (Copy, New weights, Import: `DB.goalCopies`, `W.isOwn`) keep their numbers in `DB.weights`. A New weights set is `blank`: its defaults are empty. |
| **Weights string** | `LeonsAcademy:1:<goal>:<name>:st=1,hi=12,...`, what Export gives and Import takes (stat weights addon strings too). |
| **Dungeons page** | Every dungeon and raid with its bosses' loot (`Bulwark_Data.dungeons`), marked BiS, ranked, Plan and Have. |
| **Best run** | The dungeon (or wing) with the most expected wanted drops per clear. |
| **Self-check** | `/lab selftest`: the addon's own checks run in the game (`SelfCheck.lua`); pass, warn, fail or skip, saved to `BulwarkCheckDB` for `tools/read_selfcheck.py`. |
| **Accuracy check** | `/blw check`: the game's own item stats against Bulwark's database, for what you wear. |
| **Theme** | The window's accent colour and tint: a class colour or a Forever theme. |
