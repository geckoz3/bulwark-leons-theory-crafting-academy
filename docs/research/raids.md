# The WoW: Forever raids (Raids page)

The Raids page (`addon/Bulwark/Raids.lua`) shows what's in `tools/raids.json`. This note says where each part came from
and what is still open. Checked 2026-12-31, three weeks after the raids opened.

## Which raids

Wowhead's raids overview and its raid news list three raids for WoW: Forever's first phase, all opened December 9,
2026, level 60 with a weekly lockout: **Hyjal Summit** (20 players), **The Barrow Deeps** (10 players) and **Onyxia's
Lair** (40 players). A fourth, the Scarlet Enclave, is "in the future" and isn't on the page.

## Bosses and wings

- Hyjal Summit: 13 bosses (Warcraft Tavern, Wowhead). Bandalar, Summit Guardian, at the Rootspire opens three wings
  (Undergrove, Verdant Labyrinth, Southern Peaks) in any order; Council of Thorns, Nythus the Dreambound and The Wild
  King finish it at the Rootspire.
- The Barrow Deeps: nine bosses (Wowhead). Del'lynar Songwood, Ravus and Darlissa, Sonya Darkhallow and the optional
  Umbrinoth sit behind the Vord'anaar Prison door. Until 3.24.0 the page spelled it Darkhollow.
- Onyxia's Lair: one boss.

## Loot

Three sources list loot by boss, compared 2026-12-31: Wowhead's loot guides (updated December 30 and 31), timesaver.gg
(updated December 26, 663 raid logs plus drop tables and tooltips) and the WoWSims Forever item data (commit e9a5db4).

- Hyjal Summit: all three agree on every boss.
- The Barrow Deeps: all three agree on the first five bosses, Del'lynar, and Ravus and Darlissa. Three Sonya drops and
  four Umbrinoth drops are only in WoWSims, and the page says which. Wowhead lists six Umbrinoth drops, timesaver.gg 19.
- Onyxia: Wowhead and WoWSims agree, apart from Prestor's Stride (timesaver.gg and WoWSims only).
- WoWSims names some bosses differently (`RAIDBOSS` in `tools/build_items.py`): Kathris, Vaelorian (Time-Lost
  Battalion), Valdrus Blackthorne (The Wild King), Del'lynar's Effects, Ravus, Darlissa, Cache of the Warden (Sonya).
- `build_items.py` prints any WoWSims raid drop that `raids.json` lacks. It should print none.
- Tier pieces come from class tokens: shoulders Kathris, boots Tracker Stillwind, chest The Wild King, gloves Ravus and
  Darlissa, leggings Sonya Darkhallow, helm Onyxia. WoWSims lists the pieces as boss drops; `build_items.py` marks them
  (`tok`), so the page lists the tokens by name and a piece's source reads "(tier token)".
- Level 60 epics with no source (five item level 72 pieces among them) are flagged as raid gear, so they stay out of
  the goal rankings with raid loot off.
- Drop chances: Wowhead shows a few (Chillhowl's Dominion 2.8%, Hexcalibur 13.3%), not copied yet.

## Unlocks

- Hyjal Summit: no attunement (Wowhead).
- The Barrow Deeps: the first five bosses each drop a Corrupted Shard. Together they make the Corrupted Gemstone, which
  starts Secret of the Barrow Deeps with Thera Duskwhisper in Winterspring. It needs Honored with The Watchers and the
  Intricate Filigree from Nelanna Keeneye (Wowhead). Each of the five bosses gives 700 reputation (Wowhead; Method says
  770); Unsullied Owl Statuettes give 1,500.
- Onyxia's Lair: the Drakefire Amulet in every raider's bags; the same chain as Classic.

## Not confirmed yet

- Whether one brooch opens the door for the whole raid.
- The seven Barrow Deeps drops only WoWSims lists, and Prestor's Stride from Onyxia.
- The later steps of the legendary, Taldramir, the Whispering Wood (starts from Nythus's Twisted Bough of the World Tree).
- Whether Forever changed any step of Onyxia's attunement.

## Credit order (2.9.35)

Loot is credited Wowhead first, then timesaver.gg, then WoWSims. `wh` in `raids.json` holds the notable drops Wowhead's
overview guides name for a boss; the page shows them first, as "Wowhead:".

## Sources

- Wowhead Hyjal Summit guide (loot by boss): https://www.wowhead.com/forever/guide/raids/hyjal-summit-overview
- Wowhead Barrow Deeps guide (bosses and shards): https://www.wowhead.com/forever/guide/raids/barrow-deeps-overview
- Wowhead Hyjal Summit loot guide: https://www.wowhead.com/forever/guide/raids/hyjal-summit/rewards-loot-item-levels
- Wowhead Barrow Deeps loot guide: https://www.wowhead.com/forever/guide/raids/barrow-deeps/rewards-loot-item-levels
- Wowhead Onyxia's Lair guide: https://www.wowhead.com/forever/guide/raids/onyxias-lair-overview
- Wowhead Taldramir walkthrough: https://www.wowhead.com/forever/guide/raids/taldramir-the-whispering-wood-legendary-walkthrough
- Wowhead raids overview: https://www.wowhead.com/forever/guide/raids-overview-hub-dates-locations
- Wowhead raid and attunement news: https://www.wowhead.com/forever/news/learn-more-about-the-wow-forever-raids-and-attunements-383508
- Warcraft Tavern Hyjal Summit guide: https://www.warcrafttavern.com/forever/guides/hyjal-summit/
- Warcraft Tavern Barrow Deeps guide: https://www.warcrafttavern.com/forever/guides/barrow-deeps/
- timesaver.gg Hyjal Summit loot: https://timesaver.gg/tools/wow-forever/bis/raids/hyjal-summit
- timesaver.gg Barrow Deeps loot: https://timesaver.gg/tools/wow-forever/bis/raids/barrow-deeps
- Gamingcy Brooch of the Wardens guide: https://gamingcy.com/blog/wow-forever-brooch-of-the-wardens-guide
- Method Watchers reputation guide: https://www.method.gg/wow-forever/the-watchers-reputation-guide-and-all-reputation-rewards-in-wow-forever

## Updating

Edit `tools/raids.json`, then rebuild: `python3 tools/build_items.py <WoWSims db.json> data/items.json` and
`python3 tools/build_addon_data.py data/items.json addon/Bulwark/Data.lua`. `build_items.py` prints which loot names it
couldn't match to an item (tokens and recipes are expected there).
