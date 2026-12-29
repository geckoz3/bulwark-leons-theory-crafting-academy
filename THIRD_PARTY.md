# Third-party data and code

Leon's Academy is licensed under the GNU General Public License version 3 (`LICENSE`) since 2.9.92; it was MIT before.
Everything below is compatible with it.

- **WoWSims Forever** (https://github.com/wowsims/forever), MIT License: item, enchant and set data
  (`tools/build_items.py` reads its database), and the Retribution stat weights in `tools/goals.json` (UnsealedWrathEpWeights,
  converted from per rating point to per 1%), its copy of the game's spell files (`sim/core/spelldata/spells_auto_gen.go`:
  spell amounts, coefficients, ticks and mana, read by `tools/build_spells.py` into `data/spells.json`), and the raw sim
  numbers on the WoWSims data page and in `docs/research/wowsims-math.md`. Its attack table and crit rules are the source
  of the stat sheet's glancing, crit suppression and spell miss numbers. Copyright (c) 2022 wowsims team; full notice in
  `docs/research/snapshots/WOWSIMS-LICENSE.txt`.
- **wow-classic-items** (https://github.com/Nakroma/wow-classic-items), MIT License: recipes, their reagents and
  where each is learned, read by `tools/build_professions.py` into `data/professions.json` (the Professions page);
  and what items sell to a vendor for, read by `tools/build_sell_prices.py` into `data/sellprices.json` (the gold
  and dungeon trackers' fallback vendor prices).
  Copyright (c) 2019 Nakroma; full notice in `docs/research/snapshots/WOW-CLASSIC-ITEMS-LICENSE.txt`.
- **Skill-up colours** for the Skill-Up Helper (the skill where each recipe turns yellow, green and grey): the game's own
  SkillLineAbility table for Classic Era 1.15.8 (build 65300), plus item-keyed numbers originally from Wowhead for the few
  recipes it can't match, taken from the public recipe data file `SkillLevelData1.lua` in
  https://github.com/b-morgan/Skillet-Classic (GPL-3.0) at commit 8f0671ca5c6ffc109733bd2cfa02802b9e9debf6.
  `tools/build_skillups.py` reads only the numbers into `data/skillups.json`; no code is copied.
- **Recipe tools** (the rods, hammer, spanner and other tools a recipe needs): the game's own SpellTotems table for
  Classic 1.13.3 (build 32790), with SkillLineAbility, SpellEffect and SpellName to find each recipe's craft spell,
  from the public copy of the game's tables at https://github.com/Hoizame/WoW_ClassicUIResources (commit
  c6624578368b6b0748a353df4d46a87151067f37). `tools/build_recipe_tools.py` reads only the item ids into
  `tools/recipe_tools.json`; no code is copied.
- **Recipe needs** (which recipes need a reputation, a specialization or a campsite station, and which the camps sell for
  Merchant's Favor): the WoW: Forever client's own tables (ItemSparse, SpellCastingRequirements and the camps' vendor
  lists) as the OneForAll - Forever addon carries them (GPL-3.0), read from the public copy at
  https://github.com/szkane/oneforall_forever_zhcn (commit d665c40b3f601d1837d4dd3e4912fac922342c51,
  `Data/ProfessionFees.lua`, `Data/ProfessionTools.lua`, `Data/Professions/*.lua`). `tools/build_recipe_needs.py`
  reads only the numbers and station names into `tools/recipe_needs.json`; no code is copied.
- **Forever gear weights** (the 28 "Forever gear" sets in `tools/goals.json`): the level 60 stat weights of Geared Forever 1.4
  by fistedwaffles05 (https://www.curseforge.com/wow/addons/gearedforever, GPL-3.0), taken from the copy that the
  OneForAll - Forever addon carries (`Data/GearWeights.lua`, GPL-3.0). `tools/forever_gear.py` reads only the numbers
  and converts expertise to per 1%; no code is copied.
- **Great Vibes** (https://github.com/googlefonts/great-vibes) by Robert Leuschke, SIL Open Font License 1.1: the window title's
  script font, `addon/Bulwark/Fonts/GreatVibes-Regular.ttf`, with its license in `addon/Bulwark/Fonts/GreatVibes-OFL.txt`.
- **Inter** (https://github.com/rsms/inter, release 4.1) by Rasmus Andersson and the Inter project authors, SIL Open
  Font License 1.1: the window's text and titles from 3.0, `addon/Bulwark/Fonts/Inter-Regular.ttf` and
  `addon/Bulwark/Fonts/Inter-SemiBold.ttf`, with its license in `addon/Bulwark/Fonts/Inter-OFL.txt`.
- **Merchant's Favor guide data** (`tools/trainers.json` "favor": recipe lists, crate contents, crate rewards): facts
  gathered from wow-professions.com's Merchant's Favor guide
  (https://www.wow-professions.com/forever/merchants-favor-durotar-supply-azeroth-commerce), Wowhead, Zockify, MetaMMO,
  MetaForge and Timesaver, with thanks. Only facts (names, numbers) are kept, written into our own JSON; no text is
  copied. Sources per fact are in `docs/research/professions-trainers.md`.
- **Leveling guides** (`tools/guides.json`, the Professions page's Guide tab): facts gathered from wow-professions.com's
  WoW: Forever guides for Herbalism, Mining, Skinning, Fishing, Cooking, Fishing and Cooking, and Lockpicking, with
  thanks. Only facts (zones, skill needs, trainers, vendors, amounts) are kept, written in our own words; no text or
  maps are copied. The pages are listed in `docs/research/gathering-guides.md`.
- **Librams and arcanums** (`tools/librams.json`, the Enchanting page's Librams and Arcanums): facts gathered from
  ConquestCapped's WoW: Forever Librams and Arcanums guide by Dmitro (updated 2 December 2026,
  https://conquestcapped.com/guides/wow-forever/librams-and-arcanums/), with thanks: each arcanum's effect, libram,
  turn-in materials, drop and farm locations, the lesser arcanums and the two glove enchants. Only facts (names,
  numbers, places) are kept, written in our own words; no text is copied. The arcanums' dodge and attack speed and the
  lesser arcanums' names are applied to the enchant data from there.
- **QuestieDB** (https://github.com/Questie/QuestieDB, from the Questie project, GPL-3.0): the level and rank (elite,
  rare, boss) of each classic dungeon boss on the Dungeons page, read from its classic NPC data file by
  `tools/build_dungeon_info.py` into `tools/dungeon_info.json`; and, from its classic quest data file, each classic
  dungeon's quests (level, side, where they start and are turned in, objective text and chain). Only that data is taken;
  no code is copied.
- **WoWSims Forever** item sources (above) also give WoW: Forever's own dungeon quests that reward gear, with their
  rewards, on the Dungeons page's Quests tab.
- **Dungeon keys** in `tools/dungeon_info.json` are written in our own words from the game's quests and warcraft.wiki.gg
  (the City of Dalaran's Dalaran Sewer Key). The sources are listed in the file.
- **Dungeon levels and zones** in `tools/dungeon_info.json`: Blizzard's recommended level ranges for the classic dungeons,
  and WoW: Forever's own dungeons from Icy Veins' list of all nine (with the corrected Krol'dok Stronghold range),
  warcraft.wiki.gg (Riverglades) and metammo.com (locations). The sources are listed in the file.
- **Wowhead** loot data: drop chances and kill counts in `tools/drops.json`, shown with credit.
