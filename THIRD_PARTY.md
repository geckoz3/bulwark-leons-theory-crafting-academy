# Third-party data and code

- **WoWSims Forever** (https://github.com/wowsims/forever), MIT License: item, enchant and set data
  (`tools/build_items.py` reads its database), and the Retribution stat weights in `tools/goals.json` (UnsealedWrathEpWeights,
  converted from per rating point to per 1%), its copy of the game's spell files (`sim/core/spelldata/spells_auto_gen.go`:
  spell amounts, coefficients, ticks and mana, read by `tools/build_spells.py` into `data/spells.json`), and the raw sim
  numbers on the WoWSims data page and in `docs/research/wowsims-math.md`. Its attack table and crit rules are the source
  of the stat sheet's glancing, crit suppression and spell miss numbers. Copyright (c) 2022 wowsims team; full notice in
  `docs/research/snapshots/WOWSIMS-LICENSE.txt`.
- **Great Vibes** (https://github.com/googlefonts/great-vibes) by Robert Leuschke, SIL Open Font License 1.1: the window title's
  script font, `addon/Bulwark/Fonts/GreatVibes-Regular.ttf`, with its license in `addon/Bulwark/Fonts/GreatVibes-OFL.txt`.
- **Wowhead** loot data: drop chances and kill counts in `tools/drops.json`, shown with credit.
