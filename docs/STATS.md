# Forever stats: conversions, caps, API calls, keys

One chart for every number Leon's Academy shows or weighs: WoW Forever 1.60.x, level 60, against a level 63 raid boss
unless it says otherwise. Forever's rating table is flat (the same at every level), and hit and crit ratings count for
melee, ranged and spells alike. **Read numbers live through `Live.lua`; the constants here are fallbacks and checks.**
Last checked 2026-12-10 (WoWSims Forever master 0bc8bf0, StatSheet's calls on the live client, warcraft.wiki.gg).

## Ratings and caps

| Stat | Item key | Rating per 1% | Cap vs level 63 | Live call (client) | `Live.read` field | Weight keys |
|---|---|---|---|---|---|---|
| Hit (melee = ranged = spell) | `hi` (%) | 10 | 8% melee and ranged (raw 9%, the first 1% is free); 16% spell (17% raw, 1% never lands); dual-wield white hits 27% (8% + 19%) | `GetCombatRatingBonus(CR_HIT_MELEE)` + `GetHitModifier()`; ranged: `CR_HIT_RANGED` + `GetHitModifier()`; spell: `CR_HIT_SPELL` + `GetSpellHitModifier()` | `hit`, `rangedHit`, `spellHit` | `hi` to the cap, `hi2` to the dual-wield cap (dual-wield goals), then 0 |
| Crit | `cr` (%) | 14 | none (boss crit cap: 100 − 40 glance − miss − dodge, white hits) | `GetCritChance()`, `GetSpellCritChance(2)` | `mcrit`, `scrit` | `cr` |
| Haste | none yet | 10 | none | `GetMeleeHaste()`, `GetCombatRatingBonus(CR_HASTE_MELEE)` | (sheet) | — |
| Expertise | `ex` (%) | 10 (2.5 = one 0.25% point) | 6.5% no dodges; 14% no parries (front only) | `GetCombatRatingBonus(CR_EXPERTISE)`, then `GetExpertise()` | `ex` | `ex` to 6.5%, `ex2` to 14%, then 0 |
| Defense | `df` (points) | 1 rating = 1 skill | 440 crit immune (435 vs level 62); 5 × level + 125 | `UnitDefenseSkill("player")` → base, bonus (`UnitDefense` doesn't exist) | `def`, `defBase`, `defMod` | `df` to the target, `dfx` after |
| Dodge | `dg` (%) | 12 | uncrushable at 102.4% miss + dodge + parry + block | `GetDodgeChance()` (vs your level) | `dodgeSheet` | `dg` |
| Parry | `pa` (%) | 15 | same | `GetParryChance()` | `parrySheet` | `pa` |
| Block chance | `bl` (%) | 5 | same | `GetBlockChance()` | `blockSheet` | `bl` |
| Block value | `bv` | — | — | `GetShieldBlock()` | `bv` | `bv` |
| Armor | `ar`, `ba` | — | 75% reduction | `UnitArmor("player")`; reduction `C_PaperDollInfo.GetArmorEffectiveness(armor, 63)` (fraction) | `armor` | `ar`, `ba` |

**Dual wield** (WoWSims Forever `sim/core/spell_outcome.go`, `GetPhysicalMissChance`): with a weapon in each hand, auto
attacks (both hands) miss 19% more, so white hits cap at 27% vs a level 63 boss (25% vs 62). Specials, ranged attacks,
Heroic Strike and Cleave don't take the penalty: they cap at 8%. No talent or racial changes the 19% in Forever (Dual
Wield Specialization changes off-hand damage and rage). Who can: Warrior, Rogue, Hunter (`SpecCanDualWieldCapabilities`;
Shamans can't). Live: `UnitAttackSpeed("player")` gives an off-hand speed only while dual wielding (`Live.read` field
`dualWield`; `NS.DW_PENALTY = 19`).
**Ranged** uses the same table as melee (`target.go`: base miss 5% + 0.2% per point of skill gap when the gap is over 10,
0.1% otherwise, so 8% vs 63 and 6% vs 62), and its hit adds any ranged-only hit (WoWSims `RangedHitPercent`). Goals set `hitKind: "ranged"` to rank on ranged hit.

Each Defense point over 5 × your level: +0.04% each to miss, dodge, parry and block, −0.04% crit taken.
Each level the enemy has over you: −0.2% each to your miss, dodge, parry and block.
`GetCombatRatingBonus`, `GetExpertise` and `GetDodgeChanceFromAttribute` can be secret in combat: read through `Live.V`.

## Attributes (Paladin first)

| Stat | Item key | What a point gives | Live call | Notes |
|---|---|---|---|---|
| Stamina | `st` | first 20: 1 HP; then **15 HP** (10 before 2026-12-01) | `UnitHPPerStamina("player")` | pets stay at 10 |
| Strength | `sr` | Paladin, Warrior, Shaman, Druid 2 AP; others 1; 1 block value per 20 with a shield | `GetAttackPowerForStat(1, n)` | `GetAttackPowerForStat(1, 28) = 56` on a Paladin |
| Agility | `ag` | 2 armor; Paladin 19.8 per 1% crit and 19.8 per 1% dodge | `GetCritChanceFromStat(2, n)`, `GetDodgeChanceFromAttribute()` (both fractions) | Rogue 29.0 / 14.5, Hunter 52.9 / 26.5 |
| Intellect | `in` | first 20: 1 mana; then 15; Paladin 59.9 per 1% spell crit | `GetSpellCritChanceFromStat(4, n)` (fraction) | some guides say 54: Classic's formula, not Forever's table |
| Spirit | `sv` | mana and health regen out of the five-second rule | `GetManaRegenFromSpirit()`, `GetHealthRegenFromSpirit()` (per second; standing = 0.75 × sitting) | Forever's formula changes at 50 Spirit |
| Spell damage | `sp`, holy `hd`, arcane `ad`, fire `fd`, frost `frd`, nature `nd`, shadow `shd` | — | `GetSpellBonusDamage(2)` (school 2 holy … 7 arcane) | a school's damage adds to `sp` for that school only |
| Spell penetration | `spn` | lowers the target's resistance by that much | — | |
| Healing | `hl` | — | `GetSpellBonusHealing()` | |
| Mana per 5 | `mp` | — | `GetManaRegen()` → resting, casting (per second) | item key is `mp`; `h5` is health per 5 |
| Attack power | `ap` | 14 AP = 1 DPS | `UnitAttackPower("player")` | `ap` counts for melee and ranged; `rap` is ranged-only attack power, `fap` feral attack power (cat and bear forms) |
| Weapon DPS | `dps`, `odps`, `rdps` | the weapon's (min + max) / 2 / speed | `GetItemStats` `ITEM_MOD_DAMAGE_PER_SECOND_SHORT` | items carry `dps` (melee) or `rdps` (ranged); goals weight `dps` in the main hand, `odps` in the off hand |
| Percent bonuses | `rhi` ranged hit, `scr` spell crit, `fsk` feral combat skill | as written on the item | — | WoWSims' pseudo stats; an item's "+1% crit" (melee or ranged) goes to `cr` |
| Resistance | `rF rN rR rS rA` | boss average resisted = R / (5 × 63) × 75%, at most 75% | `UnitResistance("player", 2..6)` | |

## Other live calls the sheet uses

| What | Call |
|---|---|
| Weapon damage, speed, skill | `UnitDamage`, `UnitAttackSpeed`, `UnitAttackBothHands` |
| Glancing | `GetGlancingBlowChance(skill, enemyDefense)` (Forever) |
| Item level, durability | `GetAverageItemLevel()`, `GetInventoryItemDurability(slot)` |
| Gear sets (Equipment Manager) | `C_EquipmentSet.GetEquipmentSetIDs()`, `C_EquipmentSet.GetEquipmentSetInfo(id)` → name, icon, setID, isEquipped, numItems, numEquipped, numInInventory, numLost (Forever 1.60.1); events `EQUIPMENT_SETS_CHANGED`, `EQUIPMENT_SWAP_FINISHED` |
| Item stats | `C_Item.GetItemStats(link)`; equip lines and a shield's block from `C_TooltipInfo.GetHyperlink(link)` |
| Talents | `C_ClassTalents.GetActiveConfigID`, `C_Traits.GetTreeNodes/GetNodeInfo/GetEntryInfo/GetDefinitionInfo`, numbers from `C_Traits.GetTraitDescription(entryID, rank)`; points you can spend from `C_Traits.GetTreeCurrencyInfo` (fallback level − 9). The three specs are trait groups: `C_Traits.GetGroupDisplayInfoByTreeID(treeID)` (name, order) and each node's `groupIDs`; spent per tree `C_Traits.GetGroupCurrencyInfo(configID, groupIDs)`. Grid from `posX`/`posY` with a step (some nodes sit a few units off, some have an extra zero). Arrows from each node's `visibleEdges` (`targetNode`). Your two specs: `C_SpecializationInfo.GetNumSpecGroups`, `GetActiveSpecGroup`, `GetCombatConfigIDForSpecGroup(g)`, then `C_Traits.GetNodeInfo(configID, nodeID)` for the other spec's ranks. Gear sets: `C_EquipmentSet.GetEquipmentSetIDs/GetEquipmentSetInfo/GetItemIDs` (inventory slot to item id) |
| Auras | `C_UnitAuras.GetAuraDataBySpellName("player", name, "HELPFUL")`; hidden in combat when secret |
| Heals | `C_Spell.GetSpellInfo`, `C_Spell.GetSpellDescription`, `C_Spell.GetSpellPowerCost` |

## Swing tables (what the sheet draws)

Against you, enemy `over` levels above, skill gap = your Defense − 5 × (your level + over):
miss = 5 + gap × 0.04; dodge, parry, block = sheet value − 0.2 × over; crit = 5 − gap × 0.04; crush (over ≥ 3) = up to 15%
of what's left; hit = the rest. Your swings at a boss from behind: miss = 8 − hit (27 − hit for a dual-wielder's white swings), dodge = 6.5 − expertise, glance 40%
(65% damage), crit up to the crit cap, hit = the rest.

## Not reachable from an addon

Addons have no network access: no web APIs, no databases at run time. Everything live comes from the client calls above.
Outside data (items, drop chances, stat weights) is pulled at build time by `tools/` and baked into `Data.lua`.
