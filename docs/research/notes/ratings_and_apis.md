> **Read with `../stat-weights.md`.** These are the raw research notes from 2026-12-10, kept as written. Corrections
> since then are in the corrections log there. Numbers quoted from other projects stay under their own terms (see
> `../README.md`).

# WoW: Forever (1.60.x, TOC 16001) — level 60 stat/rating conversions and the live APIs that report them

Source key (used below):
- WSF = WoWSims Forever clone at /tmp/wsf, commit 32522a2d (merged 2026-12-10 01:06 +0100, "db/hotfix-1209"). GitHub base: https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/
- WSF-gt = WSF `assets/db_inputs/basestats-forever/CombatRatings.txt` (Forever's own CombatRatings game table, extracted)
- WSF-gen = WSF `sim/core/base_stats_auto_gen.go` (auto-generated from the game tables)
- SS = local StatSheet addon (runs on the Forever client), /mnt/user-data/uploads/AddOns/StatSheet/ (Stats.lua, Libs/FrogLib/Tank.lua); comments cite Forever's `Camelot/PaperDollFrameStats.lua` and `Camelot/SkillsFrame.lua`
- OFA = /mnt/user-data/uploads/AddOns/OneForAll/Data/GearWeights.lua (GEAR_RATING table)
- BW = this repo's addon, /home/claude/bulwark-leons-theory-crafting-academy/addon/Bulwark/Live.lua, plus `.claude/skills/wow-forever-api/SKILL.md`
- WT = Warcraft Tavern, Forever Stats & Attributes guide (no date or patch given)
- CC = ConquestCapped, Forever Protection Paladin stat priority (updated 6 Dec 2026)

---

## 1. Rating per 1% at level 60, and whether hit and crit are unified

### Takeaway
Forever's own CombatRatings game table is flat at every level from 1 to 79. It has hit 10, crit 14, haste 10, expertise 10, dodge 12, parry 15 and block 5 rating per 1%, and defense is 1 rating per skill point. A single Hit, Crit and Haste rating feeds melee, ranged and spell alike. OneForAll's `exp=2.5` is wrong for Forever: 2.5 is TBC's rating per expertise *point* (0.25%), so per 1% it is 10. OFA's `resil=25` and `wskill=2.5` are also TBC values with no Forever counterpart on gear.

### Cited Findings
- Forever CombatRatings table, same row for levels 1–79 (level 60 shown). Defense Skill 1, Dodge 12, Parry 15, Block 5, Hit-Melee 10, Hit-Ranged 10, Hit-Spell 10, Crit-Melee 14, Crit-Ranged 14, Crit-Spell 14, Resilience-Crit Taken 10, Resilience-Player Damage 10, Haste-Melee/Ranged/Spell 10, Expertise 10, Armor Penetration 10, Mastery 10. Column 1 ("Unused 0", the old CR_WEAPON_SKILL slot) is 1. — [WSF-gt](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/assets/db_inputs/basestats-forever/CombatRatings.txt)
- The generated constants are `ExpertiseRatingPerExpertisePercent = 10`, `DefenseRatingPerDefenseLevel = 1`, `DodgeRatingPerDodgePercent = 12`, `ParryRatingPerParryPercent = 15`, `BlockRatingPerBlockPercent = 5`, `HitRatingPerHitPercent = 10`, `CritRatingPerCritPercent = 14` and `HasteRatingPerHastePercent = 10`. — [WSF-gen](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/base_stats_auto_gen.go)
- Unification: the WSF proto describes "Shared Secondaries: one rating each converts into the melee, ranged and spell percentages alike" (HitRating, CritRating, HasteRating). `RatingChannelTable` maps HitRating to melee, ranged and spell hit and CritRating to melee, ranged and spell crit, all at the same rating per %. A unit test checks that 10 hit rating plus 14 crit rating gives 1% each of physical hit, spell hit, physical crit and spell crit. — [WSF proto/common.proto](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/proto/common.proto), [WSF sim/core/unit.go](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/unit.go), [WSF rating_conversions_test.go](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/rating_conversions_test.go)
- Blizzard's BlizzCon Forever deep dive, as Method summarizes it (15 Sep 2026): "Stats such as Hit and Critical Strike Chance will now be applied to Melee Ranged and Spell Hit, instead of being separated". Weapon Skill on gear "will instead be replaced with Expertise, and will work similarly to how it did in The Burning Crusade", and "Weapon Skill items have been severely nerfed", with racials no longer giving weapon skill. — [Method](https://www.method.gg/wow-classic/itemization-updates-in-world-of-warcraft-forever-expertise-spell-damage-more)
- WT: crit is "now mostly a single 'Critical Strike Chance' stat" rather than separate melee and spell stats. — [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/stats/)
- CC: 1% hit means "1% fewer misses for melee, ranged and spells". It says Expertise is "written on items as a percentage" and "1% Expertise means 1% fewer dodges and parries". — [ConquestCapped](https://conquestcapped.com/guides/wow-forever/wow-forever-protection-paladin-stat-priority/)
- Item data agrees with the 1%-sized steps. In WSF db.json, item stat 17 (HitRating) is mostly 10 (224 items), plus 5, 9 and 13. Stat 18 (CritRating) is mostly 14 (507) or 28 (40), plus 7. Dodge (25) is mostly 12, parry (26) 15, and block (23) 5/10/15/25. Expertise (21) takes the values 5, 7, 9, 10, 11, 12, 15 and 20. So expertise of 10 = 1% matches the "percent on items" display, and 2.5 per 1% would make a normal item give 4%. — WSF assets/database/db.json (local analysis)
- Empirical check of expertise 10 = 1%: WSF's hawk/pet log study read hunters' expertise "10 rating to the point" (Tuskblade Halberd 2 points, Distracting Dagger 0.5). Tamed pets of owners with 1–2% expertise were dodged as often as "full expertise" predicts (−0.16 and +0.18 points off the prediction, with intervals spanning 0). — [WSF EV-0074](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/docs/evidence/EV-0074-hawk-level-30-stats-crit-hit-expertise.md)
- Edgemaster's Handguards on Forever show "+10 Expertise" plus "+1 Axes Skill / +1 Daggers Skill / +1 Swords Skill". Weapon skill is now a flat +1, not a rating. — [outof.games](https://outof.games/realms/forever/item/14551-edgemasters-handguards/)
- OFA GEAR_RATING = `{block=5,crit=14,def=1,dodge=12,exp=2.5,haste=10,hit=10,parry=15,resil=25,scrit=14,shaste=10,shit=10,wskill=2.5}`, and its header says "Weights for ratings are per 1 % (GEAR_RATING = rating per 1 %)". The data comes from Geared Forever 1.4. — OFA GearWeights.lua lines 1–8, 63
- BW Live.lua uses `CR_EXPERTISE` with a fallback of 10, `CR_HIT_MELEE` 10, `CR_CRIT_MELEE` 14, `CR_DODGE` 12, `CR_PARRY` 15 and `CR_BLOCK` 5. It prefers the live `GetCombatRatingBonus(cr)/GetCombatRating(cr)` ratio. — BW addon/Bulwark/Live.lua lines 106–119
- Haste: WT says haste "is not widely available yet". WSF db.json has a single item carrying HasteRating (value 150). — [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/stats/); WSF db.json

### Inferences
- **Recommended Forever table (rating per 1% at 60):** hit 10 (melee = ranged = spell), crit 14 (melee = ranged = spell), haste 10, expertise 10, dodge 12, parry 15, block 5, defense 1 rating = 1 skill, armor penetration 10 (flat armor ignored per point is still unknown, see Gaps).
- **OFA GEAR_RATING bugs for Forever:** `exp=2.5` should be 10. With 2.5, a weight given per 1% values each expertise rating point at 4× its worth. In TBC at level 60, 2.5 rating was one expertise point (0.25%), which is where the number comes from. `shit=10` is correct for Forever (TBC's would be 8). `scrit` and `shaste` are redundant with `crit` and `haste` under unification. `resil=25` and `wskill=2.5` are TBC level-60 values: Forever has no resilience items (WSF's stat enum has none) and weapon skill is flat "+1 Skill", not a rating.
- Differences from Classic Era / TBC: Classic Era has no ratings and items give "+1% hit/crit" directly. Forever stores ratings (10 hit = 1%) but shows percentages. TBC at 60 has defense 1.5 per skill and spell hit 8 per 1%, and splits melee and spell hit and crit. Forever has 1 and 10 and unifies them.
- The table is flat across levels, so on Forever a rating-to-% conversion does not depend on level, unlike TBC and Wrath. Calling `GetCombatRatingBonusForCombatRatingValue` is still the safer choice.

### Gaps
- No in-game screenshot of `GetCombatRatingBonus(CR_EXPERTISE)` on an item with 10 expertise rating. The 10-per-1% figure rests on the game table, the sim, the item-value distribution, CC's description and WSF's log fit.
- No source says whether `GetCombatRatingBonus(CR_HIT_SPELL)` returns the same value as `CR_HIT_MELEE` on the live client under unification (likely, not verified).
- Resilience: the game table has 10/10 columns, but I found no Forever item with resilience and no Forever source describing it.
- Armor penetration: the game table says 10. WSF's own comment reads "Forever possibly has different rules as there is Armor Piercing Flat and % values". Unresolved.

---

## 2. Attribute conversions: Stamina, Intellect, Agility, Strength, Spirit (paladin first)

### Takeaway
Forever **changed health per Stamina from 10 to 15** on 2026-12-01, a server-side change. Players get 1 HP for each of the first 20 Stamina and 15 for each point after. Pets stay at 10. Mana per Intellect is 15 after the first 20. Armor per Agility is 2. Paladins get 2 AP per Strength, 1 Block Value per 20 Strength, about 1% melee crit and 1% dodge per ~19.8–20 Agility, and 0.7% base dodge. Sources disagree on spell crit per Intellect (54 vs ~60 Int per 1%). Spirit regen uses a new class-independent formula.

### Cited Findings
- **Health per Stamina = 15 (after the first 20, which give 1 each).** This was fitted from 302 level-60 players in 59 Warcraft Logs reports. 199 fit exactly 15 and none fit 10 after the change, with the intercept matching "class base + 20". Before the change, 210 of 297 fit exactly 10. In one log, a warrior's max HP rose from 7128 to 9638 between 21:39:45 and 21:40:30 UTC on 2026-12-01. Build 1.60.1.71139. "the server changed the health per Stamina on 2026-12-01 at about 21:40 UTC, which running sessions took without a relog". — [WSF EV-0245](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/docs/evidence/EV-0245-stamina-health-pet-health-and-base-health-costs.md)
- WSF code: `HealthPerStamina = 15 // A player's health per Stamina point beyond the first 20, which give 1 each` and `PetHealthPerStamina = 10`. — [WSF sim/core/character.go](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/character.go)
- CC: "Every point of Stamina after your first 20 gives 15 Health", and 16.5 with Blessing of Kings. WT: "All classes receive 15 Health per point of Stamina." — [ConquestCapped](https://conquestcapped.com/guides/wow-forever/wow-forever-protection-paladin-stat-priority/), [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/stats/)
- SS reads `UnitHPPerStamina("player")` live, but its fallback is still `or 10`, which has been stale since 2026-12-01. — SS Stats.lua line 224, Compare.lua line 131, Tabs.lua line 209
- **Mana per Intellect = 15 after the first 20** (`AddStat(Mana, 20-15*20)` plus 15 per Int). — [WSF sim/core/mana.go](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/mana.go); WT "Each point of Intellect grants 15 additional maximum Mana" — [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/stats/)
- **Spell crit per Intellect at 60 (% per point), from the game files:** Paladin 0.0167, Hunter 0.0165, Priest 0.0168, Shaman 0.0169, Mage 0.0168, Warlock 0.0165, Druid 0.0167, Warrior and Rogue 0. That is about 60 Int per 1%. — [WSF-gen CritPerIntMaxLevel](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/base_stats_auto_gen.go). This is contradicted by CC ("about 54 Intellect gives 1% spell crit" for paladin, with the caveat that the ratios "follow the Classic formulas" and are "not confirmed by an in-game test yet") and by WT ("1% … per 54-60 points of Intellect", paladins needing fewest). — [ConquestCapped](https://conquestcapped.com/guides/wow-forever/wow-forever-protection-paladin-stat-priority/), [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/stats/)
- **Melee crit per Agility at 60 (% per point):** Warrior 0.0500, Paladin 0.0506, Hunter 0.0189, Rogue 0.0345, Priest 0.0500, Shaman 0.0508, Mage 0.0514, Warlock 0.0500, Druid 0.0500. — [WSF-gen CritPerAgiMaxLevel](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/base_stats_auto_gen.go). WT rounds these to 1% per 20 (warrior, paladin, shaman, druid), 29 (rogue) and 53 (hunter). — [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/stats/)
- **Dodge per Agility** equals crit per Agility, and rogues and hunters get it twice over (rogue 0.069 → 14.5 Agi per 1%, hunter 0.0378 → ~26). — [WSF sim/core/base_stats.go dodgePerAgility](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/base_stats.go); WT: "1% per 14.5 points for Rogues, 1% per 26 for Hunters, and 1% per 20 for all other classes" — [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/stats/)
- **Base dodge before Agility:** Paladin 0.7%, Priest 3%, Shaman 1.7%, Mage 3.2%, Warlock 2%, Druid 0.9%. Classes not listed have none. — [WSF sim/core/base_stats.go ClassBaseDodge](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/base_stats.go)
- **Paladin base (level 60):** Mana 1512, base spell crit 3.5%, base physical crit 0.7%. — [WSF-gen ExtraClassBaseStats](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/base_stats_auto_gen.go)
- **Armor per Agility = 2** for all classes. — [WSF character.go addUniversalStatDependencies](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/character.go); CC "Each point of Agility gives 2 armor"; WT "2 Armor per point of Agility"
- **AP per Strength:** 2 for warrior, paladin, shaman and druid, 1 for the others. **AP per Agility:** 1 melee AP for hunter, rogue and Cat Form druid. 2 ranged AP for hunter, and 1 ranged AP for rogue and warrior. — [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/stats/). Paladin 2 AP per Str is in [WSF sim/paladin/paladin.go](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/paladin/paladin.go) (`AddStatDependency(Strength, AttackPower, 2)`). SS records a live `GetAttackPowerForStat(1, 28) = 56` (SS Libs/FrogLib/Tank.lua line 26).
- **Block Value per Strength = 0.05 (1 per 20)** for classes that can use shields. — [WSF character.go](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/character.go); CC "1 Block Value per 20 Strength"; WT lists warriors, paladins and shamans. WSF applies it as `floor(max(0, Str*0.05 − 1) + BlockValue*mult)`, with a −1 ([WSF sim/core/unit.go line ~650](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/unit.go)). SS's tooltip text uses `floor(Str/20)` with no −1 (SS Stats.lua line 206).
- **Spirit mana regen (Forever-specific):** Spirit/4 mana per second up to 50 Spirit, and 6.25 + Spirit/8 above 50. Read from Blizzard Profile API `mana_regen` for 12 EU characters of several classes, build 1.60.1, late Nov 2026. — [WSF EV-0253](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/docs/evidence/EV-0253-spirit-mana-regen-below-and-above-50-spirit.md)
- Bonus armor: an item's bonus armor comes only from stat 50 (`ITEM_MOD_EXTRA_ARMOR`). An item whose only bonus armor is its QualityModifier gives none. — [WSF EV-0176](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/docs/evidence/EV-0176-bonus-armor-from-stat-50-only.md)

### Inferences
- Forever vs Classic Era: HP per Stamina 15 (Era 10) is the big change. Mana per Int (15), armor per Agi (2), AP per Str and the crit/dodge-per-Agi ratios match Era. The Spirit regen formula replaces Era's per-class formulas.
- Any addon or weight set built before 2026-12-01 undervalues Stamina by a third. Read `UnitHPPerStamina("player")` live and don't hard-code it.
- Paladin tank: about 19.8 Agility = 1% dodge = 1% crit, and 20 Strength = 1 Block Value (minus 1 total, if WSF's −1 is right).

### Gaps
- Spell crit per Intellect: the game table (≈60 Int/1%, WSF) and the guides (54) conflict, and neither has an in-game test. Use `GetSpellCritChanceFromStat` live.
- Block Value from Strength: WSF has a −1 that no other source has. Unverified.
- WSF has no Forever-specific extraction confirming the AP-per-Agility rules for non-paladins. WT is the only source.

---

## 3. Defense and caps: 0.04% per point, 440, crushing, expertise 6.5%, hit 8% vs 9%, spell hit 16% vs 17%

### Takeaway
Each Defense point above your level × 5 (300) adds 0.04% each to miss, dodge, parry and block, and takes 0.04% off the chance to be crit. The crit cap vs a level-63 boss is 440 (5×63 + 125), and 435 vs level 62. A +3 boss lands 15% crushing blows unless miss + dodge + parry + block reaches 102.4%. The boss dodges 6.5% and parries 14% of your attacks, so the expertise caps are 6.5% and 14%. Sources split on the melee hit cap: 8% (WSF, CC, Forever's own tooltip) or 9% (WT, SS's table). Spell miss vs +3 is 17%, and sources split on whether the cap is 16% or 17%.

### Cited Findings
- `MissDodgeParryBlockCritChancePerDefense = 0.04`, `CombatTableCoverageCap = 1.024`. — [WSF sim/core/constants.go](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/constants.go)
- CC: Defense gives "0.04% each to miss, dodge, parry and block" plus 0.04% less crit. Defense "Up to 440 for raid bosses and 435 for level 62 dungeon bosses, so you cannot be crit." Crushing blows "stop only when your chances to be missed, dodged, parried and block add up to 102.4%." — [ConquestCapped](https://conquestcapped.com/guides/wow-forever/wow-forever-protection-paladin-stat-priority/)
- SS, citing Forever's PaperDollFrameStats.lua: an enemy's weapon skill is its level × 5. Each point of that above your defense moves 0.04% from its misses to its crits, and at 15 or more points above, it can land crushing blows. `CritCapNeed = (level+over)*5 + 125`. Crush chance = gap×2 − 15 with your defense capped at level×5, which gives 15% vs +3. — SS Libs/FrogLib/Tank.lua lines 122–196
- WSF: an enemy attacker 3 or more levels up has `BaseCrushChance = 0.15` (flat), and each level of difference takes 0.2% off your dodge, parry and block. — [WSF sim/core/target.go](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/target.go)
- **Your attacks vs a +3 boss (skill 300 vs defense 315, gap 15):** miss 5% + 15×0.2% = **8%** (0.1% per point while the gap ≤ 10). Dodge 5% + 15×0.1% = **6.5%**. Parry 5% + 15×0.6% = **14%**. Glancing 10% + 15×2% = 40%. — [WSF sim/core/target.go newAttackTableHand](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/target.go)
- CC: hit "Up to 8%, so your attacks and Judgements stop missing". Expertise "Up to 6.5%, so the boss stops dodging your attacks", and 14% stops parries. — [ConquestCapped](https://conquestcapped.com/guides/wow-forever/wow-forever-protection-paladin-stat-priority/)
- Contradiction: WT says melee attacks miss "raid bosses 9%" and that spells miss raid bosses 16% (3% at equal level). — [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/stats/)
- SS: Forever's table for a capped weapon skill has miss {+0: 5.0, +1: 5.2, +2: 5.4, +3: 9.0}, with the note "Forever's own hit tooltip rounds the raid boss figure to 8%". Enemy dodge {5.0, 5.5, 6.0, 6.5}. Dual wield adds 19% to white hits. — SS Libs/FrogLib/Tank.lua lines 205–239; SS Stats.lua lines 723, 893
- **Spell miss** vs +0/+1/+2/+3 = 4/5/6/17% ("17% at +3 and above"). — [WSF sim/core/target.go spellMissChance](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/target.go). SS has the same {4,5,6,17}, with "1% always gets resisted" (`max(1, …)`), which gives a 16% cap. — SS Stats.lua lines 785–790. CC gives the spell hit cap as 17%. — [ConquestCapped](https://conquestcapped.com/guides/wow-forever/wow-forever-protection-paladin-stat-priority/)
- Expertise: each 1% takes 1% off both dodge and parry. `GetExpertise` returns percentage points, "a return of 3.5 means a 3.5% reduction to both dodge and parry chance". — [warcraft.wiki.gg API_GetExpertise](https://warcraft.wiki.gg/wiki/API_GetExpertise); CC ibid.
- Armor reduction constant: WSF uses `400 + 85*attackerLevel` (5755 vs level 63, 75% cap), and WT's "about 17,265 Armor against raid bosses" for 75% matches it (3×5755). — [WSF sim/core/spell_resistances.go](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/spell_resistances.go), [Warcraft Tavern](https://www.warcrafttavern.com/forever/guides/stats/). Contradicted by CC: "50% reduction at about 7,285 armor" vs level 63, which is Classic 1.12's extra 4.5×(L−59) term ("not confirmed by an in-game test yet"). — [ConquestCapped](https://conquestcapped.com/guides/wow-forever/wow-forever-protection-paladin-stat-priority/). The live API matched the Classic formula at level 9 (372 armor → 24.20%), which can't tell the two apart above 59. — SS Tank.lua lines 143–152

### Inferences
- 8% vs 9%: like Classic Era, the base miss at a 15-point gap is 9%, but 1% of hit is ignored ("hit suppression"), so 8% hit removes all misses. WSF folds this into an 8% base, and Forever's tooltip says 8%. **Use 8% as the single-wield melee/ranged hit cap vs level 63.** Racial weapon skill is gone on Forever (Method), so the gap is 15 for everyone unless gear adds skill.
- Spell hit cap: use 16% vs +3 (17% miss with a 1% floor). CC's 17% is probably the raw miss figure. Paladin tanks with unified hit only need the 8% melee cap. Spell hit past 8% helps only Judgements/Exorcism-type spells on the spell table.
- Expertise caps at 10 rating per 1%: 65 rating for dodge, 140 for parry.
- Defense cap at 1 rating = 1 skill: 140 defense from gear and talents over the 300 base reaches 440.

### Gaps
- Nothing confirms whether the 0.2%-per-level reduction to your avoidance from higher-level attackers matches Classic (0.04% × 5 = 0.2%, consistent). No source contradicts it.
- The armor constant at level 63 (5755 vs 7285) is unresolved. Read `C_PaperDollInfo.GetArmorEffectiveness(armor, 63)` live.

---

## 4. Live API functions on the Forever client (1.60.x) and what they return

### Takeaway
Forever runs on the modern engine, with retail-style C_ namespaces and Secret Values. The classic stat APIs are there, and warcraft.wiki.gg lists several with a "Forever 1.60.1" flavor row. An addon can read every conversion above live instead of hard-coding it. The key functions are `GetCombatRatingBonusForCombatRatingValue` (rating → %), `UnitHPPerStamina`, `GetExpertise`, `GetCritChanceFromStat`, `GetSpellCritChanceFromStat`, `GetDodgeChanceFromAttribute`, `GetAttackPowerForStat`, `GetManaRegenFromSpirit`, `UnitDefenseSkill` and `C_PaperDollInfo.GetArmorEffectiveness`. All can return secret values in restricted combat.

### Cited Findings
- `ratingBonus = GetCombatRatingBonus(ratingIndex)` returns the bonus in percent (e.g. 5.13452). It is tagged `SecretWhenUnitStatsRestricted`. CR indices: 1 CR_WEAPON_SKILL (removed in 6.0.2), 2 CR_DEFENSE_SKILL, 3 CR_DODGE, 4 CR_PARRY, 5 CR_BLOCK, 6 CR_HIT_MELEE, 7 CR_HIT_RANGED, 8 CR_HIT_SPELL, 9 CR_CRIT_MELEE, 10 CR_CRIT_RANGED, 11 CR_CRIT_SPELL, 15 CR_RESILIENCE_CRIT_TAKEN, 16 CR_RESILIENCE_PLAYER_DAMAGE_TAKEN, 18/19/20 CR_HASTE_MELEE/RANGED/SPELL, 24 CR_EXPERTISE, 25 CR_ARMOR_PENETRATION, 26 CR_MASTERY. The stored page lists mainline, MoP Classic, BC Anniversary and Classic Era (stored copy from 2026-09-19; no Forever row seen). — [warcraft.wiki.gg API_GetCombatRatingBonus](https://warcraft.wiki.gg/wiki/API_GetCombatRatingBonus). Forever's game table has the same column order. — [WSF-gt](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/assets/db_inputs/basestats-forever/CombatRatings.txt)
- `ratingBonus = GetCombatRatingBonusForCombatRatingValue(ratingIndex, value)` converts any rating amount to its bonus and may return nil. The wiki lists **Forever 1.60.1 (build 69913)**. — [warcraft.wiki.gg](https://warcraft.wiki.gg/wiki/API_GetCombatRatingBonusForCombatRatingValue)
- `GetCombatRating(cr)` is used on Forever by BW together with `GetCombatRatingBonus` to get a per-point ratio. — BW Live.lua lines 112–119. SS reads hit as `GetCombatRatingBonus(CR_HIT_MELEE or 6) + GetHitModifier()`, ranged with `CR_HIT_RANGED or 7` + `GetRangedHitModifier`, and spell with `CR_HIT_SPELL or 8` + `GetSpellHitModifier()`, "as Forever's own sheet does (PaperDollFrame_SetHitChance)". — SS Libs/FrogLib/Tank.lua lines 100–116; the same rule is in the repo skill `.claude/skills/wow-forever-api/SKILL.md`
- `hp = UnitHPPerStamina(unit)`. The wiki lists **Forever 1.60.1 (70938)**, added in 1.60.1. — [warcraft.wiki.gg API_UnitHPPerStamina](https://warcraft.wiki.gg/wiki/API_UnitHPPerStamina)
- `mainhand, offhand, ranged = GetExpertise()` returns percentage points. The wiki lists **Forever 1.60.1**. "GetExpertisePercent … was merged into GetExpertise in Patch 5.0.4". — [warcraft.wiki.gg API_GetExpertise](https://warcraft.wiki.gg/wiki/API_GetExpertise). BW calls `GetExpertisePercent` first and falls back to `GetCombatRatingBonus(CR_EXPERTISE)` (BW Live.lua line 61). If GetExpertisePercent is absent on Forever, that path never fires.
- `dodgeChance = GetDodgeChanceFromAttribute()` takes no arguments and is `SecretWhenUnitStatsRestricted`. The wiki lists **Forever 1.60.1 (70938)**. — [warcraft.wiki.gg API_GetDodgeChanceFromAttribute](https://warcraft.wiki.gg/wiki/API_GetDodgeChanceFromAttribute). SS treats the return as a fraction of total dodge from current Agility, so per-point dodge = `value*100/agility`. — SS Stats.lua line 219, Tabs.lua lines 274, 380
- `GetCritChanceFromStat(2, agility)` and `GetSpellCritChanceFromStat(4, intellect)` are used by SS as fractions ("a fraction"), with per-point values found by differencing (`f(agi+n) − f(agi)`). — SS Stats.lua lines 208, 231; Tabs.lua lines 227, 268, 300 (the warcraft.wiki.gg page for GetCritChanceFromStat could not be fetched)
- `GetAttackPowerForStat(statIndex, value)` and `GetRangedAttackPowerForStat` give the client's own sum (observed `GetAttackPowerForStat(1, 28) = 56`). — SS Libs/FrogLib/Tank.lua lines 25–31; SS Stats.lua lines 186–191
- `GetManaRegenFromSpirit()` and `GetHealthRegenFromSpirit()` return per-second values. `GetManaRegen()` returns base and while-casting mana per second. — SS Stats.lua lines 233–238, 613–616
- `UnitDefenseSkill("player")` returns base and bonus. "`UnitDefense` doesn't exist." — repo skill `.claude/skills/wow-forever-api/SKILL.md`; SS Libs/FrogLib/Tank.lua lines 88–93; BW Live.lua lines 53–55
- `C_PaperDollInfo.GetArmorEffectiveness(armor, attackerLevel)` returns a fraction ("gave 24.20% for 372 armor at level 9, as its own sheet says"). — SS Libs/FrogLib/Tank.lua lines 143–152; repo skill SKILL.md. The wiki's version table does not list Forever (stored copy 2026-09-19), but the function works on the Forever client per SS. — [warcraft.wiki.gg](https://warcraft.wiki.gg/wiki/API_C_PaperDollInfo.GetArmorEffectiveness)
- Also used live on Forever by SS and BW: `GetShieldBlock()` (total block value; SS only reads it when `GetBlockChance() > 0`), `GetBlockChance`, `GetParryChance`, `GetDodgeChance`, `GetCritChance`, `GetRangedCritChance`, `GetSpellCritChance(school)`, `GetSpellBonusDamage(school)`, `GetSpellBonusHealing`, `GetMeleeHaste`, `UnitStat`, `UnitArmor`, `UnitAttackPower`, `GetGlancingBlowChance(skill, enemyDefense)` and `GetGlancingBlowPenalty` ("The released game works glancing blows out itself … as fractions"), `C_SkillInfo.GetSkillLineInfoByID` (weapon skill rank, modifier, maxRank). Event `COMBAT_RATING_UPDATE`. — SS Stats.lua, Tabs.lua, Libs/FrogLib/Tank.lua; BW Live.lua lines 56–76
- Globals SS reads with fallbacks: `STAMINA_BREAK` (20), `INTELLECT_BREAK` (20), `MANA_PER_INTELLECT` (15), `CR_*`. — SS Stats.lua lines 223–229
- Secret values: in combat, especially in instances, stats can be secret. Test with `issecretvalue(v)` and never do arithmetic on a secret. — repo skill SKILL.md; wiki pages tag GetCombatRatingBonus, GetExpertise and GetDodgeChanceFromAttribute `SecretWhenUnitStatsRestricted`

### Inferences
- Recommended live reads for an addon:
  - rating → %: `GetCombatRatingBonusForCombatRatingValue(CR_x, rating)`, else `GetCombatRatingBonus/GetCombatRating` (only when rating > 0), else the table in §1.
  - HP per Stamina: `UnitHPPerStamina("player")` (fallback 15, not 10).
  - Expertise %: `GetExpertise()`, not `GetExpertisePercent`.
  - Per-point crit/dodge from Agility: difference `GetCritChanceFromStat(2, a+1) − GetCritChanceFromStat(2, a)`, and `GetDodgeChanceFromAttribute()/agility`.
  - Per-point spell crit from Intellect: `GetSpellCritChanceFromStat(4, …)`.
  - AP per stat: `GetAttackPowerForStat`.
  - Armor DR vs a boss: `C_PaperDollInfo.GetArmorEffectiveness(armor, 63)`.
- Read these out of combat and cache them, since they may come back secret in combat.

### Gaps
- I found no Forever API documentation for GetCritChanceFromStat, GetSpellCritChanceFromStat, GetManaRegenFromSpirit, GetHitModifier, GetSpellHitModifier, GetShieldBlock, GetBlockChance or UnitDefenseSkill (the wiki fetch failed or wasn't attempted). Their presence rests on local addon code that runs on the client, wrapped in pcall with fallbacks, so it is strong but not definitive.
- Whether `GetExpertisePercent` exists on 1.60.x is unconfirmed. The wiki's merge note suggests it doesn't.
- Whether `STAMINA_BREAK`, `INTELLECT_BREAK` and `MANA_PER_INTELLECT` globals exist on Forever is unverified.
- No Blizzard patch note documents the 2026-12-01 Stamina change. The evidence is WSF's log analysis. I didn't search Blizzard's Forever hotfix notes.
