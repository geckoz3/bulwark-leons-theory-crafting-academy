# Simulate Forever stat weights, read conversions live

> **Correction (2026-12-10, after review).** An earlier version said WoWSims Forever had no Paladin weights and that only Protection had a sim page. Checked against the code (master 0bc8bf0): Holy, Protection and Retribution all have sim pages, and **Retribution ships two MIT weight sets** (Unsealed Wrath: per rating point, AP = 1: Str 2.4, Agi 1.91, Int 1.48, SP 1.95, Holy 1.59, hit 7.76, crit 2.74, haste 3.53, expertise 5.45, MH DPS 14.14; Holy Shock: hit 7.23, crit 3.0, expertise 4.81, SP 2.47). Per 1% that's hit 77.6, crit 38.4, expertise 54.5, within ~15% of Geared Forever read in the right unit (67, 37.8, 48). Protection Paladin, Holy Paladin, Mage, Warlock, Resto Druid and Resto Shaman ship no weights, but their pages compute them. Leon's Academy now uses the Unsealed Wrath weights for its Retribution goal.

No authoritative stat-weight set for WoW: Forever at level 60 is both openly licensed and up to date with the hotfixes. Blizzard publishes no weights, and the 1.60.x client exposes stat conversions but not weights. The conversions are settled, though. Forever's own CombatRatings game table is **flat at every level**: **10 rating per 1% hit, 14 per 1% crit (each shared by melee, ranged and spells), 10 haste, 10 expertise, 12 dodge, 15 parry, 5 block, and 1 defense rating per skill point**. On **2026-12-01**, Stamina went from 10 to **15 health per point**. Expertise is **10 rating per 1%**. The "2.5" in OneForAll's table is TBC's rating per expertise *point* (0.25%), and OneForAll's per-1% label for expertise is wrong. Numeric weights come from four lineages:
- **Geared Forever 1.4**: GPL-3.0, covers all 27 talent-tree specs, a hand-built model checked against guides, and the set OneForAll ships.
- **WoWSims Forever (WSF)**: MIT, sim pages for every spec, with shipped weights for 12 of them, including **Retribution** (Unsealed Wrath and Holy Shock), but none shipped for Protection or Holy Paladin, Mage, Warlock, Resto Druid or Resto Shaman (their pages can still compute weights).
- **timesaver.gg's Upgrade Finder**: proprietary, weights dated 2026-12-01.
- **GearQuest Forever, via Pawn Companion**: MIT wrapper; I did not retrieve its numbers.

For Protection Paladin, Geared Forever and timesaver agree within about 10% on hit, crit and haste. They disagree **2-3×** on dodge, parry and block, and nothing shows that either includes the **Dec 4/7 retune that raised Righteous Fury from 33% to 80% threat**. The differences come from five things: the objective being optimised, the gear point and caps, sim versus hand-tuning, units, and patch date. For an MIT addon like Bulwark, the clean and accurate route is to generate its own weights with WSF's built-in `statWeights` engine (MIT, already bundled). Do it per spec, per gear tier and per objective (threat, survival, DPS, healing). Apply caps from live stats, read conversions through the client APIs, and offer Pawn-string import/export. Use the GPL and proprietary sets only to cross-check.

## Forever's rating table is flat: 10 hit, 14 crit, 10 expertise per 1%

Forever stores secondary stats as ratings and shows them on items as percentages. WSF extracted the game's CombatRatings table, and it has the same row from level 1 to 79. The generated sim constants match it (`HitRatingPerHitPercent = 10`, `CritRatingPerCritPercent = 14`, `ExpertiseRatingPerExpertisePercent = 10`, `DodgeRatingPerDodgePercent = 12`, `ParryRatingPerParryPercent = 15`, `BlockRatingPerBlockPercent = 5`, `DefenseRatingPerDefenseLevel = 1`) ([WSF CombatRatings.txt](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/assets/db_inputs/basestats-forever/CombatRatings.txt); [WSF base_stats_auto_gen.go](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/base_stats_auto_gen.go)). Blizzard said at its BlizzCon deep dive that **hit and crit apply to melee, ranged and spells alike**, and that expertise replaces weapon skill on gear "similarly to how it did in The Burning Crusade" ([Method](https://www.method.gg/wow-classic/itemization-updates-in-world-of-warcraft-forever-expertise-spell-damage-more)). WSF has a unit test that checks 10 hit rating plus 14 crit rating gives exactly 1% each of physical hit, spell hit, physical crit and spell crit ([WSF rating_conversions_test.go](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/rating_conversions_test.go)).

**Expertise is 10 rating per 1%, not 2.5.** The item data shows it. Forever items carry expertise in values such as 5, 10, 12, 15 and 20, which match the "percent on items" display at 10 per 1%. At 2.5 per 1%, an ordinary item would give 4% (WSF `assets/database/db.json`, local analysis). WSF also tested it empirically in a log study. Hunter expertise read "10 rating to the point", and pets of owners with 1–2% expertise were dodged exactly as often as full expertise predicts ([WSF EV-0074](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/docs/evidence/EV-0074-hawk-level-30-stats-crit-hit-expertise.md)). Edgemaster's Handguards on Forever now read "+10 Expertise" plus a flat "+1 Axes Skill", so weapon skill is no longer a rating ([outof.games](https://outof.games/realms/forever/item/14551-edgemasters-handguards/)). OneForAll's `GEAR_RATING` has `exp=2.5` under a header that says ratings are "per 1 %" ([OneForAll GearWeights.lua](file:///mnt/user-data/uploads/AddOns/OneForAll/Data/GearWeights.lua)). 2.5 is TBC's level-60 rating per expertise *point* (0.25%), and that is still 10 rating per 1%. The weights behave consistently with per-point units, not per-1%. With per-point units, Arms expertise comes to 2.71 per rating against hit at 2.79, and Rogue expertise to 2.63 against hit at 2.71. WSF's simulated Rogue presets land in the same place (Combat expertise 2.55 against hit 2.42 per rating) ([WSF rogue presets](https://github.com/wowsims/forever/blob/master/ui/specs/rogue/dps/presets.ts)). Read as per-1%, expertise would be worth a quarter of hit for Arms and Retribution, which contradicts every guide that ranks expertise second. **So OneForAll's arithmetic per rating point is right and its per-1% label for expertise is wrong.** Anyone importing those numbers should treat `exp` as "per 0.25%". OneForAll's `resil=25` and `wskill=2.5` are TBC leftovers with no counterpart on Forever gear.

| Stat (level 60) | Forever rating per 1% | Cap or breakpoint vs level-63 boss | Live API |
|---|---|---|---|
| Hit (melee = ranged = spell) | **10** | 8% single-wield melee; spell 16% (17% miss with a 1% floor) | `GetCombatRatingBonus(CR_HIT_MELEE)` + `GetHitModifier()` |
| Crit (melee = ranged = spell) | **14** | none | `GetCombatRatingBonus(CR_CRIT_MELEE)` |
| Haste (all) | **10** | none (rare on gear) | `GetCombatRatingBonus(CR_HASTE_MELEE)` |
| Expertise | **10** (2.5 = one 0.25% point) | 6.5% (65 rating) stops dodges; 14% (140) stops parries | `GetExpertise()` (returns %) |
| Defense | **1 rating = 1 skill**; +0.04% miss/dodge/parry/block and −0.04% crit taken per point | 440 (crit immunity); 435 vs level 62 | `UnitDefenseSkill("player")` |
| Dodge | **12** | crush-proof at 102.4% miss+dodge+parry+block | `GetDodgeChance()` |
| Parry | **15** | same | `GetParryChance()` |
| Block chance | **5** | same | `GetBlockChance()` |
| Armor penetration | 10 (game table; flat/percent behaviour unresolved) | — | `GetCombatRatingBonus(CR_ARMOR_PENETRATION)` |

The caps come from WSF's attack table against a level-63 target. Your skill of 300 against its defense of 315 gives **8% miss, 6.5% dodge, 14% parry and 40% glancing**. Its spell miss chance is 4/5/6/17% against level +0 to +3 ([WSF target.go](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/target.go)). ConquestCapped gives the same 8%, 6.5%, 14%, 440 and 102.4% thresholds, and says Defense gear must supply 120 once Anticipation 5/5 adds 20 to the base of 300 ([ConquestCapped Prot](https://conquestcapped.com/guides/wow-forever/wow-forever-protection-paladin-stat-priority/)). Warcraft Tavern gives a 9% melee miss and a 16% spell miss instead ([Warcraft Tavern stats](https://www.warcrafttavern.com/forever/guides/stats/)). The StatSheet addon reproduces Forever's own `PaperDollFrameStats.lua`. Its table has a raw 9.0% miss at +3, and it notes that "Forever's own hit tooltip rounds the raid boss figure to 8%". It also applies a 1% unresistible spell floor, which makes the spell cap 16% ([StatSheet Tank.lua](file:///mnt/user-data/uploads/AddOns/StatSheet/Libs/FrogLib/Tank.lua)). The best reading is the Classic Era one: the raw miss is 9%, but the first 1% of hit is suppressed, so **8% hit is the effective melee cap and 16% the spell cap**. ConquestCapped's 17% is probably the raw miss figure. One question stays open: the armor constant against level 63. WSF uses 5,755 (75% at about 17,265 armor, which Warcraft Tavern matches), while ConquestCapped uses Classic 1.12's 7,285 ([WSF spell_resistances.go](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/spell_resistances.go); [ConquestCapped Prot](https://conquestcapped.com/guides/wow-forever/wow-forever-protection-paladin-stat-priority/)). Only `C_PaperDollInfo.GetArmorEffectiveness(armor, 63)` can settle it.

### Attributes: Stamina is the one Forever changed

WSF fitted health to Stamina for 302 level-60 players in 59 Warcraft Logs reports. It found that **the server changed health per Stamina from 10 to 15 on 2026-12-01 at about 21:40 UTC**. One warrior's maximum health went from 7,128 to 9,638 mid-session ([WSF EV-0245](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/docs/evidence/EV-0245-stamina-health-pet-health-and-base-health-costs.md)). The first 20 Stamina still give 1 health each, and pets stay at 10. Spirit regen uses a new formula that does not depend on class: Spirit/4 mana per second up to 50 Spirit, then 6.25 + Spirit/8 above that ([WSF EV-0253](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/docs/evidence/EV-0253-spirit-mana-regen-below-and-above-50-spirit.md)). The other conversions match Classic Era. Intellect gives 15 mana after the first 20, and Agility gives 2 armor for every class ([WSF mana.go](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/mana.go); [WSF character.go](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/character.go)). Shield users get 1 block value per 20 Strength. WSF subtracts 1 from it, and no other source does.

| Class | Agi per 1% melee crit | Agi per 1% dodge | Base dodge | Int per 1% spell crit | AP per Str | AP per Agi (melee / ranged) |
|---|---|---|---|---|---|---|
| Warrior | 20.0 | 20.0 | 0 | — | 2 | 0 / 1 |
| Paladin | 19.8 | 19.8 | 0.7% | 59.9 | 2 | 0 / 0 |
| Hunter | 52.9 | 26.5 | 0 | 60.6 | 1 | 1 / 2 |
| Rogue | 29.0 | 14.5 | 0 | — | 1 | 1 / 1 |
| Priest | 20.0 | 20.0 | 3% | 59.5 | 1 | 0 / 0 |
| Shaman | 19.7 | 19.7 | 1.7% | 59.2 | 2 | 0 / 0 |
| Mage | 19.5 | 19.5 | 3.2% | 59.5 | 1 | 0 / 0 |
| Warlock | 20.0 | 20.0 | 2% | 60.6 | 1 | 0 / 0 |
| Druid | 20.0 | 20.0 | 0.9% | 59.9 | 2 | 1 in Cat Form / 0 |

The crit, dodge and base-dodge values come from Forever's game tables as WSF extracted them ([WSF base_stats_auto_gen.go](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/base_stats_auto_gen.go); [WSF base_stats.go](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/base_stats.go)). The AP rules come from Warcraft Tavern ([Warcraft Tavern stats](https://www.warcrafttavern.com/forever/guides/stats/)). The Paladin's 2 AP per Strength is also in the sim code ([WSF paladin.go](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/paladin/paladin.go)), and StatSheet records a live `GetAttackPowerForStat(1, 28) = 56`. **Spell crit per Intellect is the one real conflict.** The game table gives about 60 Int per 1%, which method.gg's 60 and Icy Veins' Disc figure of 59.2 support. ConquestCapped's 54 comes from Classic formulas, which it says are "not confirmed by an in-game test yet" ([ConquestCapped Prot](https://conquestcapped.com/guides/wow-forever/wow-forever-protection-paladin-stat-priority/); [Icy Veins Disc](https://www.icy-veins.com/wow-forever/discipline-priest-healer-pve-stat-priority)).

### The client exposes every conversion, but no weights

Forever runs on the modern engine. warcraft.wiki.gg lists "Forever 1.60.1" rows for `GetCombatRatingBonusForCombatRatingValue` (converts any rating amount to its percent), `UnitHPPerStamina`, `GetExpertise` and `GetDodgeChanceFromAttribute` ([wiki: GetCombatRatingBonusForCombatRatingValue](https://warcraft.wiki.gg/wiki/API_GetCombatRatingBonusForCombatRatingValue); [wiki: UnitHPPerStamina](https://warcraft.wiki.gg/wiki/API_UnitHPPerStamina); [wiki: GetExpertise](https://warcraft.wiki.gg/wiki/API_GetExpertise)). StatSheet and Bulwark both call more functions live on the Forever client: `GetCritChanceFromStat`, `GetSpellCritChanceFromStat`, `GetAttackPowerForStat`, `GetManaRegenFromSpirit`, `UnitDefenseSkill` (`UnitDefense` does not exist) and `C_PaperDollInfo.GetArmorEffectiveness` ([StatSheet Stats.lua](file:///mnt/user-data/uploads/AddOns/StatSheet/Stats.lua); [Bulwark Live.lua](file:///home/claude/bulwark-leons-theory-crafting-academy/addon/Bulwark/Live.lua)). `GetCombatRatingBonus`, `GetExpertise` and `GetDodgeChanceFromAttribute` are tagged `SecretWhenUnitStatsRestricted`, so you should read them out of combat and cache them ([wiki: GetCombatRatingBonus](https://warcraft.wiki.gg/wiki/API_GetCombatRatingBonus)). Three details matter for Bulwark right now:
- `hpPerStamina()` in Bulwark's Live.lua falls back to **10**, and has been stale since December 1 ([Bulwark Live.lua](file:///home/claude/bulwark-leons-theory-crafting-academy/addon/Bulwark/Live.lua)).
- Its expertise read tries `GetExpertisePercent` first. That function was merged into `GetExpertise` in 5.0.4 and probably does not exist on 1.60.x.
- Its rating fallbacks (10/10/14/12/15/5) are correct.

## Two Paladin weight sets agree on offence and split on avoidance

For Protection and Holy, only two independent numeric Paladin weight sets exist (Retribution has a third, WoWSims Forever's; see the correction at the top). The first is Geared Forever 1.4 (GPL-3.0), which OneForAll's `GearWeights.lua` carries unchanged. The second is timesaver.gg's rounded Upgrade Finder weights, dated 2026-12-01 and checked after the 8–9 Dec hotfixes ([OneForAll THIRD_PARTY_LICENSES.txt](file:///mnt/user-data/uploads/AddOns/OneForAll/THIRD_PARTY_LICENSES.txt); [timesaver Prot](https://timesaver.gg/guides/wow-forever/paladin/protection/stats)). WSF's Protection UI ships `epWeights: []`, with Strength as the reference stat and a single soft cap at **5.6% reduced crit taken**, which is Defense 440. WSF has sim pages for Holy and Retribution too; Retribution ships two weight sets (Unsealed Wrath and Holy Shock), Holy ships none ([WSF Prot Paladin spec.ts](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/ui/specs/paladin/protection/spec.ts)). In the tables below, rating stats are **per 1%**, Defense is per skill point and everything else is per point. I rescaled Geared Forever Protection to Spell Power = 1 (dividing by 0.9) so it can be compared with timesaver.

### Protection: threat and survival in one blended number

| Stat | GF 1.4 raw | GF 1.4 (SP = 1) | timesaver (SP = 1) |
|---|---|---|---|
| Hit, per 1% to 8% | 17 | 18.9 | 21 |
| Crit, per 1% | 10.78 | 12.0 | 12 |
| Haste, per 1% | 6.3 | 7.0 | 7 |
| Expertise | 2.5 per 0.25% point | 11.1 per 1% | 15 per 1% to 6.5%; 7.5 per 1% from 6.5% to 14% |
| Dodge / Parry, per 1% | 5.6 / 5.04 | 6.2 / 5.6 | 15 / 15 |
| Block chance, per 1% | 3.92 | 4.4 | 8 |
| Stamina | 1.5 | 1.67 | 2 |
| Defense, per skill | 0.947 | 1.05 | 1.5 |
| Spell Power / Holy damage | 0.9 / 0.9 | 1 / 1 | 1 (Healing 0.3) |
| Agility / Strength | 0.587 / 0.35 | 0.65 / 0.39 | 0.5 / 0.4 |
| Intellect | 0.55 | 0.61 | 0.1 |
| Block value / Armor | 0.4 / 0.077 | 0.44 / 0.086 | 0.3 / 0.05 |
| Weapon DPS (main hand) | 2 | 2.2 | 3 |
| AP | 0.175 | 0.19 | — |
| Licence | GPL-3.0 | | proprietary (no licence stated) |

Sources: [OneForAll GearWeights.lua](file:///mnt/user-data/uploads/AddOns/OneForAll/Data/GearWeights.lua) (Paladin raid table, lines 117–119) and [timesaver Prot](https://timesaver.gg/guides/wow-forever/paladin/protection/stats).

**Hit, crit and haste agree almost exactly**, which suggests the two share a threat model. Timesaver values dodge and parry **2.4–2.7×** higher, block chance 1.8× higher and Defense 1.4× higher, so it leans toward survival. Timesaver says outright that its weights "blend threat and survival". Geared Forever does not say what it optimises. Geared Forever values Intellect six times higher, which fits Forever's Divine Intellect (a Protection tier-1 talent, +10% Int) and Shield Specialization's mana return ([WSF talents_protection.go](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/paladin/talents_protection.go)). Once expertise is read in the right unit, it closes from a 5× gap to 1.35×.

The text guides agree on the core of the ranking: **Defense to 440, then Stamina, then hit (8%), expertise (6.5%) and spell power as the threat stats** ([method.gg Prot](https://www.method.gg/wow-forever/class-guides/protection-paladin/bis-gear-and-stats); [ConquestCapped Prot](https://conquestcapped.com/guides/wow-forever/wow-forever-protection-paladin-stat-priority/)). Timesaver's balanced list is the exception: it puts Spell Power above Defense. It also publishes separate defensive and offensive lists ("Stamina > Defense to 440 > Armor > Agility" and "Spell Power > Hit 8% > Expertise 6.5% > Crit"). These are the closest any source comes to separate survival and threat profiles ([timesaver Prot](https://timesaver.gg/guides/wow-forever/paladin/protection/stats)). Nobody has published separate numeric threat and survival weights. WSF can compute TPS, DTPS, TMI and chance-of-death weights separately, but it ships none for Paladins.

### Retribution, Holy and Shockadin

| Retribution (AP = 1) | GF 1.4 | timesaver | Holy (Healing = 1) | GF 1.4 | timesaver |
|---|---|---|---|---|---|
| Hit, per 1% to 8% | 67 | 47 | Crit, per 1% | 8.4 | 8 |
| Crit, per 1% | 37.8 | 27 | Healing / SP | 1 / 1 | 1 / 1 |
| Haste, per 1% | 34 | unscored | Intellect | 0.95 | 0.60 |
| Expertise | 12 per 0.25% (48 per 1%) | unscored | MP5 | 0.5 | 1 |
| Weapon DPS | 14.7 (+5 speed) | 14 | Spirit | 0.52 | 0.30 |
| Strength | 2.2 | 2 | Haste, per 1% | 4 | unscored |
| Agility | 1.9 | 1.3 | Stamina | 0.1 | 0.25 |
| SP / Holy damage | 1.7 | 1.5 | Armor | 0.003 | 0.002 |
| Intellect | 1.3 | 1.1 | Wand DPS | — | 1 |
| Stamina / Armor | 0.3 / 0.01 | 0.25 / 0.01 | | | |

Sources: [OneForAll GearWeights.lua](file:///mnt/user-data/uploads/AddOns/OneForAll/Data/GearWeights.lua); [timesaver Ret](https://timesaver.gg/guides/wow-forever/paladin/retribution/stats); [timesaver Holy](https://timesaver.gg/guides/wow-forever/paladin/holy/stats).

**Geared Forever rates Retribution hit and crit about 40% higher** than timesaver, and it scores expertise and haste, which timesaver leaves out. Yet timesaver's own priority text puts "Hit 8% > Expertise 6.5%" first, so its Upgrade Finder ignores a stat its guide ranks second. method.gg and ConquestCapped both rank "Hit > Expertise > Spell Power > Strength > Intellect > Crit". The Holy Shock build on Icy Veins raises crit and spell power ([method.gg Ret](https://www.method.gg/wow-forever/class-guides/retribution-paladin/bis-gear-and-stats); [ConquestCapped Ret](https://conquestcapped.com/guides/wow-forever/wow-forever-retribution-paladin-stat-priority/); [Icy Veins Ret](https://www.icy-veins.com/wow-forever/retribution-paladin-melee-dps-pve-stat-priority)). Intellect is high for Retribution because of Forever's **Champion of the Light**, which adds up to 60% of Intellect as spell damage. At 5/5, 1 Int is worth about 0.6 SP, and that explains Geared Forever's Int weight of 1.3 ([WSF talents_retribution.go](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/paladin/talents_retribution.go)). For Holy, the two sets agree on Healing > Int > Crit, which matches method.gg, ConquestCapped and Icy Veins ([method.gg Holy](https://www.method.gg/wow-forever/class-guides/holy-paladin/bis-gear-and-stats); [ConquestCapped Holy](https://conquestcapped.com/guides/wow-forever/wow-forever-holy-paladin-stat-priority/)). They differ on Int and Spirit. Timesaver leaves haste unscored, which is reasonable: haste "is not widely available yet", and WSF's item database has exactly one haste item ([Warcraft Tavern stats](https://www.warcrafttavern.com/forever/guides/stats/)).

**No source publishes numeric Shockadin weights.** Geared Forever and OneForAll have only the three talent trees, and timesaver's Shockadin page has no stat list. Pawn Companion says it has a Shockadin scale, but its values were not retrieved ([timesaver Shockadin](https://timesaver.gg/guides/wow-forever/paladin/builds/shockadin); [Pawn Companion](https://www.curseforge.com/projects/1792442)). ConquestCapped's ordering, updated 8 December, is the best available. For PvE it is hit to cap, spell damage, Intellect, Strength, crit, Agility, and it says the first three sit "within 10 to 20 DPS" of each other in level-60 sims. It advises reaching a 3,500 mana pool before stacking spell damage over Intellect, and notes that Divine Precision 2/2 gives 8% Holy spell hit ([ConquestCapped Shockadin](https://conquestcapped.com/guides/wow-forever/shockadin-paladin-stat-priority/)).

## Four weight lineages cover the other 25 specs, with holes for casters and healers

Geared Forever is the only source with level-60 numbers for every spec. Its `raid` tables are reproduced below with the reference stat noted. Hit, crit and haste are per 1%, expertise is per 0.25% point (see above), Defense is per skill and the rest are per point ([OneForAll GearWeights.lua](file:///mnt/user-data/uploads/AddOns/OneForAll/Data/GearWeights.lua)). All are **GPL-3.0**.

| Spec (ref = 1) | Hit | Crit | Haste | Exp | Primary stats | Other |
|---|---|---|---|---|---|---|
| Arms (AP) | 27.94 | 33.26 | 19.66 | 6.775 | Str 2, Agi 1.683, Sta 0.3 | MH DPS 14, speed 5 |
| Fury (AP) | 26.3 | 34.78 | 18.14 | 6.377 | Str 2, Agi 1.759 | MH 14, OH 8.68 |
| Prot Warrior (Sta 1.5 top) | 13.8 | 7.84 | 4.8 | 4.6 | Sta 1.5, Agi 0.57, Str 0.45 | Def 0.847, dodge 5.6, parry 5.04, block 3.36, BV 0.45, AP 0.225 |
| BM Hunter (AP = RAP) | 46.96 | 43.2 | 19.44 | 5.94 | Agi 2.837, Int 1.3 | Ranged DPS 14 |
| MM Hunter | 46.96 | 46.2 | 28.51 | 4.86 | Agi 2.959, Int 1.5 | Ranged DPS 14.7 |
| SV Hunter | 46.96 | 46.2 | 30.24 | 8.1 | Agi 3.25, Int 1.3, Str 1.1 | Ranged 7, MH 9.8, RAP 0.5 |
| Assassination (AP) | 27.12 | 26.08 | 17.01 | 6.576 | Agi 1.919, Str 1 | MH 14, OH 11.2 |
| Combat | 27.12 | 22.68 | 14.7 | 6.576 | Agi 1.802, Str 1 | MH 14, OH 9.38 |
| Subtlety | 27.12 | 24.95 | 17.01 | 6.576 | Agi 1.88, Str 1 | MH 14, OH 8.4 |
| Disc Priest (Heal = SP) | — | 7 | 4 | — | Int 0.75, Spi 0.8 | MP5 0.9 |
| Holy Priest | — | 7 | 4 | — | Int 0.92, Spi 0.8 | MP5 0.9 |
| Shadow (SP = Shadow) | 10.24 | 8.5 | 0.85 | — | Int 0.365, Spi 0.25 | Spell pen 0.3, MP5 0.3 |
| Elemental (SP) | 11.3 | 8.5 | 5.95 | — | Int 0.514 | Nature 0.9, Fire 0.25, MP5 0.4 |
| Enhancement (AP) | 25.94 | 28.08 | 15.4 | 6.291 | Str 1.95, Agi 1.445, Int 2 | SP/Nature 1.5, spell pen 1.46, MH 15.4 |
| Resto Shaman (Heal) | — | 11.2 | 4 | — | Int 0.75, Spi 0.65 | MP5 0.5 |
| Arcane (SP = Arcane) | 10.24 | 11.2 | 7.8 | — | Int 0.75, Spi 0.1 | Fire/Frost 0.15 |
| Fire (SP = Fire) | 10.24 | 11.2 | 6.8 | — | Int 0.513, Spi 0.3 | Spell pen 0.3 |
| Frost (SP = Frost) | 10.24 | 8.5 | 10.62 | — | Int 0.402 | Spell pen 0.3 |
| Affliction (SP = Shadow) | 10.24 | 10.92 | 5.525 | — | Int 0.510, Spi 0.3 | Spell pen 0.3 |
| Demonology | 10.24 | 8.5 | 5.525 | — | Int 0.510 | Fire 0.35, spell pen 0.55 |
| Destruction (SP) | 10.24 | 8.5 | 8.075 | — | Int 0.510 | Shadow 0.75, Fire 0.6 |
| Balance (SP) | 11.73 | 10.82 | 9.66 | — | Int 0.27 | Arcane 0.62, Nature 0.38, spell pen 1.98 |
| Feral Cat (AP = FAP) | 23.48 | 23.76 | 9.72 | 5.693 | Str 2.2, Agi 2.208 | MH 15.4 |
| Resto Druid (Heal) | — | 6.3 | 4 | — | Int 0.9, Spi 0.85 | MP5 0.7 |
| Feral Bear (Sta 1.8 top) | 8.2 | 6.02 | 4.3 | 5.3 | Sta 1.8, Str 0.58, Agi 0.52 | Def 1.05, dodge 1.56, armor 0.21 |

WSF is the only **MIT-licensed, simulation-measured** source. Its presets are **per rating point**, not per 1%, so a WSF hit weight of 2.4 equals 24 per 1% ([WSF feral_ep.ts](https://github.com/wowsims/forever/blob/master/ui/specs/druid/feral_ep.ts)). The table below gives the shipped presets.

| WSF preset (per rating point) | Values |
|---|---|
| Fury, Pre-BiS (AP = 1) | Str 2.2, Agi 1.7, Hit 1.69, Crit 2.26, Haste 1.76, Exp 2.35, ArP 0.39; MH 12.59, OH 2.66 |
| Arms, Pre-BiS | Str 2.2, Agi 1.76, Hit 5.03, Crit 2.32, Haste 1.29, Exp 1.57; MH 16.71 |
| Prot Warrior, Balanced | Sta 1.15, Str 0.63, Agi 0.58, Exp 2.06, Def 0.41, BV 0.8, Crit 0.43, Hit 0.04, Dodge 0.11, Parry 0.13, Block 0 |
| Rogue, Combat Sinister (AP = 1) | Agi 1.96, Str 1.1, Hit 2.42, Exp 2.55, Crit 1.7, Haste 1.72; MH 10.57, OH 2.93 |
| Rogue, Assassination | Agi 2.06, Hit 2.8, Exp 2.77, Crit 2.02, Haste 1.93; MH 8.44, OH 4.16 |
| Hunter, Weave (Agi = 1) | Hit 1.43, Crit 0.83, Exp 0.64, Haste 0.52, Int 0.44, Str 0.22; MH 2.93, Ranged 1.63 |
| Shadow (SP = 1) | Hit 1.2, Crit 0.99, Spell pen 2.49, Int 0.26, Haste −0.09 |
| Holy Priest, Raid Healing (Heal = 1) | Crit 0.23, Haste 0.48, Int 0.3, Spi 0.25, MP5 0.6 |
| Disc, Single Target | Crit 0.7, Haste 0.15, Int 0.2, Spi 0.15, MP5 0.4 |
| Elemental (SP = 1) | Hit 1.18, Crit 0.61, Haste 1.23, Spell pen 1.81, Nature 0.69, Fire 0.31, Int 0.19 |
| Enhancement, Pre-BiS (AP = 1) | Str 2.2, Agi 1.54, Int 2.21, Hit 7.7, Exp 5.02, Crit 2.91, Haste 2.52, SP 1.38 |
| Balance, Pre-BiS (SP = 1) | Hit 1.15, Crit 0.72, Haste 1.0, Arcane 0.62, Nature 0.38, Int 0.23 |
| Feral Bear (composite) | Sta 1.11, Exp 2.15, Def 1.87, Hit 0.73, Str 0.46, Agi 0.44, Dodge 0.22, Armor 0.20 |

Sources: [warrior](https://github.com/wowsims/forever/blob/master/ui/specs/warrior/dps/presets.ts), [prot warrior](https://github.com/wowsims/forever/blob/master/ui/specs/warrior/protection/presets.ts), [rogue](https://github.com/wowsims/forever/blob/master/ui/specs/rogue/dps/presets.ts), [hunter](https://github.com/wowsims/forever/blob/master/ui/specs/hunter/dps/presets.ts), [priest DPS](https://github.com/wowsims/forever/blob/master/ui/specs/priest/dps/presets.ts), [priest healer](https://github.com/wowsims/forever/blob/master/ui/specs/priest/healer/presets.ts), [elemental](https://github.com/wowsims/forever/blob/master/ui/specs/shaman/elemental/presets.ts), [enhancement](https://github.com/wowsims/forever/blob/master/ui/specs/shaman/enhancement/presets.ts), [balance](https://github.com/wowsims/forever/blob/master/ui/specs/druid/balance/presets.ts), [bear](https://github.com/wowsims/forever/blob/master/ui/specs/druid/feralbear/ep.ts).

**WSF ships empty weights for Mage, Warlock, Resto Druid and Resto Shaman**, and only empty defaults for healer Priest, though it offers four selectable presets there ([WSF mage spec.ts](https://github.com/wowsims/forever/blob/master/ui/specs/mage/dps/spec.ts); [WSF warlock spec.ts](https://github.com/wowsims/forever/blob/master/ui/specs/warlock/dps/spec.ts)). Where both sources exist, Balance is nearly identical: Arcane 0.62 and Nature 0.38 in both, hit 1.15 vs 1.17 per rating. Feral Cat and Rogue agree on order. They diverge sharply on three things:
- **Spell penetration**: Shadow 2.49 in WSF vs 0.3 in Geared Forever, and Elemental 1.81 vs 0.3.
- **Healer Intellect**: 0.2–0.35 in WSF vs 0.75–0.92.
- **Hit in Prot Warrior and Arms**, explained in the next section.

Timesaver covers more specs with proprietary numbers, for example Arms (hit 47 and crit 27 per 1% in AP) and Arcane (hit 12 and crit 10 per 1% in SP), and leaves expertise, haste and spell pen unscored ([timesaver Arms](https://timesaver.gg/guides/wow-forever/warrior/arms/stats); [timesaver Arcane](https://timesaver.gg/guides/wow-forever/mage/arcane/stats)). Classic Era weights do not carry over to any spec. Forever adds expertise and rating-based haste. It also reworks Mage (Frostfire Bolt, an Arcane Blast that buffs every Mage spell), Elemental (Lava Burst, Lightning Overload) and Resto Shaman (Riptide, Water Shield), and gives Enhancement a temporary tank role. None of the numeric sources model that tank role ([Icy Veins deep dive](https://www.icy-veins.com/wow-forever/news/stronger-identity-mixed-schools-for-mage-better-totems-for-shamans-wow-forever-class-deep-dives/)).

## Objective, gear point, method, units and patch date explain the disagreements

**Objective.** WSF's engine returns separate weight vectors for DPS, HPS, TPS, DTPS, TMI and chance of death ([WSF api.proto](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/proto/api.proto)). Any tank number is therefore a chosen blend. The Prot Warrior presets are "0.6 x the threat weights (Strength = 1) plus 1.15 x the TMI weights (Stamina = 1)". Feral Bear is "DPS + 0.0303848×DTPS reduction + 25.4540×TMI reduction" ([WSF prot warrior presets](https://github.com/wowsims/forever/blob/master/ui/specs/warrior/protection/presets.ts); [WSF bear ep.ts](https://github.com/wowsims/forever/blob/master/ui/specs/druid/feralbear/ep.ts)). SimGear adds a "fading survival layer" ([OneForAll THIRD_PARTY_LICENSES.txt](file:///mnt/user-data/uploads/AddOns/OneForAll/THIRD_PARTY_LICENSES.txt)). Timesaver "blends threat and survival", and Geared Forever does not say what it optimises. Change the blend coefficients and dodge can go from 5 to 15 per 1% with nothing else changed. That is exactly the Protection Paladin gap.

**Gear point and caps.** A weight is a local derivative at one gear set, and it falls to zero at a cap. WSF weighs hit and expertise "above baseline only", because "a run below the baseline near one measures points the player already has and overstates the next ones" ([WSF statweight.go](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/statweight.go)). Its Prot Warrior hit weight is 0.04–0.07, measured past the 8% cap, against 1.38 per rating in Geared Forever. Its Arms Pre-BiS hit is 5.03 per rating, measured below the cap, against 2.79. Same spec, different gear, different expertise: the Offensive set gives 3.55 and the Balanced set 2.06. None of the static sets says which gear it assumes.

**Method.** Geared Forever's author says its weights were "checked against Icy Veins, Warcraft Tavern, Mobalytics and Wowhead", and where those disagree "it goes with what most of them say" ([CurseForge Geared Forever](https://www.curseforge.com/projects/1741641)). It is a hand-built guide consensus, and several of those guides were written in the October beta and labelled provisional. Mobalytics' Protection guide even ranks Strength and Agility above Intellect with no caps ([Mobalytics Prot](https://mobalytics.gg/wow-forever/classes/protection-paladin-guide)). SimGear says its level-60 weights come from "thousands of fights for each spec" on MythicSim and that its leveling weights are hand-tuned. It still shows no healer percentage "until healing can be simmed accurately" ([CurseForge SimGear Forever](https://www.curseforge.com/projects/1754471)). OneForAll switched weight sources three times in about two months and added hand overrides such as "Protection Paladin Block Value", which shows how unstable these numbers still are.

**Units.** Some sources quote per rating point, some per 1%, some per 0.25% expertise point, with reference stats of AP, SP, Strength, Agility or Healing. Mixing these produces false gaps of 10–20×. The expertise label is the clearest case: it makes Geared Forever look 5× below timesaver on Protection expertise when the real gap is 1.35×.

**Forever changes and hotfix dates.** Weights built before 2026-12-01 undervalue Stamina by a third (15 health instead of 10). Old guides (Icy Veins Prot, method.gg Ret) still say 10. The Dec 4 and Dec 7 class tuning changed Protection Paladin a lot ([Warcraft Tavern tuning](https://warcrafttavern.com/forever/news/hunter-nerfs-rogue-buffs-wow-forever-class-tuning-for-december-4-7); [Blizzard forums, Dec 7 hotfixes](https://us.forums.blizzard.com/en/wow/t/2403040/20)):
- Righteous Fury went from **33% to 80% threat**, roughly a 1.35× multiplier on all threat.
- Seal of Fury, Judgement of Fury and Holy Shield damage fell about 18%.
- Seal of Fury now turns **100% of its damage into an absorb** (was 50%).
- Improved Righteous Fury went to 4/8/12% damage reduction.

These changes make threat easier to hold, so survival stats should gain relative value. Because Seal of Fury now feeds an absorb, hit and spell power also contribute to survival. WSF already models RF at 80% and merged a Dec 9 hotfix database at commit 32522a2 ([WSF righteous_fury.go](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/paladin/righteous_fury.go)). Geared Forever 1.4 is dated Dec 9, but its page lists item-data updates only through November 17. Timesaver's weights are dated December 1. Classic-formula leftovers cause errors of their own: 54 Int per crit, 7,285 armor, a 9% melee and 17% spell hit cap.

| Source | Method | Objective | Currency | Licence | Trust it for |
|---|---|---|---|---|---|
| In-game APIs | Live client values | none (conversions only) | Always current | Blizzard API (call, don't copy) | **All conversions and caps** |
| WoWSims Forever | Paired Monte Carlo finite differences, with standard deviations | DPS/HPS/TPS/DTPS/TMI/death, blendable | Commit 32522a2, Dec 10, includes Dec 9 hotfix | **MIT** + requested user-visible link | **Mechanics, game tables, generating weights**; DPS and tank presets where shipped |
| Geared Forever 1.4 | Hand-built model, guide majority | Unstated | v1.4 Dec 9; items to Nov 17 | GPL-3.0 | Coverage cross-check (27 specs, level curves) |
| SimGear Forever 0.19.3 | MythicSim at 60, hand-tuned below | Output + survival layer | Dec 8 | Code MIT; weight data GPL-3.0-or-later | Cross-check (numbers not retrieved) |
| OneForAll | Container for GF numbers | — | GF 1.4 | GPL-3.0-or-later | Reading GF in machine form (fix the exp label) |
| timesaver.gg | Upgrade Finder | Prot blends threat and survival | Weights Dec 1, text Dec 8–9 | Proprietary | Avoidance and survival cross-check |
| Pawn / Pawn Companion | Container; Companion uses GearQuest Forever | — | Dec 4 / Dec 9 | Pawn custom; Companion MIT, upstream unknown | **Pawn-string format** |
| method.gg, ConquestCapped, Icy Veins, Warcraft Tavern, Mobalytics | Hand-ordered lists | Mostly survival first | Oct beta to Dec 8 | Proprietary | Orderings and caps; prefer Dec-dated ones |
| Wowhead Forever | Community presets | Unstated | — | None stated | Nothing to embed ([Wowhead](https://www.wowhead.com/forever/help=stat-weighting)) |

## Bulwark should simulate its own MIT weights and read conversions live

WSF already contains what Bulwark needs. `StatWeightsRequest` takes a player, gear, encounter, the stats to weigh, a reference stat and a precision target (`ep_ci`). `StatWeightsResult` returns weights, EP and their standard deviations for each objective. These are exposed offline through the local server's `/statWeights` endpoint and through the WASM build's `statWeights` export. Bulwark already bundles that `lib.wasm` under MIT. The `wowsimcli` CLI has no stat-weights command ([WSF api.proto](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/proto/api.proto); [WSF statweight.go](https://github.com/wowsims/forever/blob/32522a2dbc7c1145a71bed2e805a659fd16454b4/sim/core/statweight.go); [Bulwark THIRD_PARTY.md](file:///home/claude/bulwark-leons-theory-crafting-academy/THIRD_PARTY.md)). The repo already generates `Data.lua` from `tools/` and `goals.json`, so the pipeline fits it naturally:
1. Add a build tool that runs `statWeights` for each registered spec. Use at least a pre-raid BiS gear tier and a raid gear tier per spec.
2. Store **separate TPS, DTPS/TMI, DPS and HPS vectors** with their standard deviations and the sim commit.
3. Let `goals.json` define the blends, for example "Threat", "Survival" and "Balanced" for Protection Paladin, following the documented Prot Warrior template of 0.6 × threat + 1.15 × TMI.
4. Write the result into `Data.lua` and `GOALDEF`.
5. Rerun whenever WSF merges a hotfix branch.

This gives Protection Paladin the separate threat and survival weights that no published source has, measured after the Righteous Fury retune.

Three limits need their own handling:
- **Healing.** The sim registers Holy Paladin, Resto Druid and Resto Shaman but ships no presets, and SimGear's warning about healing sims applies. Write a small analytic healer model in Bulwark's own tools and check its ordering against the guides. The model is healing = 1, crit through the 60-Int-per-1% table, and Int and Spirit through mana over a set fight length.
- **Specs without trees.** Shockadin, Enhancement Tank and Battle Mage need custom talent and APL presets in the sim.
- **Leveling.** Below level 60, the sim's targets and presets are weak, and both Geared Forever and SimGear hand-tune that range.

At runtime, weights must respect caps: a weight is a local derivative, and 8% hit or 440 Defense makes it zero. Bulwark should read hit, expertise and Defense through `Live.lua` and value each stat piecewise. Hit is worth its full weight up to 8% (16% for spell builds) and 0 after. Expertise is worth its pre-cap value to 6.5%, a lower value to 14%, then 0. Defense counts until 5.6% crit reduction. Rating-to-percent should come from `GetCombatRatingBonusForCombatRatingValue`, with the flat table as the fallback. Fix the Stamina fallback to 15 and read expertise from `GetExpertise()`.

For the user-editable weight editor, store weights **per rating point** internally, because items carry raw ratings. Show them per 1% in the editor, and put the unit and reference stat in every export. That removes the per-point versus per-1% ambiguity that tripped up OneForAll's expertise label. Make Pawn strings the import and export format: SimGear already accepts them, and they let players bring Geared Forever, timesaver or GearQuest scales themselves.

**Licensing.** WSF is MIT. Keep its copyright notice and honour its README's request for "a user visible link back to the original project", which Bulwark's THIRD_PARTY.md already does ([wowsims/forever](https://github.com/wowsims/forever)). Do **not** ship Geared Forever or SimGear numbers in an MIT addon. Their authors assert GPL on them: OneForAll credits "Copyright (C) 2026 Nathan" and ships the GPL text, and SimGear licenses its class weight files GPL-3.0-or-later ([OneForAll THIRD_PARTY_LICENSES.txt](file:///mnt/user-data/uploads/AddOns/OneForAll/THIRD_PARTY_LICENSES.txt)). Under US law the argument that "numbers are facts" is defensible. Facts are not copyrightable, and NYMEX v. ICE treated computed settlement prices as uncopyrightable facts subject to merger ([Emory Libraries](https://libraries.emory.edu/research/copyright/copyright-data); [US amicus brief, NYMEX v. ICE](https://www.Copyright.Gov/rulings-filings/briefs/new-york-mercantile-exch-inc-v-intercontinentalexchange-inc-497-f-3d-109-2d-cir-2007.pdf)). But a hand-curated table of per-spec, per-level judgments looks more like the protected "estimates" in CDN v. Kapes, and the EU's sui generis database right protects the investment regardless of originality. The FSF's statement that program output is generally not covered concerns generated output, not a curated table ([GNU GPL FAQ](https://www.gnu.org/licenses/gpl-faq.en.html)). The realistic risk is a takedown or a community dispute, not automatic relicensing, but the risk is unnecessary. Timesaver's numbers are proprietary and should not be copied either. Comparing your own sim output against these sets during development, without shipping them, carries little risk. Neither does letting users paste their own strings.

## Conclusion

The question "what are the accurate stat weights for Forever?" has no single answer. It has three layers, each with its own authority:
- **Conversions are facts the client reports.** Here Forever is now simpler than TBC: flat across levels, with hit and crit unified.
- **Mechanics are what WSF tracks** commit by commit through the hotfixes.
- **Weights are choices.** Each is a blend of objectives evaluated at a gear point, and every published set hides that choice.

For Protection Paladin, the most-cited numbers disagree mainly on how much they value not dying. All of them also predate or ignore a retune that more than doubled Righteous Fury's threat bonus. So the accurate weights for Bulwark are ones it computes against current mechanics, in the open, with the objective visible to the player.

Two loose ends deserve a quick in-game check before shipping:
- **Expertise.** Confirm with `GetCombatRatingBonus(CR_EXPERTISE)` on a 10-expertise item. Everything except a screenshot says it reads 1%.
- **Spell crit and armor.** Confirm spell crit per Intellect and armor effectiveness against level 63 through the live APIs.

Anyone who reuses OneForAll-format tables should also know that `exp` means 0.25%, not 1%. That one unit label accounts for the largest apparent disagreement among the sources.
