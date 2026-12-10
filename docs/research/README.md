# Research

Everything we looked up to get Leon's Academy's numbers right, kept so nobody has to look it up again, with a way to
recheck it. Start with [`stat-weights.md`](stat-weights.md) (verdicts, sources, why they differ, corrections) and
[`../STATS.md`](../STATS.md) (conversions, caps and the API call for each).

| Path | What it is |
|---|---|
| `stat-weights.md` | The summary: verdicts, sources and licences, why weights differ, expertise units, **corrections log** |
| `reports/stat-weights-report.md` | The full report (2026-12-10): per-spec weight tables, rating table, recommendation, licensing |
| `notes/` | The raw research notes behind the report, one per topic, with every source cited |
| `sources.json` | Every source we rely on: URL, what it's for, licence, date last checked |
| `snapshots/wowsims.json` | What WoWSims Forever said at the last check: commit, rating constants, every spec's shipped weights |
| `licenses/GPL-3.0.txt` | The licence for the Geared Forever / OneForAll numbers quoted in the report and notes |

## Recheck and update

```bash
python tools/research_check.py           # what changed since the last check (reads WoWSims Forever from GitHub)
python tools/research_check.py --write   # ...and save the new snapshot
```

It reports: changed rating constants; new, changed or removed WoWSims weights for any spec; specs with a sim page and no
shipped weights; WoWSims evidence notes and Paladin sim files that changed (hotfixes, mechanics); any goal in
`tools/goals.json` that copies a WoWSims preset (`"wowsims": {"spec", "preset"}`) and has drifted from it; and the
guide pages to reread by hand, oldest check first.

When something changed:

1. **A WoWSims preset we use changed**: update the goal's weights in `tools/goals.json` (per rating point x10 for hit,
   haste, expertise, x14 crit, x12 dodge, x15 parry, x5 block), run the `rebuild-data` skill, then `test-addon`.
2. **A rating constant or a mechanic changed** (Stamina, caps, hit table): update `../STATS.md`, the fallbacks in
   `addon/Bulwark/Live.lua` and `Sheet.lua`, and the `forever-stats` skill.
3. **A guide or addon changed**: reread it, update `stat-weights.md` if a verdict moves, set its `checked` date in
   `sources.json`.
4. **We got something wrong**: add a line to the corrections log in `stat-weights.md`, and a banner on the note or
   report that says it.
5. For a deep rerun (new classes, a big patch), use the `deep-research` skill with these notes as the starting point,
   and save the new report under `reports/` with the date.

Then `python tools/research_check.py --write` and commit.

## Licences of what's quoted here

Our own writing here is MIT, like the rest of the repo. The report and notes also quote other projects' numbers for
comparison, with credit: Geared Forever / OneForAll weights are GPL-3.0 (text in `licenses/`); timesaver.gg's are
quoted from its public pages for comparison only. None of those numbers ship in the addon: `.pkgmeta` leaves `docs/`
out of the release, and the addon's own weights are ours or WoWSims Forever's (MIT).
