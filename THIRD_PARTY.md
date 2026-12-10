# Third-party data and code

- **WoWSims Forever** (https://github.com/wowsims/forever), MIT License: item, enchant and set data
  (`tools/build_items.py` reads its database), and the Retribution stat weights in `tools/goals.json` (UnsealedWrathEpWeights,
  converted from per rating point to per 1%), and its copy of the game's spell files (`sim/core/spelldata/spells_auto_gen.go`:
  spell amounts, coefficients, ticks and mana, read by `tools/build_spells.py` into `data/spells.json`). Its attack table
  and crit rules are the source of the stat sheet's glancing, crit suppression and spell miss numbers.
- **Wowhead** loot data: drop chances and kill counts in `tools/drops.json`, shown with credit.
