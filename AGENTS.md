# Working on Leon's Academy (Bulwark)

Read `GLOSSARY.md` first: use its words in code, commits and conversation. Stat numbers and API calls: `../references/forever/STATS.md`.
Stat weight sources and research: `../references/forever/stat-weights.md`. Read those before searching or researching.
Those and the shared skills (`wow-forever-api`, `forever-stats`, `stat-weights`, `grill-me`) live in the workspace repo
one folder up (`D:\git`, see its `CLAUDE.md`); open sessions there. If a shared skill isn't loaded, read
`../.claude/skills/<name>/SKILL.md`.

## Layout and flow

- `tools/build_items.py` turns the WoWSims Forever database into `data/items.json` (every item, all levels and
  qualities) and `data/enchants.json` (every enchant). Items rankings leave out by default carry `nr` in Data.lua.
- `tools/build_spells.py` turns WoWSims Forever's copy of the game's spell files into `data/spells.json`, for the spells
  listed in `tools/spells.json` (the stat sheet's heals and damage spells).
- `tools/build_professions.py` turns wow-classic-items (npm package, MIT) and the WoWSims Forever database into
  `data/professions.json`: every profession, its recipes (product, skill, reagents, where it's learned), materials and
  what gathering brings in. `build_addon_data.py` writes it into `Data.lua` as `professions`. What a character knows
  comes from the game (Enchanting.lua, `NS.prof`), never from the data.
- `tools/build_sell_prices.py` turns wow-classic-items' data.json into `data/sellprices.json` (item id: vendor sell
  price in copper). `build_addon_data.py` writes it into `Data.lua` as `sell`, inside a function so its numbers don't
  count toward the main chunk's constant limit. The trackers use it only when the game gives no vendor price.
- `tools/build_skillups.py` turns a skill-level data file (see THIRD_PARTY.md) and `data/professions.json` into
  `data/skillups.json`: each recipe's yellow, green and grey skill and whether it's a cooldown craft, for the Skill-Up
  Helper. `build_addon_data.py` adds them to each recipe in `Data.lua` (`su`, `so`, `cd`).
- `tools/build_recipe_tools.py` writes `tools/recipe_tools.json` (the rods, hammer and spanner a recipe needs) and
  `tools/build_recipe_needs.py` writes `tools/recipe_needs.json` (what a recipe needs beyond the skill: a reputation,
  a specialization, a campsite station, sold for Merchant's Favor). Both are committed; `build_addon_data.py` adds them
  to each recipe in `Data.lua` (`tl`; `rep`, `spec`, `st`, `fav`). See THIRD_PARTY.md for where they come from.
- `tools/build_addon_data.py` turns `data/items.json` + `tools/goals.json` + `tools/classes.json` (+ `data/spells.json`) into `addon/Bulwark/Data.lua`.
  Never edit `Data.lua` by hand: change the tools and rebuild.
- `tools/trainers.json` is the Professions page's Trainers and Merchant's Favor data: ranks and their needs, Artisan
  trainers, the Merchant's Favor currency id and both camps (NPCs, rewards). `build_addon_data.py` writes it as
  `trainers`. Training prices and the camp's recipe lists are read from the game, not stored here. Sources and open
  questions: `docs/research/professions-trainers.md`.
- `tools/guides.json` is the Professions page's Guide tab (Herbalism, Mining, Skinning, Fishing, Cooking, Fishing and
  Cooking together, Lockpicking), facts in our own words. `build_addon_data.py` turns material names into item ids and
  writes `guides`; the tab is at the end of `Enchanting.lua` (`NS.prof.guide`). Sources: `docs/research/gathering-guides.md`.
- `tools/raids.json` is the Raids page: the three WoW: Forever raids, how each unlocks, bosses by wing and their loot by
  name (from raid logs), what isn't confirmed and the sources. `build_items.py` gives each named item its raid and boss
  as a drop source and the raid flag; `build_addon_data.py` writes it into `Data.lua` as `raids`. Sources and open
  questions: `docs/research/raids.md`. Update both when a source confirms something.
- `tools/vendors.json` is the Vendors page: Pix Xizzix's prices (by slot), the PvP quartermasters' Premier prices (blue
  set, Seals, weapons, accessories, by rank) and the battleground supply officers. `build_addon_data.py` matches items to
  vendors and writes `vendors` and `vendorInfo`; the page lives in `Raids.lua` (`NS.makeVendorsPage`, `NS.vendorsOf`).
  Sources and open questions: `docs/research/vendors.md`.
- `tools/classes.json` (from `tools/build_classes.py`, WoWSims Forever's class rules) says what each class can wear and wield.
  Items carry their class list (`c`), weapon type and hands (`wt`, `h`) and ranged type (`rt`); `NS.canUse` in `Core.lua`
  filters by your class and `build_addon_data.py`'s `can_use` mirrors it for the built ranks.
- `tools/sims_math.py` works out each goal's weights from the raw WoWSims data in `docs/research/snapshots/`;
  `build_addon_data.py` puts it in `Data.lua` (WoWSims data page) and writes `docs/research/wowsims-math.md`. Never edit that file by hand.
- `tools/build_dungeon_sets.py` turns `tools/dungeon_sets.json` + the WoWSims database into `addon/Bulwark/DungeonSetsData.lua`
  (the Tiered sets, Pre-Raid .5 and Dungeon sets pages, built by `DungeonSets.lua`). Never edit it by hand. Sources: `docs/research/dungeon-sets.md`.
- `tools/librams.json` is the Librams and Arcanums page (under Enchanting): arcanums, librams, turn-ins and where
  each part comes from, in our own words, plus `enchantFixes` that `build_addon_data.py` applies to the enchants
  (Protection's dodge, Rapidity's attack speed as `mhs`, the lesser arcanums' names). Written as `librams`.
- `tools/goals.json` defines the goals and their default weights (ranks in `Data.lua`). Change it, then rebuild `Data.lua`.
- Addon load order (TOC): `Data.lua`, `DungeonSetsData.lua`, `Live.lua`, `Core.lua`, `Talents.lua`, `Sheet.lua`,
  `GearSets.lua`, `Dungeons.lua`, `DungeonSets.lua`, `Raids.lua`, `ItemDB.lua`, `Enchanting.lua`, `UI.lua`, `Themes.lua`, `Extras.lua`,
  `Guide.lua`, `Integrations.lua`, `SelfCheck.lua`. Files share one namespace table (`NS`, the TOC's second vararg).
  `Core.lua` owns saved data, events, the weights engine (`NS.W`) and Sim (`NS.sim`); `Talents.lua` reads the talent
  tree and your spec (`NS.spec`) and builds the Talents page; `Sheet.lua` the stat sheet, Stat weights and WoWSims data;
  `GearSets.lua` Gear sets; `Dungeons.lua` Dungeons; `DungeonSets.lua` Tiered sets, Pre-Raid .5 and Dungeon sets;
  `Raids.lua` Raids; `ItemDB.lua` Item database; `Enchanting.lua` Enchanting; `Guide.lua` the feature guide
  (`NS.GUIDE`). All build from `UI.lua`'s toolkit (`NS.kit`); `UI.lua` builds the window once at login. Since 3.0 the
  kit is Soft Slate (`NS.skin`): `K.card` and `K.button` are rounded, `C.edge` is the neutral outline, `C.line` the
  theme's accent, `C.ink` the text on an accent fill.
## Rules that bite

- **Adding, removing or renaming a file, or changing the TOC's file list or settings, needs a full game restart.** That
  includes `Fonts/` (the title font, set through `NS.brandFont`; Inter, through `NS.skin.font`) and `Media/` (the
  rounded shapes, `NS.skin.shape`; rebuilt by `tools/build_media.py`). Editing existing files, and bumping `## Version`, need
  only `/reload` (the AddOns list shows the new number after the next start). Avoid restarts: put new code in an
  existing file unless a new one is really needed, and don't tell the player to restart for a version bump.
- **Read live numbers through `Live.lua`.** Forever uses `UnitDefenseSkill`, not `UnitDefense`, and
  `C_PaperDollInfo.GetArmorEffectiveness` for armor. Combat can hide values ("secret values"): every read goes through
  `Live.V`, which returns nil for a hidden value, and the last reading is kept.
- **Talent numbers come from the game** (`C_Traits` descriptions at your rank). Forever's numbers change with hotfixes.
- Lua 5.1 limits: 200 locals and 60 upvalues per function. `UI.lua` and `Core.lua` wrap their bodies in one function,
  so keep new state in tables, not new top-level locals.
- Never write to another addon's frames or saved data. Integrations use other addons' public APIs only.

## Shipping

Every change is a pull request with a detailed description, merged at once, then installed in the player's AddOns
folder: the `ship-addon` skill (`tools/ship.py pr` and `tools/ship.py install`). Never push to main directly.
The player's `D:\git\bulwark` follows main through the scheduled task "Leon's Academy git sync"
(`tools/windows/bulwark sync hidden.vbs` every 10 minutes), not through you. Its log is
`D:\git\local\bulwark\bulwark-sync.log`. `D:\git` is one folder per git project; `D:\git\local` is this PC only.
`D:\git` itself is the workspace repo (shared skills and references); addons sit beside `local`.
Pull request descriptions and changelog entries are written for the player: what changed in game, why, how to see it,
tests and open questions, in plain words. File and function names only in a bug fix's details. Each feature change
also updates its entry in the in-game feature guide (`NS.GUIDE` in `addon/Bulwark/Guide.lua`). The skill has the
headings and the changelog rules; each separate request gets its own branch, version and pull request.
Version numbers (the player's rule, from 2.10.0): MAJOR for something new, MINOR for new or updated features, PATCH for
minor fixes and bugs; doc-only pull requests don't bump. Details under **Version numbers** in the `ship-addon` skill.

## Feedback loop

1. `python tests/test_addon.py` and `python tests/test_selfcheck.py` after every addon change. Both must print `all passed`.
2. In game: the player runs `/lab selftest` and `/reload`; `python tools/read_selfcheck.py` on their PC prints what passed or broke.
   A new feature gets a check in `SelfCheck.lua`, guarded with `need()` so a build without it skips. Layout and overlap: ask for a screenshot.
