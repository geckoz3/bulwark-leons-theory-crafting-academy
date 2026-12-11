---
name: rebuild-data
description: Model-invoked. Rebuild item data after changing tools/, goals.json, drops.json or extra_ids.json.
---

# Rebuild the data

1. Items (needs a WoWSims Forever checkout): `python tools/build_items.py <forever>/assets/database/db.json data/items.json`.
2. Addon data: `python tools/build_addon_data.py data/items.json addon/Bulwark/Data.lua`.
3. Class rules (what each class can wear and wield) only change when WoWSims Forever's do:
   `python tools/build_classes.py <forever>/ui/sim/player/classes/capabilities_auto_gen.ts <commit> tools/classes.json`, then steps 1 and 2.
4. Items a player owns but the level/quality filter drops: add their IDs to `tools/extra_ids.json`.
5. Run the `test-addon` skill.
