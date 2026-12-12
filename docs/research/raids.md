# The WoW: Forever raids (Raids page)

The Raids page (`addon/Bulwark/Raids.lua`) shows what's in `tools/raids.json`. This note says where each part came from
and what is still open. Checked 2026-12-11, two days after the raids opened.

## Which raids

Wowhead's raids overview and its raid news list three raids for WoW: Forever's first phase, all opened December 9,
2026, level 60 with a weekly lockout: **Hyjal Summit** (20 players), **The Barrow Deeps** (10 players) and **Onyxia's
Lair** (40 players). A fourth, the Scarlet Enclave, is "in the future" and isn't on the page.

## Bosses and wings

- Hyjal Summit: Warcraft Tavern's guide (13 bosses). Bandalar, Summit Guardian, at the Rootspire opens three wings
  (Undergrove, Verdant Labyrinth, Southern Peaks) in any order; Council of Thorns, Nythus the Dreambound and The Wild
  King finish it at the Rootspire. Boss names are spelled as timesaver.gg's loot pages have them (Elder Minderel,
  Nythus the Dreambound).
- The Barrow Deeps: Warcraft Tavern's guide (8 bosses). Del'lynar Songwood, Ravus and Darlissa, and Sonya Darkhollow
  sit behind the Vord'anaar Prison door.
- Onyxia's Lair: one boss.

## Loot

- Hyjal Summit and The Barrow Deeps: timesaver.gg's raid loot pages, which list each boss's drops seen in raid logs
  since the raids opened. The WoWSims Forever item data has these items but not where they drop, so
  `tools/build_items.py` matches the names in `raids.json` and gives each one its raid and boss. Drop chances aren't
  known yet.
- Items the logs show without a boss are kept under "Boss not confirmed" (Bulwark of Lost Seasons in Hyjal; four in The
  Barrow Deeps).
- The Corrupted tier pieces are class tokens, not items in the data, so they're listed by name. Three sets: Warden
  (hunter, mage, druid), Sentinel (paladin, rogue, priest), Harbinger (warrior, shaman, warlock).
- Forever's other new level 60 epics with no source yet (the tier sets traded from those tokens and loot no log has
  shown) are flagged as raid gear by `build_items.py`, so they stay out of the goal rankings like other raid gear.
- Onyxia's Lair: the WoWSims Forever item data's own drop sources (seven items).

## Unlocks

- Hyjal Summit: no attunement (Wowhead).
- The Barrow Deeps: the Brooch of the Wardens opens the door. Gamingcy's guide (from December 10 loot logs): five
  Corrupted Shards, one from each of Chillhowl, Khalith the Dreadspinner, Amethrax, Elder Tangleclaw and Well of
  Sorrow, plus Watchers reputation. Method's Watchers guide: trash gives reputation up to Friendly, Unsullied Owl
  Statuettes give 1,500, the first five bosses 770 each; quartermaster Nelanna Keeneye in Winterspring (52.8, 40.4).
  Rings: the WoWSims Forever item data (sixteen, Friendly to Exalted).
- Onyxia's Lair: the Drakefire Amulet in every raider's bags; the Alliance and Horde quest chains from Wowhead's raid
  and attunement news, the same chain as Classic.

## Not confirmed yet

- The Watchers standing the brooch needs: the only official word is "enough reputation"; Gamingcy guesses Honored from
  a quest item's tooltip.
- Where and from whom the brooch is made, and whether one brooch opens the door for the whole raid.
- What the last three Barrow Deeps bosses drop.
- Which bosses drop the head, hands and legs tier tokens (only in the game files so far).
- Hyjal's legendary, Taldramir, the Whispering Wood: named by Wowhead, not in the item data yet.
- Whether Forever changed any step of Onyxia's attunement.

## Credit order (2.9.35)

Loot is credited Wowhead first, then timesaver.gg. Wowhead's Hyjal Summit guide names two notable drops for each of the
13 bosses (`wh` in `raids.json`); every one sits under the same boss in timesaver.gg's raid-log lists, checked
2026-12-11. Wowhead's Barrow Deeps guide lists the bosses and Brooch shards but no loot yet ("Coming Soon"), so Barrow
Deeps loot is timesaver.gg's. The Raids page shows each raid's credit line and, per boss, "Wowhead:" with its drops
first.

## Sources

- Wowhead Hyjal Summit guide (loot by boss): https://www.wowhead.com/forever/guide/raids/hyjal-summit-overview
- Wowhead Barrow Deeps guide (bosses and shards): https://www.wowhead.com/forever/guide/raids/barrow-deeps-overview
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
