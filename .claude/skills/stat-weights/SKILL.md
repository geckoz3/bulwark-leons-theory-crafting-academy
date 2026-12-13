---
name: stat-weights
description: Model-invoked. What's known about stat weight sources for WoW Forever (WoWSims Forever, Geared Forever, timesaver, Pawn), their licences, why they differ, and how to refresh weights. Read before researching weights again or changing goals.json weights.
---

# Stat weights

Read `docs/research/stat-weights.md` first (every source: `docs/research/references.md`): it has the verdicts, the sources table, why they differ, and a corrections
log. Don't re-research what's there; check only what's dated and may have changed (new WoWSims presets, hotfixes).

Rules:
- WoWSims Forever is the default source; sim it (its site's Stat Weights) for specs it ships none for.
- The repo is GPL-3.0 (since 2.9.92). Embed only numbers under a GPL-compatible licence (MIT, GPL-3.0) or our own, credited in `THIRD_PARTY.md`; keep other tools' numbers out of the repo (`docs/research/local/` is git-ignored). WoWSims Forever is MIT (credit it in `THIRD_PARTY.md` and the goal's `source`).
  Geared Forever / OneForAll (GPL-3.0): cross-check only, except the "Forever gear" goals the player asked for
  (numbers only, credited in `THIRD_PARTY.md`; refresh with `python tools/forever_gear.py PATH/GearWeights.lua`).
  timesaver (proprietary): cross-check only. Players may paste any string.
- WoWSims presets are per rating point with a reference stat = 1. Convert to Forever's per-1% item units:
  hit, haste, expertise x10; crit x14; dodge x12; parry x15; block x5.
- OneForAll's `exp` weights are per 0.25% expertise point, not per 1% as labelled.
- Verify claims about WoWSims against the code, not a summary:
  `git -C /tmp/wsf fetch origin` (clone `https://github.com/wowsims/forever` to /tmp/wsf if missing), then
  `git -C /tmp/wsf show FETCH_HEAD:ui/specs/<class>/<spec>/presets.ts` and `spec.ts` (`epWeights: new Stats()` = none shipped).

To see what changed since the last check: `python tools/research_check.py` (the `refresh-research` skill).

After changing weights: edit `tools/goals.json`, run the `rebuild-data` skill, then `test-addon`.
