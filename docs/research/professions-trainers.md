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

## Open questions

- The Horde camp's position: Method puts it at about (49.4, 28.9) near the Crossroads, the wiki at (42, 34) west of
  it. The tab uses Method's numbers.
- Artisan trainers are Classic Era's; WoW: Forever may have moved or added some. The Trainers tab shows the trainers
  you actually visit beside them.
- A trainer window lists only the services its filters show, so a price can be missing until the filter shows it.
- Rank services are matched by name ("Journeyman Blacksmith"); a client that names them differently won't price a rank.
