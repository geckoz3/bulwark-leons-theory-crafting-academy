# Vendors

What the Vendors page (and Gear Hunter's vendor groups and the tooltip's Sold by line) knows, where it came from, and
what's still open. Data: `tools/vendors.json`; `tools/build_addon_data.py` writes it into `Data.lua` as `vendors`.
Checked 2026-12-19.

## Pix Xizzix (Booty Bay)

- Stands in Booty Bay, Stranglethorn Vale (28.4, 75.8). Sells for **Tarnished Undermine Reals**, level 60 to use.
- Prices by kind: belts 100, cloaks 75, rings 75, trinkets 125, relics 50 (Method.gg's full list). The item data's
  own "sold by Pix Xizzix" names say which items; the price comes from the item's slot.
- Libram of Holy Alacrity: 15 (kept from before). Totem of Thunder: in the item data under him, no price anywhere.
- Reals: from dungeon bosses, mostly level 55 and up (usually 1, each boss once a day), his weekly quest In Demand:
  Ancient Elven Curiosities, and the Undermine Satchel. Cap 165.

## PvP quartermasters (Premier gear)

Forever's PvP gear is the **Premier** set, not classic rank gear. Rank comes from Rank Points; Honor (cap 25,000) and
Marks of Honor are what you spend.

| What | Rank | Price |
|---|---|---|
| Blue set, per slot | none (level 55) | head 9,000 + 15 AV, shoulder 6,350 + 10 AB, chest 9,350 + 15 AB, wrist 4,500 + 10 WSG, hands 7,500 + 10 WSG, waist 6,000 + 10 AB, legs 9,000 + 15 WSG, feet 7,500 + 10 DI |
| Seals (blue piece to epic) | wrist and belt 8, feet 9, hands 10, shoulder and legs 12, head and chest 13 | 1,200 to 2,650 Honor |
| Cloaks | 3 | 4,500 + 10 AB |
| Necklaces | 4 | 7,500 + 10 DI |
| PvP trinket | 2 | 5,250 (not in the item data yet) |
| Two-handers | 14 | 22,500 + 20 AV |
| One-handers and ranged | 14 | 12,000 + 10 DI |
| Shields and off hands | 14 | 10,500 + 10 DI |

- Armor quartermaster (blue set and Seals): Captain Dirgehammer (Alliance, Champion's Hall, Old Town, Stormwind) and
  Lady Palanseer (Horde, Hall of Legends, Orgrimmar). Weapons: Captain O'Neal and Sergeant Thunderhorn. Officer
  accessories: Master Sergeant Biggins and Brave Stonehide.
- Which side: epic pieces and weapons by their rank name (Marshal's, Knight-Captain's and Grand Marshal's are
  Alliance; Warlord's, Legionnaire's and High Warlord's are Horde). The blue set is the same for both. Sergeant's Cape
  and Master Sergeant's Insignia are Alliance; Sergeant's Cloak and Senior Sergeant's Insignia are Horde.

## Battleground supply officers

Silverwing Sentinels (Illiyana Moonblaze, Ashenvale) and Warsong Outriders (Kelm Hargunth, The Barrens), The League
of Arathor (Samuel Hawke, Refuge Pointe) and The Defilers (Rutherford Twing, Hammerfall), Stormpike Guard (Thanthaldis
Snowgleam) and Frostwolf Clan (Jekyll Flandring), Darkspear Raiders (Creeg Bothunk, The Merchant Coast). Items come
from the item data's "sold by" names; the standing from its reputation source where it has one.

## Not confirmed yet

See `unconfirmed` in `tools/vendors.json` (shown at the bottom of the page): supply officers' prices, classic rank gear
left off, Totem of Thunder's price, Sentinel's Libram counted as PvP gear, and where the Horde quartermasters stand.

## Sources

- Method.gg, Tarnished Undermine Reals in WoW Forever: https://www.method.gg/wow-forever/tarnished-undermine-reals-in-wow-forever-how-to-farm-them-and-all-items
- RankedBoost, WoW Forever honor vendor: https://rankedboost.com/world-of-warcraft/forever/honor-vendor/
- Skill Capped, WoW Forever PvP gear: https://www.skill-capped.com/wowarticles/forever/general/how-to-get-bis-pvp-gear/
- Warcraft Tavern, PvP vendor locations: https://www.warcrafttavern.com/forever/guides/pvp-vendors/
- Warcraft Tavern, PvP ranks and honor: https://www.warcrafttavern.com/forever/guides/pvp-ranks-honor/
