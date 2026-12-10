# References

Every source behind Leon's Academy's numbers, what we take from it, and how. Machine-readable copy with "last
checked" dates: [`sources.json`](sources.json). Recheck with `python tools/research_check.py` (see [`README.md`](README.md)).

**Default** means its numbers ship in the addon. **Cross-check** means we compare against it but don't copy its numbers.
**Live** means the addon reads it in game through a public API, without copying it.

## Simulation and game data (default)

| Source | What we take | How |
|---|---|---|
| [WoWSims Forever](https://github.com/wowsims/forever) (MIT), [site](https://www.wowsims.com/forever/) | Item database; rating constants (`sim/core/base_stats_auto_gen.go`); shipped stat weights (`ui/specs/<class>/<spec>/presets.ts`); weights we sim with its Stat Weights tool for specs it ships none for | Default |
| WoWSims Forever evidence notes (`docs/evidence/`) | How Forever differs from Classic, measured from logs: Stamina 15 health from 2026-12-01 (EV-0245), Spirit regen (EV-0253), expertise rating (EV-0074) | Default (facts) |
| [Wowhead Forever](https://www.wowhead.com/forever/) loot data | Drop chances and kill counts (`tools/drops.json`) | Default, credited |

## Game API

| Source | What we take |
|---|---|
| [warcraft.wiki.gg](https://warcraft.wiki.gg/wiki/API_GetCombatRatingBonus) API pages with "Forever 1.60.1" rows | Which calls exist on the Forever client and what they return |
| The live client (`/blw check`) | The final word on every conversion: see [`docs/STATS.md`](../STATS.md) |

## Weight sources (cross-check)

| Source | What it is | Licence | How we use it |
|---|---|---|---|
| [Geared Forever](https://www.curseforge.com/projects/1741641) (fistedwaffles05) | Hand-built weights for every spec, checked against guides; leveling curves | GPL-3.0 | Cross-check. Its expertise is per 0.25% point |
| [OneForAll](https://www.curseforge.com/wow/addons/oneforall) | Carries Geared Forever's numbers; pre-raid BiS lists | GPL-3.0 | Cross-check (`--compare --addons` reads your installed copy); BiS ranks **live** in tooltips through `OneForAll_API.GetBisRank` |
| [timesaver.gg](https://timesaver.gg/guides/wow-forever/paladin/protection/stats) Upgrade Finder | Rounded weights per spec (Protection, Retribution, Holy dated 2026-12-01) | Proprietary | Cross-check |
| [SimGear Forever](https://www.curseforge.com/projects/1754471) | MythicSim weights at 60, hand-tuned below | MIT code, GPL data | Cross-check (not read yet) |
| [Pawn Companion](https://www.curseforge.com/projects/1792442) | Pawn scales from GearQuest Forever, incl. Shockadin | MIT wrapper, upstream unknown | Players can paste its strings into Import |
| [StatPriority](https://www.curseforge.com/wow/addons/statpriority) / [ElliotWood/Forever](https://github.com/ElliotWood/Forever) | Weights from a WoWSims-classic fork ("rough", per its own README) | MIT | Cross-check |

## BiS and leveling tools (reference)

| Source | What it is | Licence | How we use it |
|---|---|---|---|
| [Forever Leveling BiS](https://www.curseforge.com/wow/addons/forever-leveling-bis) (Timearc) | Best gear per slot while leveling, from a leveling model; weights editable, not published; no public API | All rights reserved | Reference only |
| [GearQuest Forever](https://www.curseforge.com/wow/addons/gearquest-forever) | Best upgrade per slot, levels 1-60 | — | Reference (source of Pawn Companion's scales) |
| [BISGuide Forever](https://www.curseforge.com/wow/addons/bisguide-forever) | Level 60 BiS and pre-BiS, 28 specs | — | Reference |
| [AtlasLoot Classic Forever](https://www.curseforge.com/wow/addons/atlasloot-forever) | Loot tables and BiS lists, threat vs mitigation notes for tanks | — | Reference |

## Guides (priorities and caps, no numbers we use)

| Source | Notes |
|---|---|
| [ConquestCapped Protection](https://conquestcapped.com/guides/wow-forever/wow-forever-protection-paladin-stat-priority/), [Retribution](https://conquestcapped.com/guides/wow-forever/wow-forever-retribution-paladin-stat-priority/), [Holy](https://conquestcapped.com/guides/wow-forever/wow-forever-holy-paladin-stat-priority/), [Shockadin](https://conquestcapped.com/guides/wow-forever/shockadin-paladin-stat-priority/) | Caps (8% hit, 6.5%/14% expertise, 440, 102.4%); the only Shockadin priority found |
| [method.gg Protection](https://www.method.gg/wow-forever/class-guides/protection-paladin/bis-gear-and-stats), [Retribution](https://www.method.gg/wow-forever/class-guides/retribution-paladin/bis-gear-and-stats), [Holy](https://www.method.gg/wow-forever/class-guides/holy-paladin/bis-gear-and-stats) | Priorities; 60 Intellect per 1% spell crit |
| [Icy Veins Forever](https://www.icy-veins.com/wow-forever/) | Priorities; class deep dives (Mage, Shaman reworks) |
| [method.gg Dungeon tier sets](https://www.method.gg/wow-forever/dungeon-tier-sets-and-full-tier-dungeon-set-quest-chain-guide-in-wow-forever) (Jurdi, 2026-12-07) | Tier 0.5 pieces per class and spec, the four-part upgrade chain. Facts in our words in `tools/dungeon_sets.json`; see [`dungeon-sets.md`](dungeon-sets.md) |
| [Warcraft Tavern stats](https://www.warcrafttavern.com/forever/guides/stats/) | Attack power per Strength/Agility by class; hit caps (it says 9% melee / 16% spell) |
| [Mobalytics Forever](https://mobalytics.gg/wow-forever/) | Beta-era guides; mostly outdated |

## Blizzard

| Source | Notes |
|---|---|
| [Forever hotfixes thread](https://us.forums.blizzard.com/en/wow/t/2403040) | Dec 4/7 class tuning: Righteous Fury 33% to 80% threat, Holy Shield and Seal of Fury changes, Improved Righteous Fury 4/8/12% |
| BlizzCon Forever itemization deep dive (via [method.gg](https://www.method.gg/wow-classic/itemization-updates-in-world-of-warcraft-forever-expertise-spell-damage-more)) | Hit and crit shared by melee, ranged and spells; expertise on gear |
