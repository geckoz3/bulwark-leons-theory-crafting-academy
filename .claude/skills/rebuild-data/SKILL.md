---
name: rebuild-data
description: Model-invoked. Rebuild item data after changing tools/, goals.json, drops.json or extra_ids.json.
---

# Rebuild the data

1. Items (needs a WoWSims Forever checkout): `python tools/build_items.py <forever>/assets/database/db.json data/items.json`.
   It also writes `data/enchants.json` (every enchant). Data.lua's What's new comes from the newest CHANGELOG.md section.
2. Spells (same checkout), after changing `tools/spells.json` or `tools/build_spells.py`:
   `python tools/build_spells.py <forever>/sim/core/spelldata/spells_auto_gen.go data/spells.json`.
3. Professions (needs the wow-classic-items npm package and the same WoWSims checkout), after changing
   `tools/build_professions.py`: `python tools/build_professions.py <wow-classic-items>/data/json/data.json <forever>/assets/database/db.json data/professions.json`.
   Skill-up colours, after step 3 or changing `tools/build_skillups.py` (the data file is linked in THIRD_PARTY.md):
   `python tools/build_skillups.py <SkillLevelData1.lua> data/professions.json data/skillups.json`.
4. Addon data: `python tools/build_addon_data.py data/items.json addon/Bulwark/Data.lua`.
   Class rules (what each class can wear and wield) only change when WoWSims Forever's do:
   `python tools/build_classes.py <forever>/ui/sim/player/classes/capabilities_auto_gen.ts <commit> tools/classes.json`, then steps 1 and 4.
5. Items a player owns but the level/quality filter drops: add their IDs to `tools/extra_ids.json`.
6. Run the `test-addon` skill.
