---
name: rebuild-data
description: Model-invoked. Rebuild item data after changing tools/, goals.json, drops.json or extra_ids.json.
---

# Rebuild the data

1. Web items (needs a WoWSims Forever checkout): `python tools/build_items.py <forever>/assets/database/db.json web/items.json`.
   It also writes `web/enchants.json` and `web/simdb.json`.
2. Addon data: `python tools/build_addon_data.py web/items.json addon/Bulwark/Data.lua`.
3. If `tools/goals.json` changed, re-inject it into `web/index.html` (the `const GOALDEF=` line).
4. Items a player owns but the level/quality filter drops: add their IDs to `tools/extra_ids.json`.
5. Run the `test-addon` skill.
