# Stat weights for WoW Forever: what's known (2026-12-10)

What we found about stat weights, in our own words. Every source is listed with its link in
[`references.md`](references.md); how to recheck it all is in [`README.md`](README.md). Conversions and API calls are in
[`docs/STATS.md`](../STATS.md). Other tools' numbers aren't kept here: `python tools/research_check.py --compare` pulls
them for a local side-by-side (see the README).

## Verdicts

- **Conversions are facts the client reports**: read them live. Forever's rating table is flat: 10 hit, 14 crit,
  10 haste, 10 expertise, 12 dodge, 15 parry, 5 block per 1%; 1 Defense rating per skill. Stamina is 15 HP since
  2026-12-01.
- **Weights are choices**: each is a blend of goals (threat, survival, damage, healing) at one gear point, and it falls
  to zero at a cap. No two sources make the same choice, so their numbers differ even when they agree on the mechanics.
- **Leon's Academy's weights** live in `tools/goals.json`. Retribution's are WoWSims Forever's shipped preset. Retribution's
  Holy Shock goal is WoWSims' other preset. EHP and Threat come from WoWSims Forever's Stat Weights run on its default
  Protection set (`snapshots/wowsims-protection-paladin-run.json`): EHP = TMI (Stamina = 1), Threat = TPS (spell power =
  1) plus TMI, one to one; negative values count as 0, Intellect isn't simmed. (Threat alone, TPS only, was the
  Aggressive Threat goal until 2.6.0.) Healing, Dungeon and Shockadin are still ours; Custom starts as 440 Defense.
  The addon drops hit, expertise and Defense at their caps (`NS.W` in `Core.lua`).

## Sources

**WoWSims Forever is the default** wherever it has weights: it simulates Forever's own mechanics, it's current with the
hotfixes, and it's MIT, so its numbers (and numbers we sim with it) can ship. Everything else is a cross-check.

| Source | What it is | Paladin coverage | Licence | Use it for |
|---|---|---|---|---|
| WoWSims Forever (wowsims.com/forever, github.com/wowsims/forever) | Simulator; computes weights for any spec on its page | Sims for Holy, Protection, Retribution. Shipped weights: **Retribution** (Unsealed Wrath, Holy Shock). Protection and Holy: we run its Stat Weights ourselves | MIT (keep the notice and a visible link) | **Default**: mechanics, game tables, weights we ship |
| Geared Forever 1.4 (CurseForge 1741641) | Hand-built weights, checked against guides; OneForAll ships them | Holy, Protection, Retribution | GPL-3.0 | Cross-check only: don't embed |
| timesaver.gg Upgrade Finder | Rounded weights, dated 2026-12-01 | Holy, Protection, Retribution | Proprietary | Cross-check only |
| Pawn Companion (CurseForge 1792442) | Pawn scales from GearQuest Forever | Claims a Shockadin scale | MIT wrapper, upstream unknown | Players can paste its strings |
| OneForAll | Ships Geared Forever's weights; pre-raid BiS lists with a public read API | All | GPL-3.0 | Cross-check; BiS ranks live in game through its API |
| Forever Leveling BiS (Timearc) | Leveling BiS by level, from its own leveling model; weights editable in game, not published | All, while leveling | All rights reserved | Reference only |
| method.gg, ConquestCapped, Icy Veins, Warcraft Tavern | Ordered lists, no numbers | All | Proprietary | Orderings and caps; prefer December-dated pages |

WoWSims Forever's shipped weights by spec (checked on master fec824a; the live list is in `snapshots/wowsims.json`): Retribution 2, Warrior DPS 3, Protection Warrior 2,
Rogue 4, Hunter 3, Shadow 2, Priest healer 4, Elemental 1, Enhancement 1, Balance 1, Feral Cat 2, Bear 2. **None** for
Protection Paladin, Holy Paladin, Mage, Warlock, Restoration Druid, Restoration Shaman: those pages sim, but you run the
stat weights yourself.

## Why the sources differ

1. **Goal.** Tank weights blend threat and survival. timesaver leans to survival (it values dodge and parry roughly 2.5x
   what Geared Forever does); Geared Forever doesn't say. On hit, crit and haste the two agree within about 10%.
2. **Gear point and caps.** A weight is measured at one gear set; past a cap it's zero. WoWSims measures hit 2% under
   the cap for that reason. A source that doesn't say its gear can't say when its hit weight stops being true.
3. **Method.** Sim (WoWSims) vs hand-tuned from guides (Geared Forever) vs hand-ordered lists (guides).
4. **Units.** Per rating point vs per 1% vs per 0.25% expertise point, with AP, SP, Strength or Healing as 1. OneForAll
   labels expertise "per 1%" but its numbers are per 0.25% point (multiply by 4 for per 1%): read that way, its gap
   with timesaver on Protection expertise shrinks from about 5x to about 1.35x.
5. **Patch date.** Anything before 2026-12-01 undervalues Stamina (10 HP, not 15). Nothing published includes the
   Dec 4/7 Righteous Fury change (33% to 80% threat), which makes threat easier and survival relatively worth more.

Cross-check that worked: Retribution hit, crit and expertise per 1% from WoWSims (77.6, 38.4, 54.5 at AP = 1) agree with
Geared Forever's, read in the right unit, within about 15%.

## Corrections log

- 2026-12-10: the first report said WoWSims Forever had no Paladin weights and that only Protection had a sim page.
  Wrong: all three Paladin specs have sim pages, and Retribution ships two weight sets (Unsealed Wrath, Holy Shock).
  It also said the presets for Mage, Warlock and the Restoration specs were missing: right for shipped weights, but
  their sim pages exist and can compute weights.

## What the Protection run says (2026-12-10)

- **Threat**: expertise is worth about twice crit per 1%, and crit a bit more than hit. Spell power 1.96 Strength.
  Dodge, parry and Defense *lower* threat slightly (likely because an avoided swing triggers none of the on-hit
  effects).
- **Survival (TMI)**: Stamina, expertise (Seal of Fury now absorbs 100% of its damage, so more landed swings means
  more absorb), dodge and parry, Defense, Agility. Block chance barely matters for spikes; hit doesn't.
- **Caveat**: WoWSims measures hit and expertise only upward from the set's own value. If that set is at the hit cap,
  the hit weight is the past-cap value and understates hit below the cap (guides put hit above crit). Next run: drop
  the set 2% under the cap for the hit and expertise rows, as WoWSims does for its Retribution preset.
- Large spreads on the survival side (dodge ±20, parry ±26, expertise ±13 on TMI): treat those weights as roughly right.

## Expertise: both units

Forever items and the character sheet show expertise in percent: 10 rating = 1%. Some sheets and addons (OneForAll,
TBC habits) count expertise *points*: 1 point = 0.25% = 2.5 rating. Same thing, different unit. Leon's Academy keeps
weights per 1% and shows the per-rating value beside each one; the stat sheet shows percent, rating and points. Pawn
strings can say `ExpertiseRating` (per rating), `Expertise` (per 1%) or `ExpertisePoint` (per 0.25%).

## Refreshing

See [`README.md`](README.md): `python tools/research_check.py`. Next step not yet done: run WoWSims' `statWeights` for
Protection (threat and survival separately) and Holy in `tools/`, so those goals are simmed too.
