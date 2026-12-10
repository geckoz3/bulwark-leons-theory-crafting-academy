# Third-party data and code

- **WoWSims Forever** (https://github.com/wowsims/forever), MIT License: item, enchant and set data
  (`tools/build_items.py` reads its database), and the sim engine (`lib.wasm`, `sim_worker.js` includes Go's
  `wasm_exec.js`, BSD-style license).
- **Wowhead** loot data: drop chances and kill counts in `tools/drops.json`, shown with credit.
- Item icons on the offline page load from Wowhead's icon server; none are stored in this repo.
