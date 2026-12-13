# Stat weights for WoW Forever: what's known (2026-12-12)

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
  The addon drops hit, expertise and Defense at their caps (`NS.W` in `Core.lua`). Threat's hit is two numbers: in full
  to the 8% melee cap (melee and spells land more often), then about a third as much to 16% (`hitPast`, `hitPastTo`:
  spells only, which Forever's shared hit rating keeps raising to the 16% spell cap).
- **Every other spec** has goals too, keyed by class and tree (`warrior_protection`, the spec's `id`, so a Protection Warrior doesn't get
  the Paladin's): each of WoWSims Forever's shipped presets is a goal, copied as shipped and converted to per 1%
  (`research_check.py` reports any drift). Mage and Warlock ship none, so we simmed their builds with WoWSims' own
  Stat Weights (`snapshots/wowsims-mage-run.json`, `snapshots/wowsims-warlock-run.json`). Restoration Druid and
  Restoration Shaman can't be simmed (see the corrections log): their goal is WoWSims' Holy Priest raid-healing preset,
  labelled as a stand-in. Since 2026-12-12 every preset is copied whole: weapon DPS (main hand, off hand, ranged),
  haste, school damage, spell penetration, ranged attack power and feral skill count too. Only armor penetration,
  physical damage, armor before talents and health (not on Forever items, or not a stat the addon reads) are left out;
  each goal's source lists them.

## Sources

**WoWSims Forever is the default** wherever it has weights: it simulates Forever's own mechanics, it's current with the
hotfixes, and it's MIT, so its numbers (and numbers we sim with it) can ship. Everything else is a cross-check.

| Source | What it is | Paladin coverage | Licence | Use it for |
|---|---|---|---|---|
| WoWSims Forever (wowsims.com/forever, github.com/wowsims/forever) | Simulator; computes weights for any spec on its page | Sims for Holy, Protection, Retribution. Shipped weights: **Retribution** (Unsealed Wrath, Holy Shock). Protection and Holy: we run its Stat Weights ourselves | MIT (keep the notice and a visible link) | **Default**: mechanics, game tables, weights we ship |
| Geared Forever 1.4 (CurseForge 1741641) | Hand-built weights, checked against guides; OneForAll ships them | Holy, Protection, Retribution | GPL-3.0 | Shipped as the **Forever gear** sets (numbers only, credited in `THIRD_PARTY.md`), on the player's ask 2026-12-13; still a cross-check for the other goals |
| timesaver.gg Upgrade Finder | Rounded weights, dated 2026-12-01 | Holy, Protection, Retribution | Proprietary | Cross-check only |
| Pawn Companion (CurseForge 1792442) | Pawn scales from GearQuest Forever | Claims a Shockadin scale | MIT wrapper, upstream unknown | Players can paste its strings |
| OneForAll | Ships Geared Forever's weights (`Data/GearWeights.lua`, level 60 and leveling curves); pre-raid BiS lists | All | GPL-3.0 | Where the Forever gear sets were read from (`tools/forever_gear.py`) |
| Forever Leveling BiS (Timearc) | Leveling BiS by level, from its own leveling model; weights editable in game, not published | All, while leveling | All rights reserved | Reference only |
| method.gg, ConquestCapped, Icy Veins, Warcraft Tavern | Ordered lists, no numbers | All | Proprietary | Orderings and caps; prefer December-dated pages |

WoWSims Forever's shipped weights by spec (checked on master fec824a; the live list is in `snapshots/wowsims.json`): Retribution 2, Warrior DPS 3, Protection Warrior 2,
Rogue 4, Hunter 3, Shadow 2, Priest healer 4, Elemental 1, Enhancement 1, Balance 1, Feral Cat 2, Bear 2. **None** for
Protection Paladin, Holy Paladin, Mage, Warlock, Restoration Druid, Restoration Shaman. The first four pages sim and we
run their stat weights ourselves; the two Restoration pages are gear planners only.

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

- 2026-12-13: the player asked for a set matching the Forever gear weights. `tools/forever_gear.py` reads Geared
  Forever 1.4's level 60 weights from OneForAll's `Data/GearWeights.lua` into 28 "Forever gear" goals (one per tree,
  Feral as Cat and Bear). Expertise x4 (per point to per 1%); "dpsmelee", "dpsoh" and plain "dps" are main hand, off
  hand and ranged weapon DPS (classes with no ranged weapon have no "dps"); weapon speed and the leveling curves are
  left out. Relic worth is borrowed from the spec's simmed goal, scaled by one shared stat.
- 2026-12-12: the goals copied from WoWSims presets had left out weapon DPS, haste, school damage, spell penetration,
  ranged attack power and feral skill as "not on Forever items". Wrong for most: 1,837 weapons carry DPS, about 200
  items carry each school's damage, and the addon weighs them all. Melee and hunter goals ranked weapons by their
  stats alone, and Shadow, Elemental and Balance ignored +shadow, +fire/nature and +arcane damage. All 26 such goals
  now copy their preset whole (`research_check.py`: every one matches). The presets themselves hadn't changed since
  fec824a.
- 2026-12-12: the 2026-12-10 notes said the default Protection set "may be at the hit cap", and Threat's hit weight
  (8.08 per 1%) was the at-cap value. The set sits at exactly 8% melee hit (5% from rating, 3% Precision), so that
  number was spell hit only. A second run at 6% hit puts hit below the cap at 23.7 per 1% (melee and spells); the
  goal now counts that to 8% and 7.8 per 1% from 8% to 16%. EHP gets 1.35 per 1% to 8% (landed swings feed Seal of
  Fury's absorb).
- 2026-12-12: the same site run's survival weights for dodge (42.5 TMI) and parry (39.5) were high from noise. Rerun
  at 100,000 iterations they read 15.6 and 21.2, so Threat's dodge went 2.50 to 0.93 and parry 2.32 to 1.27 per 1%
  (EHP the same). Treat those two as roughly right still: their spread is wide.

- 2026-12-10: the first report said WoWSims Forever had no Paladin weights and that only Protection had a sim page.
  Wrong: all three Paladin specs have sim pages, and Retribution ships two weight sets (Unsealed Wrath, Holy Shock).
  It also said the presets for Mage, Warlock and the Restoration specs were missing: right for shipped weights, but
  their sim pages exist and can compute weights.
- 2026-12-10: that entry, and the Sources table, said the Restoration Druid and Restoration Shaman pages sim. They don't:
  their `spec.ts` says "Gear planner only: no healing spells are implemented, so there is no simulation for this
  spec." Their goals are a labelled stand-in (Holy Priest raid healing) until WoWSims adds healing for them.
- 2026-12-10: `research_check.py` read Feral Cat and Bear as empty presets, because those name their weights in
  `druid/feral_ep.ts` and `feralbear/ep.ts` instead of inline. It now follows the names.

## What the Protection run says (2026-12-12; first run 2026-12-10)

- **Threat**: expertise is worth about twice crit per 1%, and crit a bit more than hit. Spell power 1.96 Strength.
  Dodge, parry and Defense *lower* threat slightly (likely because an avoided swing triggers none of the on-hit
  effects).
- **Survival (TMI)**: Stamina, expertise (Seal of Fury now absorbs 100% of its damage, so more landed swings means
  more absorb), dodge and parry, Defense, Agility. Block chance barely matters for spikes; hit doesn't.
- **Hit**: the set is at the 8% melee cap. There, hit still raises threat (15.3 Strength per 1%) because spells keep
  landing more often up to 16%. Below the cap (a run at 6%) it's 43.8 for threat and 22.6 for survival (Armor = 1):
  the most valuable stat per 1% after expertise.
- **Survival spreads** stay wide for dodge, parry, block and haste even at 25,000 iterations; those rows come from a
  100,000-iteration run. Treat them as roughly right.

## Relics: librams, idols and totems (2026-12-12)

They carry no stats, only an effect, so a weight can't rank them. `tools/labsw -relics` sims each one in the relic slot
against an empty slot on the same seed (10,000 iterations, WoWSims 775eed4) and turns the gain into the goal's
points with that setup's own unit weight: Prot = TPS / Spell Damage + TMI / Stamina, EHP = TMI / Stamina, Dungeon =
DPS / Spell Damage, the rest DPS / their unit (Attack Power or Spell Damage). The values sit in each goal's `relics`
in `tools/goals.json`; the runs are in `snapshots/wowsims-relic-runs.json`.

- Protection: Libram of Fervor 35.8 (its Seal of the Crusader judgement), Libram of Law 8.2, Sentinel's Libram 6.3
  (PvP), Steadfast Libram 2.8 (its Holy Shield block value lowers TMI).
- Retribution: Libram of Fervor 48.2 AP, Libram of Law 20.8. Holy Shock build: Fervor 55.2, Law 26.4, Libram of
  Infusion 14.9.
- Balance: Swarming Idol 12.5, Idol of the Moon 4.5, Idol of the Wild Court 2.3.
- Elemental: Totem of the Storm 29.2, Totem of Thunder 7.0, Totem of Rage 3.0, Burning Totem 1.8. Enhancement:
  Totem of the Maelstrom 37.3, Totem of the Storm 20.8, Totem of Rage 20.6, Burning Totem 14.4, Totem of Elders 6.1.
- Feral (2.9.75, setups `tools/labsw/feral_cat.siml` and `feral_bear.siml`, built from each page's presets.ts
  defaults, since those pages have no defaults.siml). Cat, DPS / Attack Power: Idol of the Dream 16.7, Howling Idol
  5.9, Idol of Ferocity 5.2. Bear, TPS / Attack Power: Idol of the Ursine Twins 1.7, Enraged Idol 0.2, Idol of
  Brutality 0.1 (the last two inside the noise). Bear's TMI moved by under 0.2 either way for every idol: noise, as
  an idol that only changes rage use can't raise damage taken, so it counts 0. Hybrid: the mean of Cat and Bear.
- Healers and Shockadin: no healing sim exists, so these are **hand estimates from the effect text** (2.9.75).
  Method: a cast model per 100 s at full activity, with Classic coefficients (cast time / 3.5; HoTs 0.8): Holy
  Paladin 33 Flash of Light, 16 Holy Light, 3 Holy Shock; Restoration Druid 15 Healing Touch, 15 Regrowth, 10
  Rejuvenation, about 6 Swiftmend; Restoration Shaman 30 Lesser Healing Wave, 15 Healing Wave, 6 Chain Heal, 6
  Riptide. A flat bonus to one spell = bonus x its casts / (healing power gained per 100 s from +1 healing). Mana
  saved per 100 s / 20 = mana per 5, times the goal's `mp` weight. Time saved = that share of healing, halved (healers
  run short of mana before time). Crit = the spell's healing share x chance x 0.5. Cleanses: one per 30 s.
  - Holy: Libram of Light 102, Economy 53, Grace 8, Holy Alacrity 5, Divinity 5 (one Judgement a minute), Truth 4,
    Infusion 3, Hope 0.
  - Restoration Druid: Idol of Health 29, Synthesis 22, Swiftness 20 (Swiftmend's extra casts, halved for the
    Rejuvenation it eats), Rejuvenation 15, Longevity 11.
  - Restoration Shaman: Totem of Life 70, Urgency 20, Tidal Totem 13, Flowing Water 9, Tides 4, Sustaining 2.
  - Shockadin: Libram of Infusion 15, close to its 14.9 in the simmed Holy Shock Retribution build.
  These rank the relics against each other; the sizes are rough. Replace them with sims when WoWSims gets a healer.
- Ranged slot, checked for every goal (2.9.75): Warrior, Rogue and Hunter goals rank bows, guns, crossbows and thrown
  weapons from their weapon DPS, Attack Power and stats; caster and priest goals rank wands. No goal but Custom has an
  empty relic slot. Relics that only work against one creature type (Libram of the Wild Sky, Totem of The Undergrove:
  Beasts, Undead) sim at 0 against the raid target and stay 0.
- The Retribution page's own setup uses a simple rotation that the site builds in the browser; these runs give it its
  Default APL (Holy Shock build: the Holy Shock APL), as the simple rotation picks from the talents.

## What the Mage and Warlock runs say (2026-12-10, rerun 2026-12-12)

Rerun on master 775eed4 with the same builds, seed and iterations: every Warlock weight came back the same, and the
Mage's too but Frost's (Winter's Chill changed): hit 15.3 to 15.5 per 1%, haste 7.1 to 7.4. Their goals now also count
school damage (Arcane Damage is worth 0.89 spell damage to an Arcane Mage, Fire 0.88 to Fire, Shadow 1.0 to
Affliction), haste and spell penetration from the same runs.


Run on WoWSims' own builds and settings at 12,500 iterations, spell damage = 1, per 1%: hit 14.8 to 15.3 for all three
Mage builds, crit 9.1 (Arcane) to 12.3 (Fire); Intellect is worth about a point of spell damage for Arcane, half that
for Fire and Frost; mana per 5 matters most for Frost (0.82). Warlock: hit 12.8 Demonology, 10.3 Destruction, 7.4
Affliction (its own hit talent); crit 8.5 to 10.7; Intellect about 0.35. The spreads WoWSims prints after the ± are wide
for every stat but spell damage; rerunning Arcane at 100,000 iterations with another seed moved no weight by more than
0.03 per rating, so the means hold.

## Expertise: both units

Forever items and the character sheet show expertise in percent: 10 rating = 1%. Some sheets and addons (OneForAll,
TBC habits) count expertise *points*: 1 point = 0.25% = 2.5 rating. Same thing, different unit. Leon's Academy keeps
weights per 1% and shows the per-rating value beside each one; the stat sheet shows percent, rating and points. Pawn
strings can say `ExpertiseRating` (per rating), `Expertise` (per 1%) or `ExpertisePoint` (per 0.25%).

## Refreshing

See [`README.md`](README.md): `python tools/research_check.py`. The Mage and Warlock runs were made with WoWSims'
`wowsimcli` built from its repo plus a small `statweights` command calling `core.StatWeights`, the same code the site
runs (checked against the site's Protection run: hit, crit, haste, expertise and spell power threat weights within 6%). The 2026-12-12 reruns used the
same: a small local `labsw` command over WoWSims' own `.siml` setups and build files (see the corrections log for what moved). Next step not yet done: put that
command in `tools/`, and sim Protection (threat and survival separately) and Holy Paladin the same way.
