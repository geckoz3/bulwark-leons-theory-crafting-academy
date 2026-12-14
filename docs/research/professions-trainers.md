# Trainers and Merchant's Favor (Professions page)

The Professions page's **Trainers** and **Merchant's Favor** tabs (`addon/Bulwark/Enchanting.lua`) draw on
`tools/trainers.json`, which `build_addon_data.py` writes into `Data.lua` as `trainers`. Everything in it is a fact
written in our own words from the guides below (no other tool's data or code is copied). Checked 2026-12-13.

## What the game tells the addon itself

Two things no public source lists, so the addon reads them from the game:

- **Training prices.** Open any profession trainer's window and the addon saves the price of every rank and recipe it
  lists, the trainer's name and where they stand (zone, subzone, map position). Prices are per character, since
  Classic trainers charge less at higher reputation. The Skill-Up Helper adds the prices it has seen to Training and
  the total.
- **The Merchant's Favor recipe lists.** Open the camp's recipe vendor and the addon saves every item it sells for
  Merchant's Favor with its price, the standing and skill it needs (read from the item's tooltip) and which
  profession it belongs to (the recipe's item subclass, or its name when the subclass isn't known).

## Ranks

| Rank | Skill cap | Needs skill | Needs level (crafting / gathering) |
|---|---|---|---|
| Apprentice | 75 | none | 5 / none |
| Journeyman | 150 | 50 | 10 / none |
| Expert | 225 | 125 | 20 / 10 |
| Artisan | 300 | 200 | 35 / 25 |

Icy Veins' WoW: Forever professions overview (skill and level needs, including the lower gathering levels); the
warcraft.wiki.gg Classic proficiency page (level 5 for Apprentice).

## Artisan trainers

Apprentice to Expert is taught by any trainer of the profession. Artisan crafting is taught by one trainer per faction
(or one neutral trainer); Cooking, First Aid and Fishing get it from a quest. Names and map positions come from
Warcraft Tavern's Classic profession trainer guide:

- Alchemy: Kylanna Windwhisper (Alliance, Feathermoon Stronghold) / Rogvar (Horde, Stonard)
- Blacksmithing: Brikk Keencraft (Booty Bay)
- Enchanting: Annora (inside Uldaman)
- Engineering: Buzzek Bracketswing (Gadgetzan)
- Leatherworking: Drakk Stonehand (Alliance, Aerie Peak) / Hahrana Ironhide (Horde, Camp Mojache)
- Tailoring: Timothy Worthington (Alliance, Theramore) / Daryl Stack (Horde, Tarren Mill)
- Cooking quest: Dirge Quikcleave (Gadgetzan); First Aid quest: Doctor Gustaf VanHowzen (Alliance, Theramore) /
  Doctor Gregory Victor (Horde, Hammerfall); Fishing quest: Nat Pagle (Dustwallow Marsh)

## Merchant's Favor

- The currency: warcraft.wiki.gg's Merchant's Favor page (currency 3402, added in WoW: Forever 1.60.1).
- The camps and their factions: Azeroth Commerce Authority (Alliance, Three Corners in Redridge, faction 2586) and
  Durotar Supply and Logistics (Horde, near the Crossroads in the Barrens, faction 2587). Faction ids and the tabard
  vendors are confirmed by WoWSims Forever's database (MIT).
- The camp NPCs (recipe vendor per profession, crate hand-in, mount vendor) and the rewards with their costs and
  standings: Method's Merchant's Favor reputation and Waylaid Crates guides.
- Recipe prices (about 30 to 360 Merchant's Favor; the cheapest need no standing, the middle Friendly, the top Honored):
  wow-professions.com's Merchant's Favor guide. The tab shows this range only until you open the vendor.
- Earning it: Waylaid Crates ("Waylaid Crate: <rank> <type>") picked up while gathering or crafting, handed in at the
  camp with one of the listed material options; the first hand-in starts a Shipping Label quest worth 50 (Method,
  wow-professions.com).

- The 2.9.98 views (tools/trainers.json "favor"):
  - Recipe lists by profession with slot, skill, level, standing and cost: wow-professions.com's Merchant's Favor guide
    (https://www.wow-professions.com/forever/merchants-favor-durotar-supply-azeroth-commerce), checked December 2026.
    Its Tailoring list was cut off where it could be read: 44 of its 67 Tailoring recipes are in the data. The game's
    own vendor window wins over all of this once you open it.
  - Crate kinds and the materials that fill them: Wowhead's Azeroth Commerce Authority guide and Zockify's crate list.
  - Crate rank levels and Favor (gathered 5/10/15/20, crafted 10/20/30/40): MetaMMO's guide. The Artisan values come
    from that one source only.
  - The quests that pay Favor (Shipping Label 50, You're Hired! 25, Special Deliveries 30) and their standing: the
    December 8 hotfix notes as reported by Timesaver.
  - Performance Bonus (Professions legacy tree, 3 ranks, a 5/10/15% chance of double Favor per hand-in): MetaForge.
  - Map ids for waypoints: Redridge Mountains 1433, The Barrens 1413 (the game's UiMap ids).

## Open questions

- The Horde camp's position: Method puts it at about (49.4, 28.9) near the Crossroads, the wiki at (42, 34) west of
  it. The tab uses Method's numbers.
- Artisan trainers are Classic Era's; WoW: Forever may have moved or added some. The Trainers tab shows the trainers
  you actually visit beside them.
- A trainer window lists only the services its filters show, so a price can be missing until the filter shows it.
- Rank services are matched by name ("Journeyman Blacksmith"); a client that names them differently won't price a rank.
- Merchant's Favor crate counts that look odd and need a check in game: Journeyman Parts' 45 Gold Power Cores and
  Artisan Ingots' 2 Dark Iron Bars.
- Skill points for a filled crate aren't in any source found, so the Overview leaves them out.
- The December 8 hotfix raised some recipes' required skill; the guide's skills may be older than the game's. The
  vendor's window corrects them.
- A crate's own price needs its item id, which the addon learns the first time one is in your bags.
