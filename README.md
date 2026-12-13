# Leon's Academy
### Bulwark - Theory Crafting

Ever wondered how strong your tank really is when your procs go off? How much Crit you have for heals? What your max healing per second is? Wonder no longer, my friend.

**Leon's Academy** is a theorycrafting addon for WoW: Forever. It reads your character live from the game, explains every number on your sheet, ranks gear for the goal you pick, tells you which dungeon drops what you still need, and shows what any item would change before you put it on. Type **/lab** in game.

Built around the Protection Paladin, and now every class and spec has its own goals, gear, talents and heals.

## What it does

**A stat sheet that explains every number**
- Everything is read live from the game: Defense, armor, dodge, parry, block, hit, expertise, crit, spell power, healing and regen.
- How far you are from crit immune (440 Defense against a level 63 boss) and from uncrushable (102.4%).
- Where a boss's swings land on you: miss, dodge, parry, block, crit, crush and hit.
- Procs and what they add, like your avoidance with Holy Shield up or after a Redoubt proc.
- Your heals: cast time, mana, average heal, heal per second, heal per mana and casts from full.
- Dual wield and ranged hit, with melee and Auto Shot damage per second.
- Show it as Tank, DPS (melee, ranged or caster, picked for you) or Healer. Open it with the STATS tab, `/lab stats`, or right in your character screen.

**Gear for the goal you pick**
- Every class and spec has its own goals, and rankings show only what your class can wear and wield.
- Paladins: Protection has DPS, EHP, Prot, Avoid and 440 Defense. Retribution has DPS and Holy Shock. Holy has Healing and Shockadin.
- Forever gear: the community's hand-built level 60 weights, as a goal for every spec (Cat and Bear for Feral).
- Click any slot for its Top 10, with where each one drops. Click it again for every slot at once.
- BiS list: your goal's best item for every slot. Librams, idols and totems are ranked by their effect.
- Your Equipment Manager sets sit on Character. Wear one and Auto picks its spec and weights for you.
- Equip your theory from your bags in one click.

**Sim any character**
- Sim fills your theory with your goal's best gear in one click. Change a slot and it's kept as a custom sim you can rename.
- The stat strip under your character, and the whole stat sheet, show what the sim gains or loses against what you wear, counting the spec's talents.
- Sim any class from the Sim page, save it as a character, and share profiles with Export and Import.

**Know where to farm**
- Gear Hunter shows which dungeon gives you the most of what you still need per clear, using Wowhead drop chances.
- Mark a dungeon cleared and it stays hidden until the daily reset.
- Dungeons lists every dungeon and raid with each boss's loot, ranked for your goal.
- Raids covers Hyjal Summit, The Barrow Deeps and Onyxia's Lair: how to get in, every boss by wing, The Watchers' rings, and what isn't confirmed yet.
- Item database: every item the addon knows. Search it, filter by slot and source, and sort by your goal's score.
- Sets: seven checklists (Tiered, Pre-Raid .5, Dungeon, Raid, PvP, Crafted and World). Pieces you own tick themselves.
- Pre-Raid .5 walks Tier 0 to Tier 0.5 in four parts, with shopping lists, and ticks each step as you finish its quests.

**Enchants and professions**
- Enchanting: each slot's enchant now and planned, against the best for your goal. Best for every slot plans them all.
- Professions: every profession and recipe, what you know, the reagents you have, and your favorites.
- Skill-Up Helper: the cheapest route from your skill to a target, with the crafts, materials and training it takes.
- Profit: what every recipe costs to craft and sells for, best first.
- Trainers and Merchant's Favor: each rank and where to train it, trainer prices, and your camp's recipes and rewards.

**Try it before you equip it**
- Hover any item anywhere to see how much it upgrades your gear for your goal, its BiS places, where it drops, and what changes if you wear it: Defense, avoidance, health, effective health, block value, spell power, hit and expertise.
- Rings and trinkets compare against both of yours.
- A gold star marks items in your plan and a green arrow marks upgrades, in your bags, loot rolls and quest rewards.

**Plan your talents**
- Your class's trees, read from the game, with each talent's description at your rank, so hotfixes show up on their own.
- Save specs on paper, plan ranks with a click, check your points and export the plan as text.

**Stat weights you can see and change**
- Default weights come from WoWSims Forever's sims for every spec, and the WoWSims data page shows the raw numbers and the math behind each goal.
- Hit and expertise stop counting once you're capped.
- Edit any weight, copy a goal to make your own, export or import weight strings, or restore everything to defaults.

**Track your gold and runs**
- Gold: every character's gold, and what you earned and spent, by source.
- Dungeon runs: a small tracker in dungeons and raids with your time, bosses, gold and loot, and a history of every run.

## Getting started
1. Install it, then type **/reload** (or restart the game if it doesn't show up).
2. Type **/lab**, click the minimap button, or press **Ctrl+C**.
3. Check your spec at the top right (tick Auto to read it from your talents) and pick your weights.
4. Click a slot on the paper doll to see its Top 10.

`/lab help` lists every command, and `/lab guide` walks you through every feature.

## Good to know
- Made for WoW: Forever (client 1.60.x). Gear rankings, the stat sheet and Talents work for every class.
- `/lab selftest` checks the addon inside the game and saves a report.
- Addons can't reach the internet in game, so item data, drop chances and weights are built in with each release. Items the data lacks are learned from the game.
- Auction house prices come from your auction house scans. Without them, vendor prices are used.
- Item, set, enchant and spell data and the simmed weights come from WoWSims Forever (MIT). Recipes come from wow-classic-items (MIT). The Forever gear weights come from Geared Forever 1.4 by fistedwaffles05 (GPL-3.0). Drop chances come from Wowhead. Full credits are in THIRD_PARTY.md.
- Leon's Academy is free software under the GPL-3.0 licence.
- Source code, the full guide and the changelog: https://github.com/geckoz3/bulwark-leons-theory-crafting-academy

I'm a wizard.

## Dev changelog

What changed, version by version, from the commit history. The player-facing notes are in
[`CHANGELOG.md`](CHANGELOG.md). Everything below landed on 2026-12-10.

### Released

- **2.8.0** (2026-12-11): every item and enchant in the data; enchant planning; plan for any class; talent and Kings
  bonuses in every what-if number; glancing from the game; measured avoidance; a session log; upgrade marks on bags,
  loot rolls and quest rewards; My sets; search; the WoWSims data page by class; a What's new box after each update;
  the addon menu entry. Also the 15 branches below, and the character screen's stat sheet fitted inside the window.

### Merged into 2.8.0

Merged into main on 2026-12-11:

- **`rebrand-title`**: new title, "Leon's Academy" in a script font over "Bulwark - Theory Crafting".
- **`all-class-items`**: item data for every class, filtered by what each class can wear and wield; the test
  workflow checks out with git itself (the repo uses SHA-256 commit ids).
- **`gear-set-line`**: a Gear set line on Character shows your equipped Equipment Manager set.
- **`self-check`**: `/lab selftest`, the addon's own checks run in the game.
- **`class-aware-talents-healing-roles`**: Talents, Healing and roles follow your class.
- **`talents-saved-specs`**: Talents reworked into saved theory specs.
- **`gear-audit-fixes`**: item data carries weapon DPS, haste, school damage and the other stats WoWSims keeps.
- **`dungeons-tab`**: a Dungeons tab with every boss's loot.
- **`hit-dual-wield-ranged`**: dual-wield and ranged hit.
- **`goal-driven-weights-and-gear`**: the goal you pick drives the Stat weights page and the BiS list.
- **`slot-filtered-gear-list`**: the gear list follows the slot you select.
- **`wowsims-raw-data`**: WoWSims raw data and the math to each goal's weights, under Tools.
- **`goals-every-spec`**: goals for every spec from WoWSims' weight sets, with Mage, Warlock and both Restoration specs simmed.
- **`dungeon-sets-tab`**: a Dungeon sets tab, Tier 0 to Tier 0.5 for every class.
- **`expanded-stats`**: heals and damage spells from the game's spell files, melee and Auto Shot damage per second,
  and block procs alone and together.

- Character screen: the stat sheet finds WoW: Forever's own stats list, and a **Leon's Academy** button under the
  character screen opens the window.

### Earlier

- **2.7.1**: addon only. The web planner, its sims and local server are gone; the Sync page is now Gear;
  `items.json` moved to `data/`.
- **2.7.0**: Set view, BiS list, goal strip under the doll, SIMS tab, colour-coded tooltip sections; Protection goals
  are now DPS (was Dungeon), EHP, Threat, Avoid and 440 Defense (was Custom).
- **2.6.1**: stat sheet in the character screen, Show as on every tab, a sidebar summary that follows your goal,
  Forever's own talent groups.
- **2.6.0**: specs with their own goals, the Talents page (current and plan), the `/lab` command, a split sidebar.
- **2.5.x**: WoWSims Forever as the default source (simmed EHP and Threat for Protection); research docs with a
  recheck and `--compare` script; weights drop at caps; WoWSims Retribution weights;
  expertise in both units; the detailed README. Stamina gives 15 health (1 December 2026 server change), and
  expertise is read from the rating.
- **2.4.0**: editable stat weights page with export and import.
- **2.3.0**: tabbed stat sheet (`Sheet.lua`).
- **2.2.0**: first import (web gear planner, addon and data tools), then tests, docs, release packaging, project
  skills, and a fix for comparing two-handers and shields.

## About this repo

The command is **`/lab`** (`/blw` and `/bulwark` also work). The project's code name is **Bulwark**: the addon folder
and the saved data (`BulwarkDB`).

- Game: WoW: Forever, client 1.60.x (interface 16001)
- Version: see `addon/Bulwark/Bulwark.toc` and [`CHANGELOG.md`](CHANGELOG.md)
- Licence: GNU General Public License version 3, GPL-3.0 ([`LICENSE`](LICENSE)), since 2.9.92 (MIT before); third-party data in
  [`THIRD_PARTY.md`](THIRD_PARTY.md)

## Contents

- [Dev changelog](#dev-changelog)

1. [Install](#install)
2. [Quick start](#quick-start)
3. [The window](#the-window)
4. [The stat sheet](#the-stat-sheet)
5. [Goals](#goals)
6. [Stat weights](#stat-weights)
7. [Item tooltips](#item-tooltips)
8. [How the numbers are worked out](#how-the-numbers-are-worked-out)
9. [Commands](#commands)
10. [Settings](#settings)
11. [Other addons](#other-addons)
12. [Accuracy and limits](#accuracy-and-limits)
13. [Troubleshooting](#troubleshooting)
14. [Research and keeping it current](#research-and-keeping-it-current)
15. [Development](#development)
16. [Credits](#credits)

## Install

1. Get it from CurseForge (the CurseForge app or the zip), or copy `addon/Bulwark` from this repo. GitHub Releases
   start with the first tagged release.
2. Put the `Bulwark` folder in `World of Warcraft\_forever_\Interface\AddOns\` so you have
   `...\AddOns\Bulwark\Bulwark.toc`.
3. If the game is running, type `/reload`. Since the 2020 pre-patch, WoW reads new addon folders and new files on a
   reload. If Leon's Academy isn't in the AddOns list after that, restart the game.

Your settings, plan, weights and collection are saved per character in
`WTF\Account\<account>\<realm>\<character>\SavedVariables\Bulwark.lua`. Deleting that file resets the addon for that
character.

## Quick start

1. Type `/lab` (or click the minimap button). The window opens on **Character**.
2. At the top right, check your **spec** (tick Auto to read it from your talent points, or click a tree), then pick
   a **goal** for it. Protection: DPS, EHP, Threat, Avoid, 440 Defense. Retribution: DPS, Holy Shock, 440 Defense.
   Holy: Healing, Shockadin, 440 Defense.
3. Click a slot on the paper doll. The right side lists the **top picks** for that slot and goal, with where each
   drops and how it compares with what you have planned. Click a pick, or its **Sim** button, to put it in
   your sim; Gear Hunter follows the sim, so it's farmed too.
4. Open **Gear Hunter** (was Farm) to see which dungeon gives you the most of what you still need per clear.
5. Open **Talents** to see your specs: Primary and Secondary from the game, and saved specs you plan on paper, each
   with its own gear. The sidebar lists them under Talents; the one you pick drives your goals and your plan.
6. Open the **stat sheet** (the STATS tab on the window's right edge, or in your character screen) for every number
   the game knows about your character, explained.
7. Hover any item anywhere: the tooltip says how it ranks and what it would change if you put it on.

## The window

The header reads **Leon's Academy** in a script font (Great Vibes, bundled) over the sidebar's headers in their order,
**Theory Crafter · Bulwark · Tools**, read from the sidebar so the two always match. Beside the title sits the
**search** box; right of it the **theme** switcher (< and >, or click the theme's name; it applies after a reload) and
**Reload UI**, which reads **Reload to apply** once you pick a new theme.
`/lab` opens and closes it; drag the header to move it (`/lab reset` puts it back in the middle). The sidebar:
**Theory Crafter** (Character, Talents, Gear sets, Stat weights, Farm), **Bulwark** (Item database, Dungeons, Tiered sets, Pre-Raid .5, Dungeon sets, Raids) and
**Tools** (WoWSims data, Gear, Settings), each header in the title font with a gold line, and at the bottom what you wear and
your plan, for your goal: Defense against the crit-immune target for tank goals, hit (and expertise) for damage goals,
spell hit for Shockadin, healing and mana for Healing.

### Character

- **Sets line** (top right): your Equipment Manager sets. Each goes with a spec (by its name, Prot / Holy / Ret, or
  the spec and goal you right-click it to). Click wears it and shows that spec and goal; Shift-click plans its items;
  when the game puts a set on, the page follows. Leon's Academy keeps its own copy of each set, so a piece in your
  bank stays in its set even when the Equipment Manager drops it: clicking puts on what you carry and says what's in
  the bank, and the set's tooltip lists where each piece is.
- **Sim** (its own row, under the sets line): on, your theory follows a sim, and the row names the sim. **Best** fills every slot with your goal's BiS by
  your weights and fills again when you change goal. Picking an item in Top 10 or the BiS list turns Sim on and
  keeps your picks in a **custom sim** on the **Custom** row under Sim: click it to sim it again, right-click to rename it,
  Shift-right-click to delete it. Change one slot while Best is on and your theory becomes a new custom sim (Custom 1,
  Custom 2 and so on) with your change in it, and Best stays as it was. Each custom sim belongs to the spec you picked,
  so the row shows only that spec's sims (sims saved before 2.9.16 show for every spec). Gear Hunter follows the sim. The stat strip under your character shows the sim's
  gain (green) or loss (red) under each number, counting the talents of the spec you picked on Talents (a saved spec
  or your other game spec); hover the strip for every number it changes. While Sim is on, the stat sheet's headline
  tiles and Attributes show the sim'd numbers too, each with its green or red change against what you wear.
- **Paper doll** with your 3D model (drag to turn) and every slot. **Equipped** shows what you have on; **Theory** shows
  your plan, the gear you're working towards, each item green when you have it and gold while you still need it.
- **The strip under the doll**: your goal's five most valuable stats (weight per point of item budget), now or with
  your theory; green or red where they differ from what you wear.
- **Class**: its own row at the top. Your own class is a button at the left, always there. The other eight classes sit
  to its right as class icons: locked while Sim is off, and yours to pick while Sim is on.
- **Characters**: the row under Class. Your character first, then the characters you saved, then **Save**. With Sim on,
  Save keeps the sim on screen as a new character (named Mage 1 and so on, then you name it): its class, spec, goal,
  items and enchants, and for your own class the talent spec picked on Talents. Click one to sim it (what you change
  while it's on is kept in it), right-click to rename it, shift-right-click to delete it. Turning Sim off brings you
  back to your own class.
- **Spec**: the row under the class: your class's three trees. **Auto**, the checkbox on the Spec line, takes the tree
  with the most points in the spec you picked under Talents (it shows in gold); click a tree to pick one by hand, which
  unticks Auto. Each spec remembers its own goal.
- **Custom**: the row under Spec lists your saved specs from Talents (New spec 1 and the rest), up to four. Click one to
  switch to it, with its talents, goals and gear plan; click it again to go back to the spec the game has active.
  **+ New** starts a saved spec with no talents and the gear you wear. Saved specs are your own class's.
- **Weights**: your spec's goals (each a set of stat weights); the one you pick ranks Top 10 and the BiS list. Hover one for what it values. See
  [Goals](#goals).
- **Top 10 / BiS list**: both follow the slot you select. **Top 10** lists the ten best items for that slot; with no
  slot selected it lists every slot's ten best, each slot under its own header (rings and trinkets once). **BiS list**
  is your goal's one best item per slot, the whole set (both rings or both trinkets for a ring or trinket), or just the
  selected slot's. Click the selected slot again to deselect it. Click a row to plan it.
- **Slot detail**: what you wear and what you've planned for the selected slot, then its **Top 10**:
  rank, name, source (dungeon, boss and drop chance; quest; vendor; crafted; reputation), and the difference from
  your planned item in goal points (or avoidance % for Avoid). **planned** marks the one in your plan; **Sim** puts an
  item in your sim (a custom sim when you pick), which adds it to Farm too, and reads **In sim** once it's there.
- **Row headers**: under the sets line, **Class**, **Spec** and **Weights** each have a small header with a divider over
  it, and a divider sets off the slot below them.
- **Equip theory** puts on your plan's items from your bags (out of combat). `/lab equip` does the same.

### Enchanting

A page of its own under Character (`/lab enchants`), laid out like Character: your model with every slot around it,
**Equipped** or **Theory**. Each slot names its enchant (the one on it now, read from the game, or the one you planned)
and is marked green when it's the best enchant for your goal, gold when a better one fits, and red when it can be
enchanted and has none. The weapons' enchants sit under the doll, with how many slots are enchanted.

- **A slot**: click it for every enchant that fits the planned item (or what you wear when nothing is planned), best
  for your goal first, with its stats, where it comes from and its score. Click one to plan it; **No enchant** clears
  the slot's plan.
- **Every slot**: with no slot picked, each slot's enchant now and the one planned, and **To get**: the planned
  enchants you don't have on yet, grouped by where they come from (Enchanting, a quest, a profession).
- **Best for every slot** plans the best enchant for your goal everywhere; **Plan what I have on** copies the enchants
  you wear into your plan. With Sim on, both go into the sim like any other change.

### Professions

A page under My Character (`/lab professions`): every profession and its recipes, with what you know.

- **Overview**: each profession with your skill and rank, how many recipes you know and your favorites.
- **All recipes**: every recipe by skill, with what it makes, where you learn it, its reagents (and how many you have),
  and **Known**, **Can learn** or **Needs** a higher skill. Search, **Show** (all, can learn now, known, not known) and
  **Sort** narrow it. Gathering professions also list the materials they bring in.
- **Favorites**: star a recipe (or right-click it) to keep it here. Shift-click a recipe to link what it makes.
- **Skill-Up Helper**: the cheapest route from your skill to a target, step by step, with training, the materials still
  to get (and how many are in your bags and bank) and totals: auction house, vendors, patterns, training, crafts and
  what the crafts sell for.
- **Profit**: every recipe that makes an item, with what it costs to craft, what it sells for and the profit, best
  first (sort by profit or margin). Prices come from vendors and your last auction house scan.
- **Merchant's Favor**: your currency, your standing with your camp and crates in your bags; every recipe your camp's
  vendor sells for it (read when you open the vendor) with price, standing and skill; the other rewards and how to earn
  more.
- **Trainers**: each rank with what it needs and where it's trained (Artisan by name), the trainers you've visited and
  the recipes they teach, with the prices you saw. Those prices go into the Skill-Up Helper's Training total.
- Your skills come from the game's skill list; open a profession window and every recipe you know there is read, so
  recipes new to Forever show up too.

### Talents

Your specs, one at a time, listed under **Talents** in the sidebar: **Primary** and **Secondary** read from the game (a
green dot marks the active one), then a small **Sim mode** header over your **saved specs** and **+ New spec**. On other
pages the sidebar shows only the spec you picked. When the list runs past the window, the sidebar scrolls with the mouse
wheel. The spec you pick drives the rest of the window: its tree picks your goals and the stat sheet's
role, and the Character page's **Plan** is that spec's gear (each spec keeps its own).

- **Trees**: drawn on the game's grid, four columns by seven rows, with the rank in a badge on each icon's corner and
  an arrow from a talent to the one it opens. Gold border at full rank, green part-way. Hover for the description at
  your rank and the next.
- **Your game specs** are read-only here (change them in the game's talent window). The one that isn't active is read
  through its own config; if the game won't show it, its last reading stays. **Save a copy** makes a saved spec.
- **Saved specs** are theory, like a Ret spec you might play: click a talent for one more rank, right-click for one
  less. The game's rules hold: no more points than you have, 5 points a row above a talent in its tree, and a talent
  behind an arrow needs the one before it at full rank. **Rename**, **Copy**, **Clear** and **Delete** (click twice).
  **+ New spec** starts one with no talents and what you wear.
- **Gear for this spec**: one item per slot, faded and red-edged while you don't own it. Fill it from **What I wear**,
  a **Gear set** from the game's Equipment Manager, or slot by slot on Character (click a slot). Items in your other
  specs' gear count for the farm list too, at low priority.
- **Ready to swap**: you own every piece (worn, in your bags, or seen in your bank), the talents fit the rules, and with
  that gear a tank spec is crit immune (Defense) and a melee spec is hit capped. Until then it lists what's missing.
  The Defense and hit are your live numbers with that gear swapped in, on the talents you have on now.
- **Tooltips**: hover a spec in the sidebar for its points, goal, gear and what's missing. An item's tooltip lists
  every spec whose gear holds it, **have** or **need**.
- **Export**: the spec's talents tree by tree, and its gear, as text.

### Gear sets

Every gear set you've made for your class, by spec, under **Theory Crafter**. `/lab gearsets` opens it.

- **Best for <goal>** comes first: the set the optimiser builds for the goal you picked.
- Then each spec's custom sims, the same ones as Character's Custom row. Click one to see every slot, item and
  enchant.
- **Sim it** turns Sim on with that set. **Copy** makes a new set from it (a copy of Best keeps today's BiS as it is).
  **Rename** and **Delete** (click twice) work on your own sets.
- **Export** gives a string to share: `LeonsAcademySet:1:name:CLASS:spec:goal:slot=item/enchant,...`. **Import a set**
  takes it back; items the addon doesn't know are skipped and counted.
- New sets show on Character's Custom row under Sim for their spec straight away.

### Stat weights

Edit, export and import the weights behind every goal, under **Theory Crafter** since 2.9.16. See
[Stat weights](#stat-weights). `/lab weights` opens it.

### Farm

The dungeon (or wing) with the most expected wanted drops per clear, from your plan, your farm stars and the
priorities you set, with drop chances from Wowhead's loot data. Below it, every dungeon with what's left to get there.
**Mark cleared** (or `/lab cleared` inside the dungeon) hides a dungeon until the daily reset.

### Item database

Every item Leon's Academy knows, in one list, at the top of **Bulwark**. `/lab items` opens it.

- **Search** by part of a name or where it comes from (a dungeon or boss, a vendor, Crafting).
- **Slot** buttons, **Source** (Dungeons, Raids, Crafting, Quests, Vendors, Reputation, PvP, World drops; click for the
  next, right-click for the one before) and **Usable by me**. **Clear filters** undoes them all.
- **Sort by** your goal's score (your weights, like Top 10), item level or name. The first 100 show; narrow the list
  for the rest.
- Each row shows the item, its slot, item level, source and stats, **Wearing** or **Have** when it's yours, and its
  points for your goal. Hover for the tooltip; **Sim** puts it in your theory (rings and trinkets replace the lower
  scoring of your two).

### Tiered sets and Dungeon sets

**Tiered sets** (Dungeon sets before 2.9.18) is your class's Tier 0 and Tier 0.5 checklist. A Tier 0 piece ticks itself
when you have the Tier 0.5 piece it became, since the Pre-Raid .5 quests take it. **Dungeon sets** (Other dungeon sets
before 2.9.18) is every other level 50-60 dungeon set the same way.

### Dungeons

Every dungeon and wing (then the raids) with what each boss drops, from WoWSims Forever's item sources and Wowhead's
drop chances: blue and better gear for level 50 and up, plus green trinkets and ranged items. Pick a dungeon on the left
(it opens on the one you're in); the gold number beside it counts the items for your goal you don't have yet. Each item shows what
it is, its drop chance, and its marks: **BiS** for your goal, its rank in your goal's top 15 (**#3 DPS**), **Plan**,
and **Have** if you own or wear it. **Usable by me** hides what your class can't wear or wield (off: shown in grey);
**Goal picks** keeps only BiS, ranked and planned items. **Gear Hunter** (was Farm) adds an item to your farm list. Random-suffix items
are one row; the rank is for the suffix that suits your goal best. Raid items aren't ranked for goals, so they carry
only Plan and Have. Some loot has no boss in the data and sits under Trash, or under the dungeon without a wing.

### Raids

The three WoW: Forever raids that opened December 9, 2026: **Hyjal Summit** (20 players, 13 bosses), **The Barrow
Deeps** (10 players, 8 bosses) and **Onyxia's Lair** (40 players). Each has a weekly lockout. Pick one on the left.

- **How to get in:** where the raid is and what unlocks it. Hyjal Summit is open to every level 60. The Barrow Deeps
  opens its first five bosses to everyone; the last three sit behind the Vord'anaar Prison door, which needs the Brooch
  of the Wardens (five Corrupted Shards and Watchers reputation). Onyxia's Lair needs the Drakefire Amulet; the page
  shows your faction's quest chain, and **Horde chain** or **Alliance chain** shows the other.
- **Bosses and loot:** every boss by wing, with the loot seen in raid logs, marked **Plan** and **Have** like the
  Dungeons page (raid items aren't ranked for goals). Tier tokens are listed by name. **Usable by me** hides what your
  class can't use; **Gear Hunter** (was Farm) adds an item to your farm list.
- **The Watchers reputation** (The Barrow Deeps): how it's earned and the sixteen rings its quartermaster sells.
- **Notes**, **Not confirmed yet** and **Sources**: what no source has settled is kept apart, and a click on a source
  puts its address in a box to copy.

The raids' loot and bosses come from `tools/raids.json` (sources and open questions in
[`docs/research/raids.md`](docs/research/raids.md)). Drop chances aren't known yet. `/lab raids` opens the page.


### Gear

Equip your plan from your bags, or make what you wear your new plan. `/lab gear` opens it.

**My sets**: build gear sets from items you own. **New from what I wear** or **New empty set**, then click a slot for
the items you own for it (best for your goal first; right-click empties it), click the icon to pick one of its items'
icons, and **Equip** (or `/lab set name`) or **Plan this set**. Up to 8 sets.

### Planning tools

- **Sim any class**: turn Sim on and pick a class icon on Character's Class row. Its specs, goals, the gear it can wear,
  rankings, BiS list and enchants. Save keeps it as a character on the Characters row. Each class keeps its own plan; the stat sheet and talent trees stay your character's (the game
  only gives an addon your own class's tree).
- **Enchants**: pick a slot on Character, then **Plan an enchant** for every enchant that fits it (your class's arcanum,
  shield enchants on a shield, two-hand enchants on a two-hander), best for your goal first. **Best for every slot**
  plans them all. Planned enchants count in your plan's numbers and the strip under the doll. The **Enchanting** page
  shows every slot's enchant at once.
- **Every item**: all items in WoWSims Forever's database, every level and quality, and every enchant. Rankings leave
  out green and below-50 gear unless Settings, Items, **Rank green and low-level items** is on.
- **Upgrade marks**: a gold star on items in your plan, a green arrow on upgrades for your goal, in your bags (the game's
  and bag addons built on its item buttons, EllesmereUIBags included), the loot roll window and quest rewards.
- **Search** beside the title: items, pages, goals, dungeons and bosses. Enter or a click goes there; Shift-click an item to
  link it in chat.
- **What's new**: after each update a box shows the newest changelog section, once; `/lab news` shows it again.
- **Feature guide**: every feature, page by page, a line or two each. It shows after an update, once, after What's
  new. Tick **Don't show this after updates** to stop that (saved for your whole account; Settings turns it back on).
  `/lab guide`, What's new's **Feature guide** button and Settings' **Open the feature guide** open it any time.

### Settings

Boss level, Precision, tooltips, the small Defense panel, the minimap button, item comparison, the stat sheet beside the
character screen, and the theme. See [Settings](#settings).

### WoWSims data

**WoWSims data** under Tools shows every raw number behind the weights, so you can check the math or challenge it: pick
a goal to see each stat's raw sim value, how it's worked out (for EHP, the TMI column divided by Stamina's TMI; for
Threat, TPS divided by spell damage's TPS plus that; for Retribution, the shipped weight per rating point times the
rating per 1%), what the goal ships, and whether they match. Below that sit the raw WoWSims runs and shipped weight
sets for the class and spec you picked, each closed until you click its header: first the one behind the goal you
picked, then the class's others. Then the rating table, and the source and licence. The same tables are in
[`docs/research/wowsims-math.md`](docs/research/wowsims-math.md). To challenge a number, sim it at wowsims.com/forever
(Stat Weights) with the settings shown and open an issue. `/lab sims` opens it.

### The SIMS tab

The **SIMS** tab under STATS on the window's edge: where your goal's weights come from (and each weight per 1% and per
rating point), WoWSims Forever's Protection run (threat, survival and spike weights per stat), the Retribution presets,
the rating table, which specs WoWSims has no weights for yet, and when it was last checked.

## The stat sheet

Open it with the **STATS** tab on the window's right edge, or `/lab stats`. It also takes the place of the game's own
stats in your character screen (Settings: "Stat sheet in the character screen"; turn "...in place of the game's
stats" off to have it beside the window instead). In WoW: Forever it covers the stats list on the right pane's
Character tab, and sits beside the window on Equipment and Titles or when that pane is folded away. The **Leon's
Academy** button under the character screen's bottom right corner opens the whole window.

Every number is read live from the game. In combat the game hides some values from addons ("secret values"); the
sheet then keeps the last reading and says so in its subtitle.

While **Sim** is on (Character page), the three headline tiles and the Overview's Attributes show the sim'd character
instead: each number with the sim's gain (green), loss (red) or no change (grey =) against what you wear beside it,
and the subtitle names the sim. Paper DPS comes from the game's own weapon swing, so its tile stays live and shows the
sim's attack power change. The other tabs stay live. Turn Sim off and the sheet is all live again.

**Show as** (Auto, Tank, DPS, Healer; DPS shows melee, ranged or caster) picks the three headline tiles on every tab: Tank shows avoidance (and
with block, and with Holy Shield up), effective health and Defense; Melee paper DPS, hit and expertise; Caster spell
power, spell hit and spell crit; Healer healing, heal crit and regen while casting. Auto uses your spec's role (a Feral
druid in Bear Form counts as a tank); with no talents yet it falls back to Righteous Fury, your shield and your gear.

| Tab | What it shows |
|---|---|
| **Overview** | **Attributes**: each of Strength, Agility, Stamina, Intellect and Spirit with what it gives you (AP and block value; crit, dodge and armor; health; mana and spell crit; health and mana regen), from the game's own conversions. **What +10 of each gets you**, by role, with bars. **Now and with your plan**: Defense, the chance a boss crits you, miss + dodge + parry, the total with block (uncrushable at 102.4%), hit, expertise, health and effective health, now and with your plan swapped in, coloured better or worse. |
| **Defense** | Armor and its damage reduction against your boss. The Defense skill bar (what the points over your level's cap give) and the crit-immune bar (440 vs a level 63 boss, 435 vs 62). Dodge, parry, block, block value. Resistances as coloured chips with what a boss's spells lose to each. Health regen. **When you're swung at**: where a level 60 enemy's and a raid boss's swings land (miss, dodge, parry, block, crit, crush, hit), each with avoid and avoid with block. **Uncrushable**: how far from 102.4%. |
| **Offense** | Attack power and what it adds in DPS, crit, haste, weapon damage and swing speed, paper DPS. **Caps**: weapon skill, hit against a boss (percent and rating), the dual-wield white-hit cap (27%) when you hold a weapon in each hand, expertise (percent, rating and points), and the crit cap for white hits. **Where your swings go**: miss, dodge, glance, crit and hit against a boss from behind (a dual-wielder's extra misses included), with real DPS after glancing. **Ranged** (with a bow, gun, crossbow, wand or thrown weapon, or as a Hunter): ranged hit against its 8% cap. Holy damage, spell crit, spell hit, healing. |
| **Healing** | Mana, healing, regen resting and while casting. **Your heals**: each heal your class has that you know (Paladin, Priest, Druid, Shaman) with cast time, mana, average heal, heal per second, heal per mana and casts from full. |
| **Gear** | **Summary**: item level, durability, weapon damage, swing and DPS. **Your items give**: everything your gear adds up to (enchants and buffs not included). **Weakest pieces**: your four lowest item levels, with your plan's pick for each. **Accuracy check**: every item you wear, the game's own stats against the addon's database. |
| **Talents** | For Paladins, **Procs and what they add**: avoidance with Holy Shield up and with a Redoubt proc; Improved Righteous Fury and Iron Creed, and the physical damage you take with them. Then, for any class, **every talent you have**, tree by tree: rank, its description at your rank (from the game, so hotfixes show), and whether it's active, passive or hidden in combat. |

Click a section heading to fold it; folds are remembered.

## Goals

A goal is what the optimiser gears for. Each has weights (points per stat) that you can change on the Stat weights page.

| Spec | Goal | What it values | Weights from |
|---|---|---|---|
| Protection | **EHP** | Survival: Stamina, dodge, parry, expertise (Seal of Fury absorbs), armor; Defense held at the cap | WoWSims Forever sim (TMI) |
| Protection | **Threat** | Threat while staying alive: threat and survival one to one | WoWSims Forever sim (TPS + TMI) |
| Protection | **DPS** | Damage and fast pulls while tanking dungeons: spell power, Intellect, mana per 5; Defense not held | Leon's Academy |
| Protection | **Avoid** | Miss, dodge, parry and block against a boss, in % | the game's formulas |
| Retribution | **DPS** | Two-handed melee, Unsealed Wrath: hit, expertise, crit, Strength, spell damage | WoWSims Forever (MIT) |
| Retribution | **Holy Shock** | Two-handed melee with Holy Shock: more spell damage and crit | WoWSims Forever (MIT) |
| Holy | **Healing** | Healing, Intellect, crit, mana per 5 | Leon's Academy |
| Holy | **Shockadin** | Holy spell damage: spell power, crit, Intellect, spell hit to 16% | Leon's Academy (preview) |
| every spec | **440 Defense** | Crit immune first: Defense 10 a point until 440, then EHP's survival weights. Yours to change or replace with an imported string | you |
| every spec | **Forever gear** | The community's hand-built level 60 weights, one set per tree (Feral: Cat and Bear); relics borrow the spec's simmed worth | Geared Forever 1.4 (GPL-3.0), via `tools/forever_gear.py` |

The old Aggressive Threat goal is gone: it was Threat with nothing for survival, which you can build on the 440 Defense goal if you want it.
WoWSims Forever is the default source: Retribution's two goals use its shipped weights, and EHP and Threat come from
its Stat Weights tool run on its default pre-raid Protection set (`docs/research/snapshots/`). Intellect isn't simmed
for Protection, so those goals keep a small weight for mana. Healing, DPS (Protection) and Shockadin are still Leon's Academy's own
until WoWSims has weights for them. Tank goals hold the Defense cap: Defense counts in full until you're crit immune. Tank goals rank only the best armor your class
wears (plate for paladins and warriors, leather for druids); the 440 Defense goal has a switch for that ("Custom: best armor only"
on the Stat weights page). Rankings hold only items your class can wear and wield, and a class that carries a shield skips
two-handers for tank and healing goals and tanks with a shield. Raid and PvP-only items are left out of the rankings.

### Why the picks differ from other tools

Leon's Academy's picks can differ from another tool's for four reasons, usually together:

1. **The goal.** A tool's single "Protection" list is one blend; here DPS, EHP, Threat, Avoid and 440 Defense each
   rank differently. Compare like with like (Threat is the closest to a general Protection list).
2. **The weights.** Leon's Academy uses WoWSims Forever's sims (see the WoWSims data page); hand-built weights tend to
   agree on hit and crit and disagree on how much avoidance and expertise are worth.
3. **Caps.** Leon's Academy stops counting hit past 8% and expertise past 6.5% (14% for tanks) for your gear; a tool
   without caps counts every point.
4. **What it compares with.** Many tools show the gain over what you wear; the top picks here show points against your
   plan's item for the slot (with Plan selected) or the item's own score.

## Stat weights

The **Stat weights** page picks a goal from the **Goal** dropdown on the left: your spec's goals first (the one you
picked is marked), then your class's other specs, then every other class. Each class is a heading you click to open or
close; yours starts open, and its specs are subheadings under it. Goals for any spec come last. The weights show and
can be edited on the right. It opens
on the goal you picked on Character and follows it when you pick another; picking one of your spec's goals here picks
it on Character too. Avoid's weights show but are fixed.

- **Units.** Hit, crit, expertise, dodge, parry and block are weighted **per 1%**, the way Forever's items and character
  sheet show them. Each row also shows the weight **per rating point** (10 hit, 14 crit, 10 expertise, 12 dodge,
  15 parry, 5 block rating per 1%). Everything else is per point. A goal's scale is its own: only the ratios inside a
  goal matter.
- **Caps** (switch at the bottom left, on by default). Hit counts up to the hit cap (8% melee; 16% spell hit for
  Shockadin) and nothing past it. Expertise counts its full weight up to 6.5% (no more dodges), its "6.5-14%" weight
  up to 14% (fewer parries, which matter only from the front, so tank goals keep half by default) and nothing past it.
  Defense counts its "to the cap" weight up to the crit-immune target and its "past the cap" weight after. An item is
  judged against your stats **without** what you wear in its slot, so a hit item stops ranking high once your other
  gear caps you.
- **Edit** a box and press Enter. Every ranking updates at once: top picks, tooltip ranks. Edited goals are marked, and
  **WAS** shows the default beside any weight you changed.
- The buttons sit in two rows. **Share and copy this goal**: Export, Import, Copy, Rename, Delete. **Start over**:
  Reset this goal, Start from EHP (or Threat), Restore all to defaults.
- **Copy**, **Rename** and **Delete**: Copy makes your own goal from the one shown, with its
  weights, listed right after it for the same spec. Rename and Delete (click twice) work on your copies only; a spec
  that used a deleted copy goes back to the goal it came from.
- **Reset this goal** undoes your edits for the goal. **Start from EHP** (or Threat) copies another goal's weights in.
- **Restore all to defaults** (click twice) puts every goal's weights back to default, your copies' too (they take
  the weights of the goal they came from), and turns Drop weights at caps and Custom's best armor only back on. Your
  copies stay.
- **Export** gives a string to share:
  `LeonsAcademy:1:threat:Threat:st=0.15,hi=12,cr=8,ex=8,ex2=4,sp=1,hd=1,in=0.25,...`
- **Import** takes that string, or a **Pawn** string: `( Pawn: v1: "Name": Stamina=1, HitRating=1.2, ... )`. Pawn's
  rating weights are converted to per 1%. `ExpertiseRating` is per rating, `Expertise` per 1%, `ExpertisePoint` per
  0.25% point (the unit some addons use). Stats it doesn't know are listed as skipped. Import replaces the selected
  goal's weights; Reset brings the defaults back.

Weight keys, for strings: `st` Stamina, `hp` health, `ar` armor, `ba` bonus armor, `df` Defense to the cap, `dfx` Defense
past it, `dg` dodge, `pa` parry, `bl` block, `bv` block value, `sr` Strength, `ag` Agility, `ap` attack power, `hi` hit to
the cap, `cr` crit, `ex` expertise to 6.5%, `ex2` expertise 6.5-14%, `sp` spell damage, `hd` holy damage, `hl` healing,
`in` Intellect, `sv` Spirit, `mp` mana per 5, `h5` health per 5, `hs` haste, `rap` ranged attack power, `fap` feral
attack power, `rhi` ranged hit, `scr` spell crit, `fsk` feral combat skill, `dps` main hand weapon DPS, `odps` off hand
weapon DPS, `rdps` ranged weapon DPS, `ad` `fd` `frd` `nd` `shd` arcane, fire, frost, nature and shadow damage, `spn`
spell penetration. Pawn's `HasteRating`, `MainHandDps`, `OffHandDps`, `RangedDps`, school damage and
`SpellPenetration` import too.

## Item tooltips

Hover any item (bags, links, vendors, loot):

Sections are colour-coded and separated: **Leon's Academy** (pink) with the ranks (gold for a top 3), then **Source**,
your plan, then **If you wear it** (gold) with each change green or red.

- **Ranks**: its best three ranks among your spec's goals' top 10 for its slot (for example "#2 Threat · #5 EHP").
- **Source**: where it comes from, with kill counts for drops, and whether you've collected it or it's in your plan.
- **Instead of ...**: what changes if you put it on instead of what you wear in that slot: Defense (and how far from
  crit immune), avoidance against your boss, health, armor, effective health (and %), block value, spell power, hit and
  expertise. A two-hander is compared with both hands, and anything that takes your shield off loses the shield's
  block chance and block value ("no shield"). A ring or trinket is compared with whichever of your two it would
  replace to most gain.

Turn the lines off in Settings, or `/lab tips`.

## How the numbers are worked out

The full chart (each stat's rating per 1%, cap, the game call that reads it, and its keys) is
[`docs/STATS.md`](docs/STATS.md). The short version:

- **Live first.** Every number comes from the game's API through `Live.lua`: `UnitDefenseSkill` for Defense,
  `GetCombatRatingBonus` for hit and expertise, `C_PaperDollInfo.GetArmorEffectiveness` for armor, and so on. The
  formulas below are fallbacks and the parts the game doesn't report.
- **Ratings** (Forever, flat at every level; hit and crit shared by melee, ranged and spells): 10 hit, 14 crit,
  10 haste, 10 expertise, 12 dodge, 15 parry, 5 block per 1%; 1 Defense rating per skill point. Stamina gives 15 health
  a point (since 1 December 2026).
- **Defense.** Each point over 5 × your level adds 0.04% each to miss, dodge, parry and block, and takes 0.04% off the
  chance to be crit. A level 63 boss crits you at 5 + (315 − Defense) × 0.04%: 440 Defense makes that zero.
- **Avoid, with block, uncrushable.** *Avoid* is miss + dodge + parry: those swings do nothing. A block still lands
  (less your block value), so it's shown apart: *with block*. *Uncrushable* means miss + dodge + parry + block reach
  102.4% against a level 63 boss, which pushes crushing blows off the table. Each level an enemy has over you takes 0.2%
  off each of miss, dodge, parry and block: that's why sheets that measure against an enemy your own level show more.
- **Effective health** = health ÷ (1 − armor reduction against your boss).
- **Your plan** = your live character sheet with the plan's items swapped in for what you wear.
- **Talents** come from your own talent tree with the numbers in each talent's description at your rank, never
  hard-coded: Forever's hotfixes change them.

## Commands

`/lab` and `/bulwark` are the same.

| Command | What it does |
|---|---|
| `/lab` | Open or close the window |
| `/lab set name` | Equip one of My sets |
| `/lab measured`, `/lab measured reset` | Measured swings at you so far, or start again |
| `/lab news` | The What's new box |
| `/lab guide` | The feature guide: every feature, page by page |
| `/lab stats` (or `sheet`) | Open the stat sheet |
| `/lab talents` | Open Talents |
| `/lab farm` | Open Farm |
| `/lab dungeons` (or `loot`) | Open Dungeons |
| `/lab raids` (or `raid`) | Open Raids |
| `/lab gearsets` | Open Gear sets |
| `/lab items` | Open the Item database |
| `/lab weights` | Open Stat weights |
| `/lab sims` | Open WoWSims data (the raw sim numbers and the math) |
| `/lab gear` (or `sync`), `/lab settings` | Open Gear, or Settings |
| `/lab spec auto` or `1`-`3` | Your spec: from your talent points, or one of your class's trees (left to right) |
| `/lab check` | Accuracy check: the game's item stats against the addon's, as copyable text |
| `/lab selftest` | Self-check: the addon tests itself in game and saves the results for your PC (see [Self-check](#self-check)) |
| `/lab equip` | Put on your plan from your bags |
| `/lab cleared [dungeon]` | Mark or unmark today's clear (default: where you are) |
| `/lab boss 62` or `63` | Boss level for every target: 435 or 440 Defense, hit and swing tables |
| `/lab precision 0-3` | Your Precision talent, used only when the game doesn't report your hit |
| `/lab tips` | Item tooltip lines on or off |
| `/lab mini` | The small on-screen Defense panel on or off (drag to move) |
| `/lab reset` | Move the window and the panel back to the middle |
| `/lab help` | List the commands in chat (so does anything it doesn't know) |

`/blw` and `/bulwark` do the same as `/lab`.

## Settings

On the **Settings** page (and in OneForAll's settings, if you use it):

| Setting | Default | What it does |
|---|---|---|
| Boss level | 63 | Level 63 raid bosses (440 Defense) or level 62 dungeon bosses (435) |
| Precision | from the game | Fallback hit from the Precision talent when the game gives none |
| Leon's Academy lines in item tooltips | on | Ranks, source, collected |
| Compare items with what you wear | on | The "Instead of ..." block |
| Small Defense panel on screen | off | Defense / target and how often bosses crit you; drag to move |
| Minimap button | on | Left-click opens the window, right-click the stat sheet |
| Stat sheet in the character screen | on | The stat sheet shows with your character screen |
| ...in place of the game's stats | on | It covers the game's own stats pane (off: beside the window). Turning it off brings the game's stats back |
| Theme | Paladin | Accent colour: every class colour, plus Light's Hope, Forsaken, Blackrock, Naxxramas, Scarlet Crusade, Undermine. Reload to apply |
| Show the feature guide after updates | on | The feature guide after What's new, once per update (saved for your whole account) |
| Drop weights at caps | on | On the Stat weights page; see [Stat weights](#stat-weights) |
| Custom: best armor only | on | On the Stat weights page |

## Other addons

- **OneForAll**: Leon's Academy adds its own page and a settings page to OneForAll's window through its public API.
- **EllesmereUI and any LibDataBroker display**: a "Bulwark" launcher shows Defense / target; click it to open the
  window. EllesmereUI's minimap collects the minimap button.
- **StatSheet**: works side by side. Numbers can differ where the two count things differently (see
  [Troubleshooting](#troubleshooting)).

Leon's Academy never writes to another addon's frames or saved data.

## Accuracy and limits

- **Combat hides some values.** Inside instances the game can hide stats and auras from addons; the sheet and panel
  keep the last reading and say so.
- **Estimates**, marked where they appear: paper DPS and real DPS against a boss, the size of each heal (tooltip base
  plus your healing × cast time ÷ 3.5 s), what +10 of a stat gets you, and your plan's numbers.
- **Item data** comes from WoWSims Forever's database for every class, built into `Data.lua`; the addon shows what your
  class can wear and wield (WoWSims Forever's class rules, `tools/classes.json`). `/lab check` compares it with the game's
  own item data for what you wear. "Your items give" leaves out enchants and buffs.
- **No internet in game.** Addons can't reach websites or databases while you play: everything live comes from the
  game itself; outside data (items, drop chances, weights) is built in when the addon is released.
- **Weights are choices**, not facts: a weight blends goals (threat, survival, damage) at one gear point. The defaults
  are documented, editable and exportable; see [Research](#research-and-keeping-it-current).

## Troubleshooting

- **Wrong spec.** Auto takes the tree with the most talent points. Pick one at the top of Character or on Talents, or
  `/lab spec 2`.
- **Other classes.** The stat sheet and Talents work for every class; gear goals are Paladin-only for now, though the item data covers every class.

- **The window or stat sheet doesn't open after an update.** Try `/reload` first; if an update added a file (2.6.0
  added `Talents.lua`) and it still fails, restart the game. If it fails after that, the chat shows the error: send it
  with a screenshot.
- **Defense shows 300 or "+0 from talents".** You're on a very old version: update and restart.
- **Slot labels like "+14 Str / +20 Stam" beside your character's items** come from EllesmereUI (its character sheet's
  "show item stats" option), not from Leon's Academy.
- **Avoidance differs from StatSheet.** StatSheet's "avoid" is miss + dodge + parry against an enemy your own level.
  Leon's Academy shows it against your boss (0.2% less of each per level), and shows "with block" separately.
- **An item comparison looks wrong.** Check the "Instead of" name: a ring or trinket compares with whichever of your
  two it would best replace; a two-hander with both hands. Run `/lab check` to see if the item data matches the game.
- **Rankings changed after I got more hit.** That's the caps: hit past the cap is worth nothing. Turn "Drop weights at
  caps" off on the Stat weights page to rank without them.
- **The window is off screen.** `/lab reset`.

### Self-check

`/lab selftest` (or `/lab test`) has the addon test itself in the game, then saves what it found where a script on
your PC can read it. Use it after installing a new build, or when something looks broken.

1. Install the build: copy `addon/Bulwark` into `World of Warcraft\_forever_\Interface\AddOns\`. The first time
   (it adds `SelfCheck.lua`), **restart the game**; `/reload` isn't enough for a new file.
2. Out of combat, type `/lab selftest`. It takes a second: it opens each page, the stat sheet and your character
   screen, switches goals and specs for a moment, and puts all of it back when it's done. The result shows in chat and
   in a copyable box.
3. `/reload` (or log out). The game writes the results to
   `WTF\Account\<account>\SavedVariables\Bulwark.lua`.
4. On your PC: `python tools/read_selfcheck.py`. It finds the file under your WoW: Forever install (any account
   name) and prints the newest run. Pass the game folder if it's somewhere unusual:
   `python tools/read_selfcheck.py "D:\Games\World of Warcraft"`. `--all` prints every saved run, `--json` the newest
   as JSON. It exits 1 when a check failed.

Each check says **pass**, **warn**, **fail** or **skip**. Skip means this build or this character doesn't have what
the check tests (a feature from another branch, a second talent spec, the Equipment Manager), so it isn't a failure.
The run records the addon version, client build, your class, spec and goal, and the time. Separately, the addon keeps
the last 40 Lua errors it raised or reported in chat while you played, so a `/reload` saves those too, even without
running the check. Layout and overlap still need your eyes: send a screenshot for those.

## Research and keeping it current

- [`docs/STATS.md`](docs/STATS.md): every conversion, cap and the game call that reads it.
- [`docs/research/`](docs/research/): the stat weight research in our own words (summary, every reference, sources
  and their licences, corrections log) and the last snapshot of WoWSims Forever's weights and constants.
- `python tools/research_check.py` rechecks it all against WoWSims Forever and lists guides to reread; `--write` saves
  the new snapshot; `--compare --addons "<AddOns folder>"` lines our weights up with WoWSims', OneForAll's and any
  other tool's, read on your machine. What to do with each kind of change is in [`docs/research/README.md`](docs/research/README.md).

## Development

| Folder | What it is |
|---|---|
| `addon/Bulwark/` | The addon. TOC load order: `Data.lua` (built item and goal data), `Live.lua` (every live read), `Core.lua` (saved data, events, tooltips, slash commands, weights engine `NS.W`), `Talents.lua` (talent trees, your spec, the Talents page), `Sheet.lua` (stat sheet and Stat weights page), `Dungeons.lua` (Dungeons page), `UI.lua` (window), `Integrations.lua` (minimap, LibDataBroker, OneForAll); `Fonts/` (the title's script font and its license) |
| `tools/` | `build_items.py` (WoWSims Forever database → `data/items.json`), `build_professions.py` (recipes → `data/professions.json`), `build_addon_data.py` (items + `goals.json` + `classes.json` → `Data.lua`), `goals.json` (goals and default weights), `trainers.json` (profession ranks, Artisan trainers, Merchant's Favor camps), `classes.json` (what each class can wear and wield, from `build_classes.py`), `research_check.py` |
| `.github/workflows/` | `test.yml` (tests on every push and pull request), `release.yml` (packages a tagged version) |
| `tests/` | `test_addon.py` runs the addon in Lua 5.1 on a mock of the WoW API (`mock_wow.lua`, `mock_ui.lua`) |
| `docs/` | Stat chart and research |
| `data/` | `items.json`, the item list built from the WoWSims Forever database |
| `.claude/skills/` | Skills for Claude on this repo: `test-addon`, `rebuild-data`, `ship-addon`, `wow-forever-api`, `forever-stats`, `stat-weights`, `refresh-research`, `grill-me` |
| Self-check | `addon/Bulwark/SelfCheck.lua` (`/lab selftest`, loads last, saves to `BulwarkCheckDB`), `tools/read_selfcheck.py` (prints its results on your PC), `tests/test_selfcheck.py` (runs it on the mock and reads the results back) |

```
pip install lupa
python tests/test_addon.py                                   # must print "all passed"
python tests/test_selfcheck.py                               # must print "all passed"
python tools/read_selfcheck.py                               # the in-game self-check's results
python tools/build_addon_data.py data/items.json addon/Bulwark/Data.lua
python tools/build_items.py <wowsims-forever>/assets/database/db.json data/items.json
python tools/build_classes.py <wowsims-forever>/ui/sim/player/classes/capabilities_auto_gen.ts <commit> tools/classes.json
python tools/research_check.py
```

Read [`AGENTS.md`](AGENTS.md) (how the code fits together, rules that bite) and [`GLOSSARY.md`](GLOSSARY.md) (the
words we use) before changing code. Never edit `Data.lua` by hand.

### Release

Tag a version (`git tag v2.5.1 && git push --tags`). GitHub Actions runs the tests and the BigWigs packager, which
builds the zip (just the `Bulwark` folder; `docs`, `tools`, `tests` and `data` stay out) and uploads it to GitHub
Releases and, once set up, CurseForge:

1. The CurseForge project exists: "Leon's Academy", ID 1866211.
2. Its ID is in `addon/Bulwark/Bulwark.toc`: `## X-Curse-Project-ID: 1866211` (since 2.9.72).
3. Create an API token (CurseForge > My API Tokens) and add it to this repo as the secret `CF_API_KEY`.

The packager uploads files only: the CurseForge project description is edited on CurseForge's site. Its text lives in
[`docs/curseforge-description.md`](docs/curseforge-description.md) (the same as the top of this README, up to "I'm a wizard."):
update both together, then paste it into CurseForge.

## Credits

- Item, enchant and set data, the Retribution weights and the sim engine:
  [WoWSims Forever](https://github.com/wowsims/forever) (MIT).
- Drop chances: Wowhead loot data.
- Title font: [Great Vibes](https://github.com/googlefonts/great-vibes) by Robert Leuschke (SIL Open Font License 1.1,
  `addon/Bulwark/Fonts/GreatVibes-OFL.txt`).
- The Forever gear weight sets: Geared Forever 1.4 by fistedwaffles05 (GPL-3.0), read from the copy OneForAll carries.
- Ideas and cross-checks: DevTanks (goals), StatSheet (the stat sheet's depth), OneForAll and Geared Forever (weights).
- Made by geckoz3 (Leon).
