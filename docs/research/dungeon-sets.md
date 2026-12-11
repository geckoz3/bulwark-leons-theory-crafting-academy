# Dungeon sets (Tier 0 and Tier 0.5)

What the **Dungeon sets** page shows and where each fact comes from. The facts live in `tools/dungeon_sets.json`
(written in our own words); `tools/build_dungeon_sets.py` joins them with the WoWSims Forever item database and
`tools/drops.json` and writes `addon/Bulwark/DungeonSetsData.lua`. Never edit `DungeonSetsData.lua` by hand:

```bash
python tools/build_dungeon_sets.py <wowsims db.json> addon/Bulwark/DungeonSetsData.lua
```

The script stops if a piece name isn't in the database, a stat isn't known, or a Tier 0.5 piece isn't in any version.

## Sources

| Source | What we take |
|---|---|
| [Method.gg: Dungeon tier sets and the full Tier 0.5 quest chain](https://www.method.gg/wow-forever/dungeon-tier-sets-and-full-tier-dungeon-set-quest-chain-guide-in-wow-forever) (Jurdi, 2026-12-07) | Which Tier 0.5 pieces belong to each class and spec version; the four quest chain parts, their steps, costs and materials; Part 4's class components and summons. Facts only, reworded; none of the article's text is copied |
| [WoWSims Forever](https://github.com/wowsims/forever) database (MIT, master 694f13b, 2026-12-10) | Item ids, item level, quality, stats and effects for every piece; set ids; Tier 0 drop sources |
| WoWSims Forever `sim/common/forever/items_sets.go` | Set bonuses for the sets the sim models |
| guildorder.com Forever set pages, wow.gg tier set bonus guide | Cross-check of the set bonuses |
| `tools/drops.json` (Wowhead Forever loot data) | Drop chances shown next to Tier 0 sources |

## What the page shows

- **Pieces**: for your class and version, each slot's Tier 0 piece (where it drops) beside its Tier 0.5 upgrade
  (item level, stats, effects) and the quest chain part that upgrades it. A green "have" mark when the piece is in your
  bags or worn. Then the set bonuses and short notes.
- **Pre-Raid .5** (the page was called Upgrade chain until 2.9.4, then Tier 0.5 quests until 2.9.5): Parts 1 to 4, what each gives, what you hand in, what you need first, cost, what it unlocks, and
  numbered steps. Part 4 shows your class's own components and summon.
- It opens on your class and the version that matches your spec and role. The choice is saved.

All 144 Tier 0.5 pieces (9 classes, 18 versions) and 72 Tier 0 pieces were found in the WoWSims Forever database.
Forever gives the Tier 0.5 pieces new ids (226772 to 227024), sold by Deliana in Ironforge and Mokvar in Orgrimmar.

## Where the database adds to Method

- Dreadmist Wraps drop from Lorekeeper Polkelt (Method lists trash).
- Wildheart Belt also drops from The Ravenian; Shadowcraft Bracers also from Instructor Malicia; Lightforge Bracers
  also from Lord Alexei Barov; Bindings of Elements also from Scholomance trash.

## Not confirmed

- Virtuous and Darkmantle bonus amounts, and some 4-piece proc chances and amounts (not in the sim's set file).
- Gold costs and time are Method's estimates.
- Which Tier 0 pieces bind on pickup or when equipped (Method's claim).
- Quest ids: Method gives the Classic ids. They are kept in `tools/dungeon_sets.json` but not shown, since Forever
  may use new ones.
- Pieces from different versions of one class share one set id, so they should count toward the same bonuses.
  WoWSims confirms this for Feralheart only (EV-0144).
- No 8-piece bonus is listed anywhere. Tier 0 set bonuses are not shown, since the guide doesn't cover them.

## Other level 50-60 dungeon sets and the checklists (2.9.0)

- `extraSets` in `tools/dungeon_sets.json` names the other dungeon sets the page lists (by group). Their pieces are
  every item in the WoWSims Forever database with that set name; names, stats and drop sources come from `Data.lua`,
  and set bonuses are read in game from the item's own tooltip, so no bonus text is copied in.
- Left out on purpose: crafted, PvP and reputation sets (not dungeon drops).
- Each chain step carries its quest ids (`ids`); `C_QuestLog.IsQuestFlaggedCompleted` ticks the step. Quest ids for
  A Portable Power Source (8925), A Shifty Merchant (8928), Anthion's Parting Words (8952) and Bodley's Unfortunate
  Fate (8960) are the original game's; a self-check reports how many steps the game reports done.
- Each part's shopping list (`shop`: name, count, item id, note) and `gold` is our own summary of the materials and gold
  the guide lists for that part, with the item ids from the guide's item links (checked 2026-12-11). Part 1's samples
  have no id on the guide.
- Prices: Auctionator's public API (`Auctionator.API.v1.GetAuctionPriceByItemID`, `GetAuctionAgeByItemID`,
  `MultiSearchExact`), in `Integrations.lua`. Nothing of Auctionator's is copied or written to.
