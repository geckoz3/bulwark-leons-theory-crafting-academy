# Leon's Academy

**Theorycrafting for WoW: Forever, in game, built around the Protection Paladin.** Leon's Academy reads your character live from the
game, shows every tank number with what it means, ranks gear for the goal you pick, tells you where to farm it, and
compares any item with what you're wearing. It reads your talent spec and shows that spec's goals: Protection,
Retribution and Holy (with Shockadin) today, more classes to come.

The command is **`/lab`**. The project's code name is **Bulwark**: the addon folder and the saved data (`BulwarkDB`);
`/lab` and `/bulwark` still work.

- Game: WoW: Forever, client 1.60.x (interface 16001)
- Version: see `addon/Bulwark/Bulwark.toc` and [`CHANGELOG.md`](CHANGELOG.md)
- Licence: MIT ([`LICENSE`](LICENSE)); third-party data in [`THIRD_PARTY.md`](THIRD_PARTY.md)

## Contents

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

1. Get the zip from CurseForge or GitHub Releases, or copy `addon/Bulwark` from this repo.
2. Put the `Bulwark` folder in `World of Warcraft\_forever_\Interface\AddOns\` so you have
   `...\AddOns\Bulwark\Bulwark.toc`.
3. **Restart the game** the first time, and whenever an update adds a file. Otherwise `/reload` is enough.

Your settings, plan, weights and collection are saved per character in
`WTF\Account\<account>\<realm>\<character>\SavedVariables\Bulwark.lua`. Deleting that file resets the addon for that
character.

## Quick start

1. Type `/lab` (or click the minimap button). The window opens on **Character**.
2. At the top right, check your **spec** (Auto reads it from your talent points; click a tree to pick one), then pick
   a **goal** for it. Protection: DPS, EHP, Threat, Avoid, 440 Defense. Retribution: DPS, Holy Shock, 440 Defense.
   Holy: Healing, Shockadin, 440 Defense.
3. Click a slot on the paper doll. The right side lists the **top picks** for that slot and goal, with where each
   drops and how it compares with what you have planned. Click a pick to plan it; click **Farm** to add it to your
   farm list.
4. Open **Farm** to see which dungeon gives you the most of what you still need per clear.
5. Open **Talents** to see your trees, and switch to **Plan** to plan ranks.
6. Open the **stat sheet** (the STATS tab on the window's right edge, or in your character screen) for every number
   the game knows about your character, explained.
7. Hover any item anywhere: the tooltip says how it ranks and what it would change if you put it on.

## The window

`/lab` opens and closes it; drag the header to move it (`/lab reset` puts it back in the middle). The sidebar:
**Planner** (Character, Talents, Farm) and **Tools** (Stat weights, Gear, Settings), and at the bottom what you wear and
your plan, for your goal: Defense against the crit-immune target for tank goals, hit (and expertise) for damage goals,
spell hit for Shockadin, healing and mana for Healing.

### Character

- **Paper doll** with your 3D model (drag to turn) and every slot. **Wearing** shows what you have on; **Plan** shows
  the set you're working towards, each planned item green when you have it and gold while you still need it. **Set**
  puts any item set on you (Lightforge, Soulforge, Deathbone, Justice...), owned or not: `<` `>` pick the set, its
  pieces replace what you wear in their slots, the numbers update, and **Plan this set** puts its pieces in your plan.
- **The strip under the doll**: your goal's five most valuable stats (weight per point of item budget), now, with your
  plan or with the set; green or red where they differ from what you wear.
- **Spec**: Auto (the tree with the most talent points) or a tree you pick, to plan for another spec. Each spec
  remembers its own goal.
- **Goal buttons**: your spec's goals; the one you pick ranks the top picks. Hover one for what it values. See
  [Goals](#goals).
- **Top picks / BiS list**: **BiS list** shows your goal's best item for every slot at once (and, if you use
  OneForAll, its BiS pick for your spec in blue). Click a row to plan it.
- **Slot detail**: what you wear and what you've planned for the selected slot, then the **top picks** (up to 15):
  rank, name, source (dungeon, boss and drop chance; quest; vendor; crafted; reputation), and the difference from
  your planned item in goal points (or avoidance % for Avoid). **planned** marks the one in your plan; **Farm** stars an
  item for the farm list.
- **Equip plan** puts on your plan's items from your bags (out of combat). `/lab equip` does the same.
- The strip under the doll: Defense, dodge, parry, block and health for what you wear or your plan.

### Talents

Your class's three trees, read from the game: every talent with its icon, your rank, and its description at that rank
(hover). The tree with the most points is your spec (marked); **Use this spec** picks a tree instead.

- **Current**: what you have now.
- **Plan**: click a talent for one more rank, right-click for one less. Ranks above what you have show green, below red,
  and each tree shows planned points next to its points now. **Copy current** starts the plan from what you have;
  **Clear** empties it. The point total is checked against what you can spend; the game still checks row and
  prerequisite rules when you learn them.
- **Export**: your plan (or current talents) as text, tree by tree.

### Farm

The dungeon (or wing) with the most expected wanted drops per clear, from your plan, your farm stars and the
priorities you set, with drop chances from Wowhead's loot data. Below it, every dungeon with what's left to get there.
**Mark cleared** (or `/lab cleared` inside the dungeon) hides a dungeon until the daily reset.

### Stat weights

Edit, export and import the weights behind every goal. See [Stat weights](#stat-weights). `/lab weights` opens it.

### Gear

Equip your plan from your bags, or make what you wear your new plan. `/lab gear` opens it.

### Settings

Boss level, Precision, tooltips, the small Defense panel, the minimap button, item comparison, the stat sheet beside the
character screen, and the theme. See [Settings](#settings).

## The WoWSims tab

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

**Show as** (Auto, Tank, Melee, Caster, Healer) picks the three headline tiles on every tab: Tank shows avoidance (and
with block, and with Holy Shield up), effective health and Defense; Melee paper DPS, hit and expertise; Caster spell
power, spell hit and spell crit; Healer healing, heal crit and regen while casting. Auto uses your spec's role (a Feral
druid in Bear Form counts as a tank); with no talents yet it falls back to Righteous Fury, your shield and your gear.

| Tab | What it shows |
|---|---|
| **Overview** | **Attributes**: each of Strength, Agility, Stamina, Intellect and Spirit with what it gives you (AP and block value; crit, dodge and armor; health; mana and spell crit; health and mana regen), from the game's own conversions. **What +10 of each gets you**, by role, with bars. **Now and with your plan**: Defense, the chance a boss crits you, miss + dodge + parry, the total with block (uncrushable at 102.4%), hit, expertise, health and effective health, now and with your plan swapped in, coloured better or worse. |
| **Defense** | Armor and its damage reduction against your boss. The Defense skill bar (what the points over your level's cap give) and the crit-immune bar (440 vs a level 63 boss, 435 vs 62). Dodge, parry, block, block value. Resistances as coloured chips with what a boss's spells lose to each. Health regen. **When you're swung at**: where a level 60 enemy's and a raid boss's swings land (miss, dodge, parry, block, crit, crush, hit), each with avoid and avoid with block. **Uncrushable**: how far from 102.4%. |
| **Offense** | Attack power and what it adds in DPS, crit, haste, weapon damage and swing speed, paper DPS. **Caps**: weapon skill, hit against a boss (percent and rating), expertise (percent, rating and points), and the crit cap for white hits. **Where your swings go**: miss, dodge, glance, crit and hit against a boss from behind, with real DPS after glancing. Holy damage, spell crit, spell hit, healing. |
| **Healing** | Mana, healing, regen resting and while casting. **Your heals**: each heal your class has that you know (Paladin, Priest, Druid, Shaman) with cast time, mana, average heal, heal per second, heal per mana and casts from full. |
| **Gear** | **Summary**: item level, durability, weapon damage, swing and DPS. **Your items give**: everything your gear adds up to (enchants and buffs not included). **Weakest pieces**: your four lowest item levels, with your plan's pick for each. **Accuracy check**: every item you wear, the game's own stats against the addon's database. |
| **Talents** | For Paladins, **Procs and what they add**: avoidance with Holy Shield up and with a Redoubt proc; Improved Righteous Fury and Iron Creed, and the physical damage you take with them. Then, for any class, **every talent you have**, tree by tree: rank, its description at your rank (from the game, so hotfixes show), and whether it's active, passive or hidden in combat. |

Click a section heading to fold it; folds are remembered.

## Goals

Why do Leon's Academy's picks differ from OneForAll's (or another tool's)? Four reasons, usually together:

1. **The goal.** OneForAll's "Protection" is one blend; here DPS, EHP, Threat, Avoid and 440 Defense each rank
   differently. Compare like with like (Threat is the closest to OneForAll's Protection).
2. **The weights.** OneForAll uses Geared Forever's hand-built numbers; Leon's Academy uses WoWSims Forever's sims
   (see the SIMS tab). They agree on hit and crit and disagree on how much avoidance and expertise are worth.
3. **Caps.** Leon's Academy stops counting hit past 8% and expertise past 6.5% (14% for tanks) for your gear;
   OneForAll counts every point.
4. **What it compares with.** OneForAll shows the gain over what you wear; the top picks here show points against your
   plan's item for the slot (with Plan selected) or the item's own score.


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

The old Aggressive Threat goal is gone: it was Threat with nothing for survival, which Custom can do if you want it.
WoWSims Forever is the default source: Retribution's two goals use its shipped weights, and EHP and Threat come from
its Stat Weights tool run on its default pre-raid Protection set (`docs/research/snapshots/`). Intellect isn't simmed
for Protection, so those goals keep a small weight for mana. Healing, Dungeon and Shockadin are still Leon's Academy's own
until WoWSims has weights for them. Tank goals hold the Defense cap: Defense counts in full until you're crit immune. Tank goals rank plate only; Custom has
a switch for that. Raid and PvP-only items are left out of the rankings.

## Stat weights

The **Stat weights** page lists every goal on the left; pick one to see and edit its weights on the right.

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
- **Reset to default** undoes your edits for the goal. **Start from EHP** (or Threat) copies another goal's weights in.
- **Export** gives a string to share:
  `LeonsAcademy:1:threat:Threat:st=0.15,hi=12,cr=8,ex=8,ex2=4,sp=1,hd=1,in=0.25,...`
- **Import** takes that string, or a **Pawn** string: `( Pawn: v1: "Name": Stamina=1, HitRating=1.2, ... )`. Pawn's
  rating weights are converted to per 1%. `ExpertiseRating` is per rating, `Expertise` per 1%, `ExpertisePoint` per
  0.25% point (the unit some addons use). Stats it doesn't know are listed as skipped. Import replaces the selected
  goal's weights; Reset brings the defaults back.

Weight keys, for strings: `st` Stamina, `hp` health, `ar` armor, `ba` bonus armor, `df` Defense to the cap, `dfx` Defense
past it, `dg` dodge, `pa` parry, `bl` block, `bv` block value, `sr` Strength, `ag` Agility, `ap` attack power, `hi` hit to
the cap, `cr` crit, `ex` expertise to 6.5%, `ex2` expertise 6.5-14%, `sp` spell damage, `hd` holy damage, `hl` healing,
`in` Intellect, `sv` Spirit, `mp` mana per 5, `h5` health per 5.

## Item tooltips

Hover any item (bags, links, vendors, loot):

Sections are colour-coded and separated: **Leon's Academy** (pink) with the ranks (gold for a top 3), then **Source**,
**OneForAll BiS** (blue), your plan, then **If you wear it** (gold) with each change green or red.

- **Ranks**: its best three ranks among your spec's goals' top 10 for its slot (for example "#2 Threat · #5 EHP").
- **Source**: where it comes from, with kill counts for drops, and whether you've collected it or it's in your plan.
- **OneForAll pre-raid BiS** (if you use OneForAll): the item's rank on OneForAll's BiS lists for your class's specs,
  read live through its public API.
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
| `/lab stats` (or `sheet`) | Open the stat sheet |
| `/lab talents` | Open Talents |
| `/lab farm` | Open Farm |
| `/lab weights` | Open Stat weights |
| `/lab gear`, `/lab settings` | Open Gear, or Settings |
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
| `/lab help` | List the commands in chat |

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
| Drop weights at caps | on | On the Stat weights page; see [Stat weights](#stat-weights) |
| Custom: plate only | on | On the Stat weights page |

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
- **Item data** comes from WoWSims Forever's database, built into `Data.lua`. `/lab check` compares it with the game's
  own item data for what you wear. "Your items give" leaves out enchants and buffs.
- **No internet in game.** Addons can't reach websites or databases while you play: everything live comes from the
  game itself; outside data (items, drop chances, weights) is built in when the addon is released.
- **Weights are choices**, not facts: a weight blends goals (threat, survival, damage) at one gear point. The defaults
  are documented, editable and exportable; see [Research](#research-and-keeping-it-current).

## Troubleshooting

- **Wrong spec.** Auto takes the tree with the most talent points. Pick one at the top of Character or on Talents, or
  `/lab spec 2`.
- **Other classes.** The stat sheet and Talents work for every class; gear goals and item data are Paladin-only for now.

- **The window or stat sheet doesn't open after an update.** An update that adds a file needs a full game restart, not
  `/reload` (2.6.0 added `Talents.lua`). If it still fails, the chat shows the error: send it with a screenshot.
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
| `addon/Bulwark/` | The addon. TOC load order: `Data.lua` (built item and goal data), `Live.lua` (every live read), `Core.lua` (saved data, events, tooltips, slash commands, weights engine `NS.W`), `Talents.lua` (talent trees, your spec, the Talents page), `Sheet.lua` (stat sheet and Stat weights page), `UI.lua` (window), `Integrations.lua` (minimap, LibDataBroker, OneForAll) |
| `tools/` | `build_items.py` (WoWSims Forever database → `data/items.json`), `build_addon_data.py` (items + `goals.json` → `Data.lua`), `goals.json` (goals and default weights), `research_check.py` |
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
python tools/research_check.py
```

Read [`AGENTS.md`](AGENTS.md) (how the code fits together, rules that bite) and [`GLOSSARY.md`](GLOSSARY.md) (the
words we use) before changing code. Never edit `Data.lua` by hand.

### Release

Tag a version (`git tag v2.5.1 && git push --tags`). GitHub Actions runs the tests and the BigWigs packager, which
builds the zip (just the `Bulwark` folder; `docs`, `tools`, `tests` and `data` stay out) and uploads it to GitHub
Releases and, once set up, CurseForge:

1. Create the project on CurseForge (World of Warcraft > Addons), name "Leon's Academy".
2. Add its ID to `addon/Bulwark/Bulwark.toc`: `## X-Curse-Project-ID: 123456`.
3. Create an API token (CurseForge > My API Tokens) and add it to this repo as the secret `CF_API_KEY`.

## Credits

- Item, enchant and set data, the Retribution weights and the sim engine:
  [WoWSims Forever](https://github.com/wowsims/forever) (MIT).
- Drop chances: Wowhead loot data.
- Ideas and cross-checks: DevTanks (goals), StatSheet (the stat sheet's depth), OneForAll and Geared Forever (weights,
  cross-check only; none of their numbers ship).
- Made by geckoz3 (Leon).
