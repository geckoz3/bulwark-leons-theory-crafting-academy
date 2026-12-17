---
name: refresh-research
description: User- or model-invoked. Recheck the stat research (WoWSims Forever weights and constants, guides, hotfixes) and update docs, goals and fallbacks. Use after a Forever patch or hotfix, when asked "is this still right?", or before changing weights.
---

# Refresh the research

1. `python tools/research_check.py` (set `WOWSIMS_CACHE=/tmp/wsf` to reuse a clone). Read its report.
2. Act on what it lists, by the table in `docs/research/README.md` ("When something changed"). In short:
   - preset drift for a goal -> update `tools/goals.json`, then the `rebuild-data` and `test-addon` skills;
   - a rating or mechanic changed -> `../references/forever/STATS.md` (workspace repo), fallbacks in `Live.lua` / `Sheet.lua`, the shared `forever-stats` skill;
   - guide pages: reread only the ones the user's question touches or that are oldest; WebFetch them, compare with
     `../references/forever/stat-weights.md`, and bump their `checked` date in `docs/research/sources.json`.
3. Anything we had wrong: a line in the corrections log (`../references/forever/stat-weights.md`) and a banner on the affected note.
4. `python tools/research_check.py --write`, run the tests, commit ("Recheck research: ...").

Side by side with other tools: `python tools/research_check.py --compare --addons "<AddOns folder>"` (their values
are read locally and never committed; see `docs/research/README.md`).

Don't start a new deep research unless `../references/forever/stat-weights.md` and `references.md` can't answer the question. If one is
needed, start the researchers from those two, and fold the findings back in our own words: no other tool's numbers in
the repo.
