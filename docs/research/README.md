# Research

The summary, sources and stat chart are shared by every addon and live in the `D:\git` workspace repo
(`references/forever/`); the build inputs (`sources.json`, `snapshots/`, generated `wowsims-math.md`) stay here.

Everything we looked up to get Leon's Academy's numbers right, kept so nobody has to look it up again, with a way to
recheck it. Start with [`stat-weights.md`](../../../references/forever/stat-weights.md) (verdicts, sources, why they differ, corrections) and
[`STATS.md`](../../../references/forever/STATS.md) (conversions, caps and the API call for each).

| Path | What it is |
|---|---|
| `../../../references/forever/stat-weights.md` (workspace) | The summary: verdicts, sources and licences, why weights differ, expertise units, **corrections log** |
| `vendors.md` | The Vendors page: Pix Xizzix's and the PvP quartermasters' prices, sources and open questions |
| `professions-trainers.md` | The Trainers and Merchant's Favor tabs: ranks, Artisan trainers, the camps, sources and open questions |
| `../../../references/forever/references.md` (workspace) | Every source, what we take from it, and whether it's default, cross-check, live or reference only |
| `sources.json` | The same sources with URL, licence and date last checked (the recheck script reads it) |
| `wowsims-math.md` | Generated: every raw WoWSims number and the math to each goal's weights (the addon's WoWSims data page) |
| `snapshots/WOWSIMS-LICENSE.txt` | WoWSims Forever's MIT notice, kept with its data |
| `snapshots/wowsims.json` | What WoWSims Forever said at the last check: commit, rating constants, every spec's shipped weights (MIT) |
| `../../tools/labsw/` | The Go command (and Mage setup script) the Protection, Mage and Warlock runs come from; how to build and run it |
| `local/` (git-ignored) | Other tools' values you copy in for `--compare`; never committed |

Only our own text and WoWSims Forever's MIT data live here. Other tools' numbers stay with them: the recheck script
reads them on your machine for a side-by-side and keeps them out of git.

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
2. **A rating constant or a mechanic changed** (Stamina, caps, hit table): update `references/forever/STATS.md` (workspace), the fallbacks in
   `addon/Bulwark/Live.lua` and `Sheet.lua`, and the shared `forever-stats` skill.
3. **A guide or addon changed**: reread it, update `stat-weights.md` if a verdict moves, set its `checked` date in
   `sources.json`.
4. **We got something wrong**: add a line to the corrections log in `stat-weights.md`, and a banner on the note or
   report that says it.
5. For a deep rerun (new classes, a big patch), use the `deep-research` skill with `stat-weights.md` and
   `references.md` as the starting point; fold what it finds into them in our own words.

Then `python tools/research_check.py --write` and commit.

## Cross-reference other tools

```bash
python tools/research_check.py --compare --addons "F:\World of Warcraft\_forever_\Interface\AddOns"
```

Prints each goal next to the same spec in WoWSims Forever (the default), Geared Forever (read from an installed addon
that carries it), and any tool in `local/crossref.json`, all per 1% and scaled to the goal's reference stat.
`local/crossref.json` looks like `{"timesaver (2026-12-01)": {"PALADIN/Protection": {"hi": 21, "st": 2, ...}}}` with
Leon's Academy's weight keys (see the main README). Forever Leveling BiS doesn't publish its weights, so it can't be
compared by number.

## Licences

Everything here is ours (MIT) or WoWSims Forever's (MIT, credited). The full research report and raw notes from
2026-12-10 quoted other tools' numbers, so they live outside the repo; `references.md` keeps their sources.
