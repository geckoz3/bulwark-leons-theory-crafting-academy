---
name: wow-forever-api
description: Model-invoked. Facts about WoW Forever's client API (1.60.x, TOC 16001) to check before writing addon code that reads stats, talents, auras or items.
---

# WoW Forever API notes

Stat conversions, caps and the full call-to-field chart: `docs/STATS.md` (and the `forever-stats` skill).

- Defense: `UnitDefenseSkill("player")` returns base, bonus. `UnitDefense` doesn't exist.
- Armor reduction: `C_PaperDollInfo.GetArmorEffectiveness(armor, level)` (a fraction). Classic's formula is only a fallback.
- Hit: `GetCombatRatingBonus(CR_HIT_MELEE) + GetHitModifier()`; spell hit with `CR_HIT_SPELL` + `GetSpellHitModifier()`.
- Conversions return fractions: `GetCritChanceFromStat(2, agi)`, `GetSpellCritChanceFromStat(4, int)`, `GetDodgeChanceFromAttribute()`.
  `GetExpertisePercent`, `GetCritChanceFromAgility` and `GetSpellCritChanceFromIntellect` don't exist here.
- Secret values: in combat (inside instances especially) stats and auras can be secret. Test with `issecretvalue(v)`;
  `C_Secrets.ShouldSpellAuraBeSecret(spellID)` says if an aura will be hidden. A hidden aura reads as missing.
  Never do arithmetic or comparisons on a secret value.
- Talents are one `C_Traits` tree per class (`Talents.lua` reads it; specs by sub-tree or by `posX` column, see
  `docs/STATS.md`). The trees are trait groups (`C_Traits.GetGroupDisplayInfoByTreeID`, node `groupIDs`), as EllesmereUI's
  Forever talent window reads them.
- Talents are a `C_Traits` tree: config from `C_ClassTalents.GetActiveConfigID()`, nodes from `C_Traits.GetTreeNodes`,
  numbers from `C_Traits.GetTraitDescription(entryID, rank)`. Read numbers from descriptions: hotfixes change them.
- Two specs (Primary, Secondary): `C_SpecializationInfo.GetNumSpecGroups`, `GetActiveSpecGroup`,
  `GetCombatConfigIDForSpecGroup(g)`; read the other spec's ranks with `C_Traits.GetNodeInfo(thatConfigID, nodeID)`.
  Arrows between talents are each node's `visibleEdges` (`targetNode`). Gear sets: `C_EquipmentSet.GetItemIDs(setID)`.
- Item stats: `C_Item.GetItemStats(link)`; Equip lines and a shield's own block come from `C_TooltipInfo.GetHyperlink(link)`.
- Tooltips: `TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, fn)`.
- `RegisterEvent` errors on an unknown event: wrap it in `pcall`.
- A new, removed or renamed file, or a TOC change beyond `## Version`, needs a full game restart; `/reload` re-runs the files the game already knows (a version bump alone is fine with `/reload`).
- Forever Protection talents that matter: Anticipation, Redoubt (block proc), Holy Shield, Improved Righteous Fury
  (damage taken), Iron Creed (damage taken after Holy Strike), Reckoning, Shieldsworn (Holy Strike with the shield).
- The combat log is Blizzard-UI only: `RegisterEvent`/`UnregisterEvent` of `COMBAT_LOG_EVENT_UNFILTERED` brings up
  "blocked from an action only available to the Blizzard UI" (pcall doesn't stop it). Use `ENCOUNTER_END`,
  `BOSS_KILL` and unit checks (`UnitIsDead("target")`) instead; a test fails if any addon file names the event.
- Item data from the server: `C_Item.DoesItemExistByID(id)` (local, no request), `C_Item.RequestLoadItemDataByID(id)`
  then `GET_ITEM_INFO_RECEIVED(id, success)`; `GetItemInfo` returns classID/subclassID 12th/13th. Live.lua's
  learning layer (2.9.84) uses them.
