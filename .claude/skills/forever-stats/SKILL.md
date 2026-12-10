---
name: forever-stats
description: Model-invoked. Rating conversions, caps, live API calls, item keys and weight keys for WoW Forever at level 60. Read before changing any number in Live.lua, Sheet.lua, the weights engine or goals.json, or before answering a stats question.
---

# Forever stats

The chart is `docs/STATS.md`: read it instead of searching or researching. Quick facts:

- Rating per 1% (flat at every level; hit and crit shared by melee, ranged, spells): hit 10, crit 14, haste 10,
  expertise 10, dodge 12, parry 15, block 5. Defense: 1 rating = 1 skill.
- Caps vs level 63: hit 8% melee / 16% spell; expertise 6.5% (dodge) and 14% (parry, front only); Defense 440 (435 vs 62);
  uncrushable 102.4% miss + dodge + parry + block. Each enemy level over you: −0.2% each of miss, dodge, parry, block.
- Stamina: 15 HP a point after the first 20 (since 2026-12-01). Read `UnitHPPerStamina`; fall back to 15.
- Client conversions return fractions: `GetCritChanceFromStat(2, agi)`, `GetSpellCritChanceFromStat(4, int)`,
  `GetDodgeChanceFromAttribute()`. Multiply by 100.
- Don't exist on 1.60.x: `UnitDefense`, `GetExpertisePercent`, `GetCritChanceFromAgility`,
  `GetSpellCritChanceFromIntellect`. Use `UnitDefenseSkill`, `GetCombatRatingBonus(CR_EXPERTISE)` / `GetExpertise`.
- Item keys (`Data.lua`): `hi cr ex dg pa bl` are percent; `mp` is mana per 5, `h5` health per 5.
- Weight keys (`NS.W`): `hi` to the cap, `ex` to 6.5%, `ex2` 6.5-14%, `df` to the Defense target, `dfx` after.
- Avoid = miss + dodge + parry. Block still lands, so the sheet shows "with block" apart.
- Addons can't reach the network: live = client calls; outside data is baked in by `tools/`.

To check a number in game: `/blw check` (accuracy report) or a screenshot of the stat sheet.
