# Changelog

## 3.24.0 (2026-12-31)
- **Raids:** every boss in Hyjal Summit, The Barrow Deeps and Onyxia's Lair now lists its full loot and tier tokens,
  checked against Wowhead, timesaver.gg and WoWSims. Trash drops have their own section.
- **The Barrow Deeps:** loot for Del'lynar Songwood, Ravus and Darlissa, and Sonya Darkhallow (her name was misspelled),
  the optional boss Umbrinoth, and how to make the Brooch of the Wardens (Honored with The Watchers).
- **Item tooltips and BiS lists** know the new raid items, such as Parallax: BiS for Balance, Elemental and Smite with
  Rank raid loot on. The very rare item level 75 drops now rank too.
- **Tier pieces** say which boss drops their token.
- **Item stats** are up to date with the game's latest item changes, for raid, PvP and other gear. Rankings move with them.
- **Fixed:** six raid drops (Deceit, Dragonslayer's Javelin, Key to the Kingdom, Valiant's Waistguard, Ancient Verdict,
  Dream's Divide) ranked with Rank raid loot off, because the item data didn't say they drop in raids.

## 3.23.0 (2026-12-24)
- **Item tooltips** show other classes' top 15 slot ranks with raid loot enabled. Each qualifying class gets a row first on crowded items.
- **Gear comparisons** say Enemy dodge/parry reduction for attacks that are harder to dodge or parry.

## 3.22.10 (2026-12-20)
- **Fixed:** Ranking raid loot and PvP gear now skips items marked for a later phase, including the Blessed Qiraji Bulwark. Released rewards still follow your settings.

## 3.22.9 (2026-12-20)
- **Fixed:** the Character tab's stats column was still empty: the game's stats were hidden and Leon's Academy's stat
  sheet didn't show in their place. Your test showed the sheet there, in place and listed on top, yet drawn under the
  character window; moved off the window it showed at once. A higher level inside the window's layer isn't enough on
  Forever, so the sheet now sits one layer above the character window, as it did before 3.22.3. (`DK.layer` in `UI.lua`.)

## 3.22.8 (2026-12-20)
- **Fixed:** the Character tab's stats column was still empty. Your self-check showed the sheet shown, fully opaque and
  above the game's stats list, so another part of the character window was drawn over it. The sheet now finds the
  highest frame of the character window under its box and sits above that one, and moves up a layer if the game's
  levels run out. The self-check names that frame. (`DK.layer` and the new `DK.over` in `UI.lua`.)

## 3.22.7 (2026-12-20)
- **Self-check:** "Stat sheet in the character screen" now also says how the sheet is drawn (its layer, transparency,
  size and place, and the same for the window and the game's stats pane). The sheet reported "shown" while the stats
  column looked empty, and this tells which frame covers it.

## 3.22.6 (2026-12-19)
- **Fixed:** the Character tab's stats column was empty: the game's stats were hidden under the stat sheet, but the
  sheet itself was drawn under the right pane's dark backdrop, so neither showed. Since 3.22.3 the sheet took the
  window's own level, and Forever's right pane sits far above it. It now sits above the stats pane and its host too,
  still in the character screen's layer, so other windows still cover it. (`DK.layer` in `UI.lua`.)

## 3.22.5 (2026-12-19)
- **Fixed:** after 3.22.4, coming back to the Character tab could leave the window too wide with an empty stats column
  and no Leon's Academy stat sheet. The window sizing is back to how it worked up to 3.22.0: wider for the sheet on the
  Character tab, the game's own width on the others. The fixes that matter stay: the sheet hides off the Character tab
  (3.22.2) and sits in the character screen's layer (3.22.3). (`setWidths` in `UI.lua`: the tab check and its call to
  the game's `UpdateSize` are gone.)

## 3.22.4 (2026-12-19)
- **Fixed:** on the character screen's Reputation and PvP tabs, the column of tab buttons sat in the middle of the window,
  under the tab's own text, where it couldn't be clicked. Leon's Academy widens the right pane for its stat sheet on the
  Character tab and left it wide on the others. Leaving Character, it now puts the pane back to the game's width and
  lets the game size the window for the new tab (`setWidths` in `UI.lua`).

## 3.22.3 (2026-12-19)
- **Fixed:** the Leon's Academy stat sheet in the character screen drew over every other window (another addon's
  settings, bags), even when the character screen itself was behind them. It now sits at the character screen's own
  layer, just above it, so windows in front of the character screen are in front of the sheet too (`placeDock` in
  `UI.lua` set it to the HIGH strata).

## 3.22.2 (2026-12-19)
- **Fixed:** on the character screen's other tabs (Reputation, PvP...), the Leon's Academy stat sheet sat beside the window
  over the game's column of tabs, so there was no way back to Character. The sheet now shows only on the Character tab,
  over the game's stats; with **Replace the game's stats** off it sits past the tab column (`placeDock` in `UI.lua`).

## 3.22.1 (2026-12-19)
- **Fixed:** after clicking the character screen's PvP tab (or another tab than Character), the tab row under the window
  could disappear, leaving no way back to Character or Reputation. Leon's Academy widened the window for its stat sheet
  on every tab and fought the game's own size for the others (`setWidths` in `UI.lua`). It now changes the width only
  on the Character tab, and the other tabs keep the game's sizes.

## 3.22.0 (2026-12-19)
- **Short stat lines in tooltips** is a new switch in **Settings**, under **Show** (off by default). On, an item's long
  Equip: lines read as short stat lines: "+22 Healing", "+12 Spell Damage and Healing", "+20 Shadow Spell Damage",
  "+1% Dodge", "+7 Defense", "+28 Attack Power", "+4 Mana per 5 sec" and the like. Lines with a condition ("when
  fighting Undead") and procs stay as the game writes them, and the addon's scores don't change.

## 3.21.0 (2026-12-19)
- **Vendors** is a new page under **Bulwark**, after Raids: gear you buy, with every price. `/lab vendors` opens it.
  - **Booty Bay:** Pix Xizzix's level 60 belts (100 Tarnished Undermine Reals), cloaks and rings (75), trinkets (125)
    and relics (50), and how to earn reals.
  - **PvP quartermasters:** your faction's Premier gear in Stormwind or Orgrimmar. The blue set for Honor and Marks of
    Honor (no rank), each epic piece as its blue piece plus a Seal (rank 8 to 13), weapons (rank 14), cloaks (rank 3)
    and necklaces (rank 4).
  - **Battleground supply:** the reputation vendors for Warsong Gulch, Arathi Basin, Alterac Valley and Darkspear
    Islands, with the standing each item needs.
  - Items are marked BiS, ranked, Plan or Have like Dungeons, with **Hunt**, **Usable by me**, **Horde side** or
    **Alliance side**, and **Mark on map** for a pin on the vendor.
- **Gear Hunter** lists vendor gear your goal wants in a group per vendor, with its price ("Buy: 100 reals"), and a
  **Vendor** button opens it on the Vendors page. PvP quartermasters' gear counts only with **Rank PvP gear** on.
- **Item tooltips** say who sells an item on your side and for what: "Sold by Pix Xizzix, Booty Bay · 100 reals".
- **Pix Xizzix's prices** are now on every item he sells (some showed none), and the currency has its full name.

## 3.20.0 (2026-12-19)
- **Professions moved to the Bulwark section of the sidebar.** It now sits at the end of **Bulwark**, after Sets, instead
  of under My Character. The page itself is the same: Overview, recipes, Skill-Up Helper, Profit, Trainers and
  Merchant's Favor, and `/lab professions` still opens it.
  - **Enchanting** and **Librams and Arcanums** stay under My Character.
- **Feature guide** and README say where Professions is now. The README's sidebar list is brought up to date too.

## 3.19.0 (2026-12-19)
- **Skill-Up shopping list goes to Leon's Loot Goblin.** With Loot Goblin 2.17.0 or later loaded, the Skill-Up Helper's
  Shopping list row has a **To list** button (in place of Search). It sends every material the route still needs to
  buy, by item and how many, to Loot Goblin's new **Shopping lists** page as a list named after the profession and
  skill range ("Skill-Up: Tailoring 75-150"), and Loot Goblin opens on it.
  - No need to have the auction house open: send it anywhere, shop when you get there.
  - In Loot Goblin the list counts down as you buy (bags and bank), **Buy next** opens each material on its Browse page
    with How many filled in, and it adds up what's left to spend.
  - It follows the route exactly as the row did: after your bags and bank, without vendor reagents, with each buy or
    craft choice. Materials the game hasn't named yet go too (Loot Goblin goes by item).
  - Sending it again (after Recalculate, or after buying some) replaces that list in Loot Goblin with the new numbers.
  - Without Loot Goblin, or with an older one, the row searches the auction house as before. If Loot Goblin ever
    refuses a list, it says why in chat and searches instead.
- **Self-check:** the Skill-Up shopping list line says when lists go to Loot Goblin.

## 3.18.1 (2026-12-18)
**Fixed:**
- **Gear Hunter's Goal picks turns back on.** Once you set **Goal picks: off**, clicking it again left it off, so the page
  stayed on "No dungeon to run" with only your plan, Hunt and other specs counted. One click now switches it each way.
  - Cause: the button set the setting with `(c.huntPicks == false) and nil or false`, which is false both ways in Lua
    (`nil or false` is false). Gear Hunter's button in `Dungeons.lua` now sets it with a plain if.
- **`/lab gt` on its own switches the gold tracker on and off.** It only ever hid it, for the same reason
  (`GK.slash` in `Extras.lua`). `/lab gt show` and `/lab gt hide` were right and still are.

## 3.18.0 (2026-12-18)
- **Edges** in Settings > Look: **Rounded** (as before) or **Square** corners for the whole window: every card,
  button, list, menu and the window itself. Square draws sharp corners with a thin outline. Like the theme, it applies
  after a reload: the Reload to apply button shows until then. Leon's Loot Goblin has the same setting.

## 3.17.0 (2026-12-18)
- **Prices from Leon's Loot Goblin:** with Loot Goblin on, every auction price here is its **Goblin value** (the
  price an item really sells around, from 14 days of scans): the gold tracker's and dungeon tracker's loot, the
  shopping lists, set prices, Enchanting's costs and the Professions pages. Random-suffix gear gets that suffix's
  price. Without Loot Goblin, prices come from your last auction scan as before.
- **Gold and dungeon tracker item tooltips:** with Loot Goblin on, its tooltip lines (Goblin value, lowest, vendor
  and more) show on the item, and ours keep only **Counted at**, so prices aren't listed twice.

## 3.16.1 (2026-12-18)
- **Gold tracker and dungeon run tracker:** both are rounded cards in your theme's colour with the soft outline, like
  the window. Before, they were square panels with a gold header and a line in the theme's colour round them.
  - Their titles are in your theme's colour, and the header buttons (fold, pause, new session, lock, settings, hide)
    are small rounded buttons. They were square, gold-edged on brown.
  - The labels (Session total, Gold an hour, Time, Mobs XP, Gold) are soft grey, like the window's labels.
  - New session's button turns red while it waits for your second click.
  - The run tracker's instance picture sits just inside the card's edges, so the corners stay round.
- **The run tracker's loot popup** (rest the mouse on a boss) is a rounded card too.

## 3.16.0 (2026-12-18)
- **Version in the header:** the version you're running (v3.16.0) shows at the top right, just left of **Comment**,
  the same number as the AddOns list and CurseForge. **Sim** beside the art dropdown is a little narrower (60 wide,
  from 80) so the art name still shows whole.

## 3.15.3 (2026-12-18)
- **Your theme's colour, all the way:** the cards, sidebar, header, buttons, menus and the window now take on most of
  your theme's colour, not a hint of it. Paladin reads as dark rose, Mage as deep teal, Shaman as deep blue, Scarlet
  Crusade as dark red, Forsaken as dark green, and each place theme in its own colour. Brightness stays the same as
  before, so text reads as well. Priest stays close to grey. A theme change shows after Reload UI.

## 3.15.2 (2026-12-18)
**Fixed:**
- **Theme art: no brown strip along the bottom.** 3.14.6 cut the old loading screens' bottom band where it starts on
  Shadowfang Keep, but on Stratholme, Scholomance and others it starts a little higher, so a thin brown strip still
  showed along the bottom of the picture. The cut now sits above the highest of them.
  - Measured on the 3.14.6 screenshots: the band starts at 85% of the picture's height on Shadowfang Keep and 81% on
    Stratholme and Scholomance. The cut moved from 84% to 80% (`ART.FRAME` in UI.lua).

## 3.15.1 (2026-12-18)
- **Cards in your theme's colour:** the slate behind the text (cards, the sidebar, the header, buttons, menus and the
  window itself) now takes on your theme's colour, so Forsaken's cards lean green, Mage's blue and Scarlet Crusade's red.
  They keep the same brightness as before, so text reads just as well; only the colour changes. Priest's white accent
  leaves them close to grey. Text and muted text stay neutral. A new theme shows after Reload UI, like the accent.

## 3.15.0 (2026-12-18)
- **WoWSims data** now has the same look as the other pages: a rounded slate card with the soft outline and a divider
  under the title. Before, it was a square panel with a line in the theme's colour round it. The page lets the theme's
  picture through like the other cards, and follows **Game art** in Settings.
- **Group headings on WoWSims data and the stat sheet** (Attributes, Attack and the rest) are in your theme's colour,
  like the other pages' headings. They were gold whatever the theme.
- **The stat sheet and WoWSims flyouts** beside the window get the same rounded card. They stay solid, since they sit
  outside the window.
- **The STATS and SIMS tabs** on the window's right edge are rounded, with the soft outline and their letters in your
  theme's colour. They were square with gold letters.

## 3.14.6 (2026-12-18)
- **Theme art without the logo:** the older loading screens (Shadowfang Keep, Stratholme, Scholomance and the rest from
  the original game) came with the game's brown bands across the top and bottom and the World of Warcraft logo hanging
  over the top of the art. The bands and the logo clashed with the theme's colours behind the header. Now only the art
  between the bands shows, behind the window, in the art dropdown, in Settings > Look and in the large preview when
  you rest the mouse on a picture. The newer wide pictures, WoW: Forever's own (like Ruins of Lordaeron) and the
  later Darkmoon Island one have no bands or logo, so they show as before.
  - The cut was measured on Shadowfang Keep's screen: the top band and logo end about a quarter of the way down, and
    the bottom band starts at 85%. The original game's screens share that frame. If one still shows a bit of logo or
    band, send a screenshot and it gets its own cut.

## 3.14.5 (2026-12-18)
**Fixed:**
- **Gear Hunter, Dungeons and Raids lists now have their card behind them in game.** 3.9.0 added a card behind each of
  these lists, but in game the cards drew nothing, so the text sat straight on the theme art and was hard to read.
  Each list now sits on the same dark rounded card as the Item database page.
  - Why: the cards asked for 10px rounded corners, and the addon only ships corner pictures for 4, 8 and 12. With no
    picture for 10, the game drew an empty texture. The tests didn't see it, because the test game accepts any file.
  - Code: `SK.backdrop` (Themes.lua) asks for 12; `SK.shape` (UI.lua) snaps any other size to one Media has
    (`SK.snap`), which also fixes the address box in the Comment and Report issue window (it asked for 6).
  - Tests now check that every picture a texture asks for from Media is in the addon.

## 3.14.4 (2026-12-17)
Checked against another gold tracker over 1h 44m in Mount Hyjal. Cash and quest gold matched to the copper; the
8g 40s gap was all in item prices, mostly 8 greens. The other tracker counted them at the vendor price (98s each on
average); ours counted your auction scan's price, which was lower.

**Fixed:**
- **Vendor price first, auction price when it's higher.** An item never counts for less than a vendor pays. Your auction
  scan's price counts only when it's above the vendor price; soulbound and Poor items, items with no scan and items
  whose scan is under the vendor price count at the vendor price. Both the gold tracker and the dungeon run tracker.
  - Why a scan can sit under the vendor price: the auction addon keeps one price per item, the cheapest listing of any
    version of it. A green's price can be a cheap listing of the same item with another "of the ..." ending, or a
    scan from days ago.
  - Code: `LG.each` (Dungeons.lua) uses the scan only when `e.a >= e.v`.
- **Each Best loot item's tooltip shows how it was counted:** its auction scan price and how old it is, its vendor
  price, and which one counted and why. Code: `GK.priceLines` (Extras.lua).

## 3.14.3 (2026-12-17)
**Fixed:**
- **Every item a quest gives you counts, at its real price.** 3.14.2 counted quest rewards but skipped items a quest
  gives you as you accept it. Now those count too, like any other item: at their vendor price when they're soulbound
  or quest items (some sell for something), 0 when they sell for nothing. No item is skipped for being a quest item.
  - Items you buy from a vendor or take from mail still don't count: you paid for them or already had them.
  - Code: `GK.questReward()` and `GK.questEvent` (Extras.lua) treat any quest window as a quest's (`QUEST_DETAIL`,
    `QUEST_PROGRESS`, `QUEST_COMPLETE`, then `QUEST_FINISHED`, `QUEST_ACCEPTED` and `QUEST_TURNED_IN`), not only the
    reward window.

## 3.14.2 (2026-12-17)
Checked against another gold tracker over 48 minutes in Mount Hyjal. Quest gold (4g 32s 69c) and coin looted (43s 40c)
matched to the copper. The rest of the gap is in items.

**Fixed:**
- **Quest reward items count.** An item a quest gives you ("You receive item: [Depleted Eye of Influence]") now counts
  in Loot, estimated, like the quest's gold, valued as any other item (soulbound at its vendor price). Before, only
  "You receive loot" lines counted, so every quest reward item was missed.
  - Only an item that comes right after a hand-in counts: while the quest reward window is open, or within 2 seconds of
    it closing or of the quest being turned in. Items you buy from a vendor, take from mail or get when you accept a
    quest come the same way ("You receive item") and still don't count, because they aren't earnings.
  - Code: `R.pushedItem` (Dungeons.lua) reads the line; `GK.loot` and `R.lootMsg` count it when `GK.questReward()`
    (Extras.lua) says a reward window is open or just closed, from `QUEST_COMPLETE`, `QUEST_FINISHED` and
    `QUEST_TURNED_IN`. Both the gold tracker and the dungeon run tracker count it.

## 3.14.1 (2026-12-17)
- **Fixed:** the header's art dropdown ran into the **Sim** button. Sim sat under **Reload UI**, so any art name longer
  than the theme's name (like "Ruins of Lordaeron (Forever)" under "Forsaken (Undead paladin)") pushed the art
  dropdown under it and cut the name short.
  - Sim now sits on the art dropdown's row, 8 pixels to its right, so a long art name moves it along instead of
    running into it. `UI.lua`: Sim was anchored to `HB.reload`'s bottom; it's now anchored to `HB.art`'s right.
  - Both header rows now stop 12 pixels short of what's at the header's right: row 1 (theme, Reload UI, the cog)
    before your name and level, row 2 (art, Sim) before **Comment** and **Report issue**. A dropdown keeps its full
    width when there's room and is trimmed when there isn't. New `SK.headFit` in `Themes.lua`, run whenever the
    theme, the picture or your name changes.
  - Your name and level take at most 180 pixels; a longer line is trimmed, so the rows always keep room.
- Tests lay the header out at the window's fixed 1060 width with the screenshot's names, the longest theme and art
  names with Reload to apply lit, and a name far too long, and check that nothing overlaps.

## 3.14.0 (2026-12-17)
- **Professions:** a recipe you have the skill for, but that also needs a faction standing or a specialization, now
  says what it needs, for example **Needs Honored** or **Needs Armorsmith**, instead of **Can learn**. Once you have
  the standing or the specialization, it reads **Can learn** again. **Show: can learn now** and the trainer tab's
  count of recipes you can learn now leave these out.
- **Gold tracker:** `/lab gt pause` only pauses and `/lab gt resume` only resumes. Typing one twice says it's already
  paused or already counting, where before the second one switched it back. The Pause button and the pause key still
  switch between the two.
- **Integrations:** on Leon's Academy's page in a settings collection addon, the buttons read **Open Leon's Academy**
  and **Check Leon's Academy's numbers against the game**, not Bulwark. Saved settings and the code name didn't change.

## 3.13.0 (2026-12-17)
- **Item tooltips** name ranks down to #15 now, not #10, the same ranks as Character's **Top 15** and Gear Hunter.
  The Leon's Academy line shows an item's best three ranks among your goals (for example "#13 Forever gear"), and an
  item ranked for none of them says "not in your goals' top 15".
- The tooltip's **BiS** section lists every spec the item is 15th BiS or better for, where it stopped at 10th.

## 3.12.0 (2026-12-17)
- **Wording pass:** tooltips, hints, help lines, empty-page text, goal descriptions and the feature guide now match
  what the addon does after the recent changes. Menu labels and page names didn't change.
  - **Window and Settings:** the theme, art and Look tips point to the header dropdowns and Settings > Look; the minimap
    button says right-click shows the small Defense panel.
  - **Profiles and gear sets:** tips say "profiles" where they used to say saved characters, the import box names the
    text a set starts with, and Sim mode says how to stop simming before you load another class's profile.
  - **Stat sheet:** the Defense cap note gives both crit-immune marks (440, or 435 against a level 62 boss), goals
    made with New weights say so, and Beast Mastery is spelled out.
  - **Enchanting and Skill-Up:** "Best" and "Best for your goal" only show when an enchant actually helps your goal;
    the route, pattern, crate and Merchant's Favor lines say what each number counts; reasons you can't learn a
    recipe yet are full sentences.
  - **Gold tracker and Dungeon runs:** tips say when the clock starts (first kill, first loot, coin or XP, or Start),
    what Cash and Loot count, that soulbound and Poor items go to a vendor, and where a session or run is kept. Run
    rows say **Cash** for coin.
  - **Feature guide:** new entries for Getting started, the gold Tracker window and the Dungeon runs tracker's
    buttons; others updated for Skill-Up's key binding, Gold history, owned items and item learning.
  - **Goals:** the shadow, elemental, balance and feral descriptions say which stats they count now; the tank goals
    describe the defense weighting they share.
  - **Help:** `/lab help` lists the Enchanting, Arcanums and Professions pages, `/lab gear` opens Character, and the
    README lists every command and says to restart the game after installing.
  - **Dungeon and raid notes:** Barrow Deeps names the Vord'anaar Prison door, Molten Core's attunement is marked
    optional, and an old Hyjal Summit key note is gone.
- **Fixed:** drop chances under 1% in the Dungeons page and Gear Hunter showed 100 times too big. The data already
  stores a percent, and Dungeons.lua multiplied it by 100 again.
- **Fixed:** the spec list's tooltip on the Talents page read your goal from the wrong key and could name another
  class's goal. Talents.lua now looks it up by class and spec.
- **Fixed:** the Merchant's Favor shopping list always said to open the auction house, even when the real problem
  was that no auction house scanning addon was loaded. It now says which of the two it is.
- **Fixed:** the dungeon tracker read "1 instances" for one instance this hour.

## 3.11.0 (2026-12-17)
- **Theme art page removed.** The header's art dropdown and Settings > Look now do everything it did, so the page,
  its place under Tools in the sidebar and Settings > Look's "See every theme's art" button are gone.
- **Large picture preview:** rest the mouse on a picture in either picture list (the header's art dropdown or
  Settings > Look) and a large copy of it shows beside the list, whole and named. A theme in the theme list shows its
  picture the same way. This was the one thing only the Theme art page did.
- `/lab art`, `/lab themes` and `/lab loadscreens` now open Settings, where Look picks the theme and its picture.
- The self-check's Theme art line still lists which loading screens your client has, now read straight from the list.
- The guide, README and tests follow: the Theme art guide entry is gone, and the Art entry mentions the preview.

## 3.10.1 (2026-12-17)
Checked against another gold counter on the same session: cash matched to the copper (21s 4c) and your own items matched
(8s 25c). The extra 8s 25c in ours was the **Party loot** line: items other players looted.

**Fixed:**
- **Other players' items no longer count.** "Taelmin receives loot: [Vibrant Plume]" used to add that item's price to
  your Loot, estimated and to your total, though the item is theirs. Their items now count for nothing. What you get
  from them is your share of their coin ("Your share of the loot is ..."), and that is counted once, in Cash.
  - Code: `LG.totals` (Dungeons.lua) leaves the counter's `p` out of every sum; `GK.loot` (Extras.lua) ignores loot
    lines with a name; `R.lootMsg` and `R.lootValue` no longer add party loot to a run.
  - The gold tracker's **Party loot** line, the run tracker's **Your party's loot** line and the party line in the
    session tooltip are gone.
- **Nothing of yours was counted twice.** Your own items, coin and shares were each counted once before and still are.
- **The vendor and auction lines add up to Your items.** They used to be two other ways of pricing all your items, which
  read like extra gold on top. Now they are the two parts of Your items: **priced at auction (n)** for items your last
  scan has a price for, and **priced at a vendor (n)** for soulbound, Poor and unscanned items. Code: `GK.lines`, from
  the counter's new `mineAH` and `mineV` sums.
- **Best loot leaves out items worth 0c,** such as quest items with no sell price.
- **The big total reads right.** It was drawn in the title font, and where that font fell back to the game's Morpheus
  font a lowercase s looked like an 8, so 37s 54c read as "378 54C". The total now uses the body font (`f.big`).
- **History totals saved before 3.10.1** are shown without the party's items they counted (`GK.histTotal`).
- `/lab selftest`: the run gold check no longer feeds a party loot line and checks that Your items is the sum of its
  auction and vendor parts.

## 3.10.0 (2026-12-17)
- **Top 15** is the new name of the Top 10 tab on Character, next to **BiS list**, and it lists 15 items per slot
  instead of 10. They are the same ranks Gear Hunter uses (#1 to #15), so an item Gear Hunter calls #12 is now in the
  slot's list too. With no slot selected, every slot shows its 15 best under its own header; the note beside the tab
  reads "top 15 for" your goal.
- The feature guide, Stat weights page and Item database say Top 15 too.

## 3.9.0 (2026-12-17)
- **Cards behind every list:** Gear Hunter, Dungeons and Raids now have the same see-through cards as the other
  pages, so their rows read clearly over the theme art. Before, their lists sat straight on the art.
  - **Gear Hunter:** the Goal picks bar and the list share one card under the Best run card.
  - **Dungeons:** the search, the column names and the list share one card. In a dungeon, its name and loot sit in a
    card beside the bosses' card. On the Quests tab, the Alliance and Horde buttons and the legend have a strip card,
    and the quest list and its details each have a card.
  - **Raids:** the loot list sits in a card under the raid's name.
  - The cards follow Settings > Look > Game art, like every other card.
- Every page was checked for the same gap. These were the only pages with text straight on the art.

## 3.8.2 (2026-12-17)
Two fixes to the stat sheet's headline tiles from 3.5.0.
- **Defense tile colour:** the number turns gold only once you reach your crit-immunity target. It was gold all the
  time, even when the line under it said you were short. `Sheet.lua`, `T.def`: the colour was
  `short > 0 and nil or C.gold`, which in Lua always gives `C.gold` (`and nil` is false, so `or` takes the gold).
  It's now `short <= 0 and C.gold or nil`.
- **Ranged haste and Ranged attack power in Sim mode:** both tiles now show the gear you sim, with its change in green or
  red beside the number, like the other tiles. Before, they showed only what you wear and no change.
  - `UI.lua`, `projected`: the sim's numbers now carry ranged attack power (ranged and plain attack power on items, plus
    1 per Agility for Hunters, Rogues and Warriors) and ranged haste (haste and attack speed on items).
  - `Sheet.lua`, `T.rhaste` and `T.rap`: each adds the sim's change to the live number and shows it.
- Tests cover both: the Defense colour short of, at and past the target, and a Hunter's sim with more ranged attack
  power, Agility and haste.

## 3.8.1 (2026-12-17)
- **Fixed:** your own weight sets didn't show in the **Goal** dropdown on Stat weights. A set made with **New weights**,
  **Copy** or **Import** was picked and shown on the button, marked (yours), but the open list only had the built-in
  goals, so once you picked another goal you couldn't get back to your set from there. Your sets now show the moment you
  make them, under your spec (or under the class of the goal they rank like), and a deleted set leaves the list.
  - Cause: the page made its list of goals once, when the window was built at login, and never again. Sets made later
    were added to the weights engine's list (`W.EDITABLE`), but not to the page's copy (`LIST` in
    `NS.makeWeightsPage`, Sheet.lua). The dropdown now builds its list from `W.EDITABLE` each time it opens.
  - The header's search box had the same problem: it built its index of goals the first time you searched
    (`X.searchIndex`, Extras.lua), so a set made after that wasn't found, and a deleted or renamed one stayed. Goals
    are now read fresh on each search; pages, dungeons and items are still built once.
  - Every other place you pick a goal already read the live list and needed no change: the Weights row on Character
    (and its +more menu), the BiS list, Gear Hunter, Sim and the Talents page's spec tooltips.
- **Start from EHP** is gone from Stat weights. It copied EHP's weights (Prot's, on EHP) into one of your sets, which
  was too narrow to be worth a button: **Copy** makes a set from any goal, EHP included. **Start over** keeps
  **Restore all to defaults**, which now sits right after Import.

## 3.8.0 (2026-12-17)
- **Comment** and **Report issue:** two new buttons at the top right of the window, under the close button. The game
  can't open a web browser, so each opens a small box with the address picked out: press Ctrl+C, then paste it into
  your browser.
  - **Comment** shows Leon's Academy's CurseForge page, for comments, ratings and ideas.
  - **Report issue** shows the GitHub issues page, for bugs and feature requests.
  - The address can't be typed over by mistake. Escape, Enter or **Done** closes the box.
- `/lab selftest` checks that both buttons open the box with the right address.

## 3.7.1 (2026-12-17)
- **Gear Hunter** shows your goal's picks from dungeons again: its BiS and its ranks #1 to #15, by priority, with the
  best run on top. It had been listing only BiS items from quests, crafting, vendors and reputation, with "Nothing
  left to hunt" above them.
  - **Why:** the **Goal picks** button was off, and in the new look it's easy to miss whether it's on. With it off,
    gear from your other specs (your Prot, Holy and Ret sets) that was also your goal's BiS was still called BiS. The
    dungeon list then left those items out as goal picks, while the quest, crafting and vendor groups kept them. So
    every dungeon dropped out and only those BiS rows were left.
  - **Fixed:** with Goal picks off, an item keeps the reason you want it (Plan, Hunted or Other spec) in every group,
    dungeons included. Goal picks is turned back on once with this update.
  - **Goal picks** now reads **Goal picks: on** or **Goal picks: off**.
- **The card at the top** no longer says "Nothing left to hunt" while items are still listed. With nothing left from
  dungeons but items elsewhere, it reads **No dungeon to run** and counts the items below. With Goal picks off, it
  says so and what turning it on adds.
- **Dungeons:** the gold count beside each dungeon in the list (items Gear Hunter would hunt there) is back, since it
  follows Gear Hunter. Each dungeon's own page didn't change.
- `/lab selftest` has a new line that checks Gear Hunter lists dungeon items and doesn't list goal picks with Goal
  picks off.

## 3.7.0 (2026-12-17)
- **Art dropdown in the header:** under the theme dropdown, a second dropdown names the picture behind the window and
  shows a small copy of it. Click it for the theme's loading screens that your client has, each with a small copy; the
  one you pick shows at once. The mouse wheel over it steps through them.
  - It follows the theme you picked. For a theme you haven't reloaded into yet, it saves the picture for when you do.
  - It's the same choice as Settings > Look and the Theme art page's **Use as background**, so all three agree.
  - It dims while Game art is Off; its tooltip says where to turn the art back on.

## 3.6.0 (2026-12-17)
- **The feature guide now opens first after an update, then What's new.** Close the guide (Close, or Escape) and
  What's new follows it. Before, What's new came first and the guide after it.
- **Don't show again** on each window: the feature guide and What's new each have their own box in the bottom left.
  - Tick the guide's and it stops opening by itself after updates; What's new still opens on its own.
  - Tick What's new's and it stops opening by itself after updates; the guide still opens first.
  - Both are saved for your whole account and stay ticked through later updates. `/lab guide` and `/lab news` still
    open them any time.
  - The guide's box used to read **Don't show this after updates**; it does the same thing.
- **Settings:** the **Feature guide and What's new** part has a new **Show What's new after updates** switch beside
  **Show the guide after updates**. Each follows its window's box, and turns it back on.
- **What's new** button on the feature guide, next to Close, the way What's new has a **Feature guide** button.
- **Feature guide** brought up to date with 3.3.0: the theme dropdown with all 20 themes, the sidebar that scrolls in
  its card, **Settings > Look** for the picture behind the window, and **Boss portraits** on the dungeon tracker.
- `/lab selftest`'s Feature guide line says which windows open after an update.

## 3.5.0 (2026-12-17)
- **Stat sheet, Show as:** the three headline tiles are now six, in two rows of three. Each shows one of the six stats
  the role you pick leans on most, with its number and one line on what it means for you.
  - **Tank:** Defense, Avoidance, Effective HP, Block (Dodge for a Druid, who has no shield), Hit and Expertise.
  - **DPS, melee:** Paper DPS, Hit, Expertise, Crit, Haste and Attack power.
  - **DPS, ranged:** Ranged DPS, Ranged hit, Ranged crit, Ranged haste, Ranged attack power and Agility.
  - **DPS, caster:** Spell power, Spell hit, Spell crit, Spell haste, Mana and mana regen while casting.
  - **Healer:** Healing, Heal crit, Spell haste, Mana, regen while casting and Spirit.
- The six follow your goal's weights, your own weight sets included. A stat your goal gives no weight drops out and the
  next one comes in: Shadow trades Spell haste for Spell penetration, a Holy paladin trades it for Intellect.
  - Auto still picks the role from your spec, stance and gear, and Sim mode still shows each tile's change in green
    or red.
- `/lab selftest` has a new line that checks each Show as choice shows six tiles.

## 3.4.1 (2026-12-17)
- **Ctrl+C** opens Leon's Academy on the page you last had open, the same as /lab, the minimap button and the button
  under your character screen. It used to always jump to Character, and pressed on another page it went to Character
  instead of closing. Now a press closes the window from any page. The last page is kept across /reload and logins.
- **Open Bulwark**, on Leon's Academy's panel inside another addon's settings window, opens on the last page you
  had open too.

## 3.4.0 (2026-12-17)
- **Clear history** on the Dungeon runs page (Tools, `/lab history`): a button at the top of **Every run**, like the
  one on the Gold page's History tab. Click it, then click **Sure?** within 4 seconds. It removes every finished run of
  this character, and with them each dungeon's runs, best and average under **By dungeon**. The run going on now
  stays.
- `/lab selftest` checks that the button is there.

## 3.3.0 (2026-12-17)
- **Theme dropdown:** the header's < and > arrows are now one dropdown. It lists the nine classes, then places from
  the world, each group A to Z, with each theme's colour and a small copy of its picture. The mouse wheel over it still
  steps through the themes. A theme still applies after a reload.
- **Five new themes:** Ahn'Qiraj, Zul'Gurub, Emerald Dream, Winterspring and Darkmoon Faire, the ideas from the 3.0
  design, are themes you can pick now. That makes 20: 9 classes and 11 places.
- **Pick the picture behind the window** for each theme:
  - Settings has a new **Look** card. **Picture behind the window** lists the loading screens your client has that fit
    your theme, each with a small copy. The one you pick shows at once.
  - On the **Theme art** page, **Use as background** does the same for the picture on show. A theme opens on its
    background picture, and its chip says so when you hover it.
  - A picture your client doesn't have is skipped, and the theme's first one that loads is used.
- **Game art strength:** Off, Soft, Medium or Strong, in the Look card. It replaces the 3.0.0 on and off switch
  (off stays off).
  - **Medium** is the new default: the slate over the art is thinner and the cards let a little of it through.
  - **Strong** shows it brightest; **Soft** is the 3.0.0 look. Menus and pop-ups stay solid.
- **Sidebar:** the list now scrolls inside its card. Entries used to slide past the card's top and bottom edges, and
  the scroll bar sat outside its right edge. A name too long for the card, such as Librams and Arcanums, is one size
  smaller so it stays inside.
- **Theme art** page: the themes go in the same order as the dropdown, and each says whether it's a class or a place.
- Settings > General loses the theme row and the art switch; they're in the Look card.
- `/lab selftest`'s look line names how strongly the art shows and whether the picture is your pick.

## 3.2.1 (2026-12-17)
- **Fixed:** loot in the gold tracker and the dungeon tracker counted 0 at a vendor and showed a question mark for
  its icon when the game didn't hand the addon the item's details. Items with no auction price then added nothing, so
  the loot total came out far lower than it should.
  - Item details are now asked for from `C_Item.GetItemInfo` as well as `GetItemInfo`, by the item's id as well as
    its link, and an item the game hasn't loaded yet is asked for again a couple of seconds later.
  - Icons come from the item's id, so they show even before the game has the item's details.
  - When the game still gives no vendor price, the addon uses its own table of what about 25,700 items sell for
    (from the wow-classic-items database). WoW: Forever's own new items aren't in it, so they count 0 until the game
    gives their price.
  - **Fixed:** a dungeon run saved before 2.21.0 counted its loot at the icon's number instead of the vendor price
    (`R.lootValue` read the 11th value of `GetItemInfo`, the icon).
- `/lab selftest`'s tracker line now says which game call gave item details, and how many of this session's items
  have a vendor price from the game, from the addon's table, or none.

## 3.2.0 (2026-12-17)
- **Librams and Arcanums** is a new page under **Enchanting** in the sidebar (`/lab arcanums`). It lists the four Dire
  Maul arcanums Lorekeeper Lydros makes (Rapidity, Focus, Protection and the new Binding), what each gives on your head
  or legs and what it's worth for your goal, with the best one for your goal marked.
  - For each one: its libram and which Dire Maul wing drops it, the full turn-in, and where to farm the soulbound
    reagent (Blood of Heroes, Skin of Shadow, Frayed Abomination Stitching). The Elven Legends quest that unlocks Lydros
    is there too.
  - Also: Mathredis Firestar's five lesser arcanums in the Burning Steppes, the two glove enchants that use the same
    reagents, and why Zanza's Savage Guard can't be had yet.
  - Materials show how many you have in your bags and bank, green once you have enough. Click an arcanum to open
    Enchanting on your head slot.
- **Enchanting** now plans the best enchant for your goal on every slot by itself. **Planned** always shows the best,
  and it follows when you change your goal or your planned gear. The **Best for every slot** button is gone.
  - Pick a different enchant for a slot (or **No enchant**) and it stays your pick. **Back to best** shows once you've
    set a slot by hand and puts every slot back on the best. Character's enchant menu works the same way.
- **Arcanum of Protection** now counts its 1% dodge and **Arcanum of Rapidity** its 1% attack speed (for melee and
  hunter goals only, since it doesn't speed up spells), so they can be picked as the best. The lesser arcanums show
  their own names (Lesser Arcanum of Voracity (Strength) and so on) instead of "Lesser Arcane Amalgamation", and
  Tenacity counts its 125 armor and Constitution its 100 health.
- **Fixed:** Enchanting's **On you** view showed a slot's planned enchant when nothing was on it (`Enchanting.lua`,
  `slotState`). It now says "no enchant".
- `/lab selftest` checks that every slot is on its best enchant and that the new page builds.

## 3.1.1 (2026-12-17)
- **Fixed:** the gold tracker's **Start** button couldn't be clicked: the hover area over the session total sat on top
  of it and took the click. Start now sits above it (`f.start` gets a frame level above `f.bigB` in `Extras.lua`).

## 3.1.0 (2026-12-17)
- **Loot prices** in the gold tracker and the dungeon tracker now use your last auction scan where it has a price for
  the item, and the vendor price for soulbound items, Poor items and items with no scan. Before, each item counted at
  the higher of the two, so a cheap auction item could count at its vendor price.
  - Click **Loot, estimated** on the gold tracker to count everything at a vendor instead, as before.
- **Cash and loot apart:** both trackers now show **Cash** (coin you looted, your shares and quest gold) and **Loot,
  estimated** (your items and your party's, not sold yet), then the total.
  - The gold tracker splits your items into what counts at a vendor and what counts at auction.
  - Hover the dungeon tracker's gold for your five best items with each one's price and where it came from.
- **Party loot** still counts in both trackers, as since 2.21.0.
- **Start button** on the gold tracker. A new session waits for your group's first kill and starts the clock then, so
  time spent walking in doesn't count. Press **Start** (or `/lab gt start`) to start it yourself; looting or picking
  up coin first starts it too, for gathering.
- **History tab** on the Gold page, next to **Characters**: every gold tracker session you closed with New session,
  newest first, with where, how long, the total, cash, loot (and your party's) and gold an hour. The session that's
  running shows on top. Hover a row for its XP and best loot. It keeps the last 50 sessions (it was 20).
  - **Clear history** empties it (click twice).
- `/lab selftest` has a line for it: sample prices, this session's cash and loot, which first-kill events your client
  has, and how many sessions are on the History tab.

## 3.0.0 (2026-12-17)
- **A new look: Soft Slate.** The window is built from solid slate cards and buttons with rounded corners, the way the
  3.0 design canvas has it. **Restart the game once** (not /reload) so it can load the new font and shapes.
  - **Inter** is the font for all text and page titles. The window title stays in its script font.
  - **Your theme's colour is the accent:** sidebar headers, the open page, buttons that are on, bars and lines.
    Buttons that are on fill with the accent, with dark or white text so it reads on any theme.
  - **Sidebar:** a rounded slate card. The open page is a soft pill in the accent with a short accent mark, and each
    group's header is small and bold in the accent. The summary at the bottom sits in a darker well.
  - Cards and buttons have a neutral slate outline instead of a tinted one.
- **Your theme's art from the game sits behind the window.** Each theme has its own loading screens (Stratholme for
  Paladin, Ruins of Lordaeron for Forsaken, Blackrock Spire for Blackrock and so on). The first one your client has
  goes behind the window: brightest behind the header, like a banner, and under a slate shade behind the sidebar
  and pages so the cards stay easy to read.
  - **Settings > General > Game art behind the window** turns it off, and on again, right away.
  - A new theme's art shows after the reload that applies the theme.
- **Theme art page: pictures that didn't load are fixed.**
  - **Blackrock Spire** from the Encounter Journal now loads. The game's journal calls it Lower and Upper Blackrock
    Spire, and the lookup only matched names that started with the one asked for.
  - A picture your client doesn't have is left out of the strip, and the next one that loads shows instead of a
    plain backdrop. The footer says how many were left out, and `/lab selftest` still lists them.
  - **Naxxramas** and **Darkmoon Faire** got more pictures to fall back on, so every theme and idea now has at least
    one of the game's classic loading screens.
- `/lab selftest` has a **3.0 look and theme art** line: your theme, whether Inter and the rounded shapes loaded, and
  which picture is behind the window. It fails, and says to restart the game, until the new files are loaded.
- **Fixed:** the Encounter Journal lookup (`R.art` in `Dungeons.lua`) took the first instance whose name started with
  the one asked for, so "Blackrock Spire" never matched "Lower Blackrock Spire". It now scores each instance (same
  name, then starts with it, then has it anywhere, ignoring case and a leading "The") and keeps the best one with a
  picture. The dungeon run tracker's header picture uses the same lookup, so it benefits too.

## 2.25.0 (2026-12-17)
- **All time** is a new row in the Gold page's **Earned and spent** table: every coin you gained and lost, for this
  character or all of them. Click it for where the money came from and went, all time.
  - It starts from the oldest day in your gold log and keeps adding up from there. Nothing from before the log is
    guessed. The day it starts shows in the sources header and when you hover the row.
  - The other rows keep only the last 60 days, as before; All time keeps everything.
- **Auction house** in the sources now counts your sales when their money arrives in the mail and you take it, at the
  amount you actually get. Your bid coming back after being outbid counts there too. Before, that money counted as
  **Mail**. Listing prices are never counted.
- Earned and spent, All time included, counts only coin that actually entered or left your bags, never what your loot
  might sell for.
- `/lab selftest`'s Gold line also checks All time.
## 2.24.0 (2026-12-17)
- **Skill-Up Helper** plans only recipes you can learn and craft. Before, a route could send you to a recipe you
  couldn't get. Four kinds now stay out of the route:
  - **Reputation:** the recipe is sold only at a standing you don't have yet (Thorium Brotherhood, Timbermaw Hold,
    Argent Dawn, Cenarion Circle, Zandalar Tribe, Hydraxian Waterlords). Your standing is read from the game.
  - **Specialization:** only Armorsmith, Weaponsmith, a master smith, a leatherworking school, Gnomish or Goblin
    Engineering can learn it, and you don't have that specialization.
  - **Merchant's Favor:** the camp sells it for Favor and asks a standing or a level you don't have yet.
  - **Campsite station:** the craft needs an Iron Oven or a Sewing Machine next to you, which you can put down only at
    skill 300. This one counts for recipes you already know too.
  - A recipe you already know needs only its station.
- **Can't learn yet** list under the route (below **Left out**): the recipes in your range the route leaves out, by
  kind. Hover any of them for why, with your own standing or level where it matters.
  - Each kind has **Include anyway**, remembered per profession. It's one of the route's choices, so the route stays as
    planned until you press **Recalculate**, and the Kept route line says your choices changed.
- A kept route step whose recipe you can't learn any more (say you left a specialization) is marked **Can't learn
  yet** in orange with why, and the Kept route line counts it. The **Skill-Up guide** marks it too.
- Every recipe's tooltip on the Professions page says what it needs beyond the skill, so **All recipes** shows it too.
- Buy or craft no longer crafts an in-between material with a recipe you can't learn or craft yet.
- The needs come from the game's own tables: 86 reputation, 115 specialization, 32 station and 19 Merchant's Favor
  recipes. Merchant's Favor standing and level come from the camp's recipe list, or the vendor once you've opened it.
- `/lab selftest` has a line for it: how many recipes of each kind are in the data, which reputation functions your
  client has, your Thorium Brotherhood standing, and how many recipes each of your routes leaves out by kind.
## 2.23.1 (2026-12-17)
- **No other addon is named in Leon's Academy's text any more.** Everything that works with other addons still works
  the same way; only the words changed.
  - **Tiered sets** shopping lists: the auction house search line now says it opens your auction house addon's
    shopping search, and the page's footer says prices come from that addon's last scan.
  - When no auction house scanning addon is loaded, the search says that in plain words.
  - **Stat weights**: Import asks for a weights string from Leon's Academy or a stat weights addon, and its notes and
    error messages say "weights string". Those strings import exactly as before.
  - The self-check's lines for the addon suite plugin page and the auction house prices are worded the same way.
  - The changelog, the README, the glossary and the help text no longer name other addons. Credits for the data we
    use (and its licences) stay as they are.

## 2.23.0 (2026-12-17)
- **Skill-Up Helper** plans the tools recipes need: enchanting rods, the Blacksmith Hammer, the Arclight Spanner, the
  Gyromatic Micro-Adjustor and the Philosopher's Stone. Before, a route could send you to a step you couldn't craft.
  - Each step says which tool it needs and how you get it: you have it, it's made in the step before, buy one, or
    craft one in another profession.
  - A tool you don't have that your profession makes and you can't buy (the soulbound enchanting rods) gets a
    one-craft step of its own just before the first step that needs it, with its materials in the list and the
    costs. If the rod's recipe is new to you, it's counted with the recipes to learn.
  - A tool you can buy (the Blacksmith Hammer, or a spanner when buying it is cheaper) goes into **Materials** and the
    costs once, not once per step.
  - Tools in your bags or bank count as yours, and a rod a later recipe uses up is planned again if a step after
    that still needs it.
  - Hover **Crafts** for how many tools the route needs, how many it crafts as a step and how many it buys.
- **Skill-Up guide** has the tool steps too: a rod step ticks off once the rod is in your bags or bank, the step you're
  on shows the tools it needs, and **Craft** says so when a tool is missing. A tool to buy is on the **Buy** list.
- The tool list comes from the game's own table of recipe tools. When a profession window is open, the tools the game
  lists for a recipe are read and used instead (an anvil or a forge isn't an item, so it's left out).
- `/lab selftest` has a tools line: how many recipes need a tool, which tool list your client's window gives and the
  tools each of your routes needs.
- **Fixed:** the Skill-Up guide's **Buy** list built its counts from each step's own reagents, so it listed bolts or
  bars to buy that the Skill-Up Helper planned to craft. `G.state()` in `Enchanting.lua` now follows the Helper's buy-or-craft
  choice (`SU.unit`): an in-between material it crafts shows on **Materials** with "craft N" and its own reagents are
  added to what you need, and what the steps left make themselves (a bolt step's bolts) counts as yours.

## 2.22.0 (2026-12-17)
- **Shopping list** on the Skill-Up Helper, just above **Materials**: what the route still needs from the auction
  house, with its total. Open the auction house and press **Search** (or click the row) to search for all of it at once.
  - It follows the route as planned: its crafts, with the extra crafts for misses when that's on, what your bags and
    bank already have when **Count my bags and bank** is on, and each **Buy it** or **Craft it** choice. A material
    you craft sends its own reagents to the search (the cloth for your bolts), one you buy sends itself.
  - Reagents a vendor sells for less (thread, vials, flux) stay off the search; the row says how many it left out and
    the tooltip lists them with what to buy from a vendor.
  - Hover the row for each material, how many to buy and what it costs. With the auction house closed, Search says to
    open it first.
- `/lab selftest` has a shopping list line: for each crafting profession's route, how many materials go to the search,
  how many come from a vendor or your bags and bank, and whether the search is ready.

## 2.21.0 (2026-12-17)
- **Dungeon tracker gold** now counts the same way as the pop-out **gold tracker**, and both read one shared count,
  so the two always agree.
  - It counts coin you loot, your share of split coin ("Your share of the loot is ..."), quest gold, your loot and
    **your party's loot** ("Hito Hitos receives loot: ..."). Selling and repairs don't count.
  - Items count at the vendor price, or at your last auction house scan where that's higher. Poor items and items that
    bind on pickup count at the vendor. Click **Items** on the gold tracker to count everything at the vendor instead;
    the dungeon tracker follows that choice.
  - Hover the **Gold** cell for the parts: coin and shares, quest rewards, your loot, your party's loot and the total.
  - The gold tracker has a new **Party loot** line, and its session history keeps it.
- **The dungeon tracker's clock starts at the group's first kill**, not at the first pull, so a slow walk to the
  first pack no longer counts. The small clock on the count line is gone; the **Time** cell is the one clock.
- **Boss portraits**: bosses show their own face instead of a skull. The tracker reads each boss from the game's
  dungeon journal, and learns a boss's look when you target it, mouse over it or see its nameplate, and keeps it.
- **Hover a boss row** to see every item it drops, as icons in a grid right under the row. Hover an icon for the item's
  tooltip and drop chance; a star marks items in your plan, **B** your best in slot and a green arrow an upgrade.
  Shift-click an icon to link it.
- `/lab selftest` has a new line for the dungeon tracker's gold: it checks the shared count on a sample, reads a party
  loot line, and says how many boss portraits are learned.
- **Fixed:** the dungeon tracker's gold was lower than other trackers show for the same run. It counted your loot at
  the vendor price only and left out your party's loot.
  - `Dungeons.lua`: the shared counter `NS.ledger` (`LG.fresh`, `LG.add`, `LG.money`, `LG.moved`, `LG.totals`) is
    now what `R.runGold` and `R.lootValue` read for a run (`run.g`); `R.partyLoot` parses the party loot line from
    the game's own `LOOT_ITEM` / `LOOT_ITEM_MULTIPLE` text. Runs saved before 2.21.0 keep their old totals.
  - `Extras.lua`: the gold tracker's `GK.fill`, `GK.prices`, `GK.each` and `GK.totals` now call `NS.ledger`, and
    `GK.loot` counts party loot.
- **Fixed:** the dungeon tracker's clock ran ahead, because it started at the first pull
  (`PLAYER_REGEN_DISABLED`). It now starts in `R.started`, from `PARTY_KILL` and `UNIT_DIED` (`R.diedGUID`), the
  first kill XP line, a boss kill, a dead enemy you target, or your first loot.
- **Fixed:** boss portraits fell back to a skull when the journal walk found no match. `R.portraitOf` now tries a look
  learned from the boss (`R.learnUnit`), then the journal by encounter number (`R.ejProbe`), before the skull.

## 2.20.0 (2026-12-17)
- **Leave out a recipe** on the Skill-Up Helper: each route step has an **x** button at the right, and right-clicking
  the step does the same. The recipe is kept out of every route for that profession until you bring it back, and the
  choice is saved per character.
  - **Left out** is a new list under the route with every recipe you took out. Its **+** button, or a right-click,
    brings one back.
  - A step whose recipe you left out stays on the route, marked **Left out** in red, until you press **Recalculate**.
- **The route stays put**: the Skill-Up Helper keeps the route it planned and no longer redraws a different one when
  prices, your bags or a choice change. **Recalculate** plans a new one with your choices and the recipes you left
  out; picking another target, or reaching it, plans a new one too.
  - Counts and costs still follow your skill and bags: done steps drop off and the step you're on counts from your
    skill now.
  - When you've changed a choice (a tick box, or buy or craft on a material) or left a recipe out since the route was
    planned, a **Kept route** line under the route's header says what changed and that Recalculate will use it.
- The **Skill-Up guide** walks the same kept route, and follows it when you press Recalculate on either one; crafts
  you've made are kept. Its step list marks a recipe you left out.
- `/lab selftest` has a new line for the kept route: each profession's route, what's left out and whether a
  Recalculate is waiting.

## 2.19.0 (2026-12-17)
- **Skill-Up Helper** uses what you already have when it picks the route. With **Count my bags and bank** on, your
  materials count as free while the route is chosen, so it leans toward recipes you have the reagents for. Before,
  the route was picked at full prices and your materials only came off the total afterwards.
  - Each step says what's left to buy for it, with "you have the rest" when your bags and bank cover part of it.
  - What a step makes is there for later steps (bolts made early count for recipes that need them), and the
    **Resale value** leaves those out.
- **Buy or craft**: bolts, bars, cured hides and other in-between materials that one of your professions makes show
  both prices on their **Materials** row, crafting from their own reagents against buying them ready-made, and what
  the cheaper one saves. The route uses the cheaper one by itself.
  - **Craft it** or **Buy it** on the row switches; picking the cheaper one again goes back to automatic.
  - A crafted material lists its own reagents (like Linen Cloth "for Bolt of Linen Cloth") and counts what you have
    of them too.
  - A material only a profession you don't have makes (bars without Mining) shows what crafting would cost as a note.
  - The **Materials** header counts how many you can buy or craft and what crafting saves; so does the **Total** tile.
- `/lab selftest` has a buy-or-craft line: for each crafting profession, how many of your materials the route uses
  and which in-between materials it crafts or buys.

## 2.18.0 (2026-12-14)
- **Extra crafts for misses** is a new choice on the Skill-Up Helper, on by default. Yellow and green recipes don't
  always give a point, and a run of misses used to leave you short: each step now plans enough crafts, and the
  materials for them, to cover a run of misses 9 times in 10. Steps that stay orange need no extra.
  - Each route step shows both counts, like "32 crafts (31 expected, +1 for misses)". Turn the choice off to plan the
    average count, as before. Hover the choice for how it works.
  - **Materials**, the costs and the **Crafts** tile count the extra crafts; hover **Crafts** for the expected count
    and the extra.
  - The **Skill-Up guide** counts crafts left the same way and shows the expected count beside them, in its header
    and on the step you're on. **Craft all** asks for the crafts left and still stops at the end of the step.
- `/lab selftest`'s Skill-Up line says whether the extra crafts are on and checks the math on a known case.

## 2.17.0 (2026-12-14)
- **Skill-Up guide**: a window that walks your Skill-Up Helper route step by step while you craft. Press **Open guide**
  on the Skill-Up Helper tab to start it for the profession and target you picked.
  - **Now**: the step you're on, with its recipe, how many crafts are left and the skill it takes you to.
  - **Craft** makes one. **Craft all** makes the crafts left in the step (no more than your bags allow) and stops
    when your skill reaches the end of the step, so you never overshoot into the next recipe. Open your profession
    window first; the guide has a button that opens it for you.
  - **Buy**: what you're still short of, split into auction house and vendor, plus recipes to learn and training
    ranks to buy. Lines tick off as you get them.
  - **Materials**: have and need for every reagent left in the route, counting your bags (and your bank when the
    Skill-Up choices say so). Shift-click a material to link it.
  - **Steps**: the whole route, with the current step in gold, done steps ticked and crafts left on the rest.
  - Counts shrink and ticks appear as you skill up and your bags change. **Recalculate** rebuilds the route from your
    skill now and keeps your target. The window remembers where you put it and reopens after a reload if it was open.
- **/lab skillup** opens or closes the guide, and the game's **Key Bindings** menu has **Skill-Up guide: show or hide**
  under **Leon's Academy** so you can give it a key.

## 2.16.0 (2026-12-14)
- **Skill-Up Helper** prices each reagent at the cheaper of a vendor and your last auction house scan. Before, any
  reagent a vendor sells counted at the vendor's price, even when players sold it for less.
  - A vendor that sells only a few at a time (**limited stock**) counts only when the auction house has no price, since
    you can't buy a route's worth there. Open a vendor's window once and Leon's Academy notes which of its reagents are
    limited and what it charges you, standing discount included.
  - **Materials** rows say where each price comes from and what the other source asks, like "97c each (vendor;
    auction house 1s 20c)" or "(auction house; the vendor's stock is limited)".
  - The **Auction house** and **Vendors** totals split the same way; hover them for the rule.
- **Profit** and **Merchant's Favor** count reagents by the same rule, so a craft's cost matches across the page.
- **Recipe prices**: hover a recipe and each reagent shows its price and source next to how many you have.
- `/lab selftest` has a reagent prices line: how many reagents are cheaper at the auction house and how many vendor
  items you've seen in limited stock.

## 2.15.0 (2026-12-14)
- **Gold tracker** you can pop out: a small window for farming that you move anywhere, and it stays where you put it.
  Open it with **Pop out tracker** on the Gold page, **Alt+Shift+G** or **/lab gt**; the same again pops it back in.
  It keeps counting while it's hidden.
  - **Session total** and **gold an hour** at the top, with the session's zone and clock. The clock starts at your
    first loot ("waiting for loot" until then) and leaves out time you're logged out.
  - **Lines** for coin you looted (with your shares in a group), quest gold, and your items: how many, what they're
    worth at a vendor and at the auction house (from your last scan), and a line for each quality, gray to legendary.
    Click **Items** to count them at vendor price only. Gray and bound items always count at vendor price.
  - **XP an hour** and the time to your next level while you're levelling, and **instances this hour** with when the
    next one frees up.
  - **Best loot**: your six most valuable items of the session, with icons. Hover one for its tooltip, shift-click to
    link it in chat.
  - **Header buttons**: fold (only the total, gold an hour and clock), pause, new session (click twice), lock, the
    Gold page, and pop in. Hover the total for this session's split and your last five sessions; right-click the
    window for the Gold page.
  - **Loot alerts**: a chat line and a coin sound for loot worth 1g or more. **/lab gt alert 2** sets 2g, **alert 0**
    turns them off.
- **Keys for both trackers**: **Alt+Shift+G** shows or hides the gold tracker and **Alt+Shift+D** the dungeon tracker,
  when nothing else uses those keys. The game's **Key Bindings** menu gets a **Leon's Academy** section with the two
  trackers, pause, new session and the main window, so you can set your own (yours win over the defaults).
  **/lab keys** shows which keys are set, and **/lab keys off** turns the defaults off.
- The dungeon tracker's **x** says how to bring it back, with its key.

## 2.14.0 (2026-12-14)
- **Theme art** is a new test page under **Tools** (or /lab art) for the 3.0 look. It shows each theme with one of the
  game's own loading screens behind it, under a header in the Soft Slate style: a solid slate card with the theme's
  accent on top. Nothing is copied into the addon; the pictures come straight from your game.
  - **< and >** (or the mouse wheel) step through all 15 themes, then the five theme ideas for 3.0: Ahn'Qiraj,
    Zul'Gurub, Emerald Dream, Winterspring and Darkmoon Faire. Your own theme doesn't change.
  - **Next picture** and the strip at the bottom try every loading screen that could fit the theme, WoW: Forever's own
    first where there is one (Hyjal Summit, Alcaz Prison, Darkspear Islands, Dalaran, Ruins of Lordaeron and more).
  - Each picture has a dot: **green** the game confirms the file is there, **gold** shown by its file number but the
    game can't confirm it, **red** not in this client, so the page shows a plain backdrop in the theme's colours.
  - **Fill** crops the picture to the page; **Whole** shows all of it.

## 2.13.0 (2026-12-14)
- **Gear Hunter** works out by itself what you already have: an item you wear, carry in your bags or keep in your bank
  leaves the **Top 10**, every dungeon's list, its counts ("5 to get", wanted drops a clear) and the **Best run** pick.
- **Mark cleared** is gone, from the **Best run** card and from each dungeon in **By dungeon**, along with
  `/lab cleared` and the automatic clear when a last boss died. Every dungeon now stays in the list and the Top 10 all
  day, ranked by what you still need from it. Your old daily clears are forgotten.

## 2.12.0 (2026-12-14)
- **Dungeon tracker** looks and works more like a full tracker panel:
  - **Header** with the instance's picture behind its name (where the game's Encounter Journal has one) and four framed
    buttons: **+/-** (every boss or the next few), **lock**, **settings** (opens Dungeon runs) and **x** (hide).
  - **Count line** reads "2 / 13 defeated" with the run's clock from the first pull in green on the right. Click it to
    fold the boss list away and back.
  - **Boss rows** are taller, with bigger portraits and a **loot icon** at the right: the best item for you from that
    boss, or a loot bag when nothing there is for you.
  - **Mouse actions** on a boss: **left-click targets it**, **shift-click** opens its loot on the Dungeons page,
    **ctrl-click** links its best item for you in chat, **right-click** shows everything it drops for you. Hover shows
    the boss, the best item for you, and these actions.
  - In a fight the boss rows stay put (the game doesn't let a targeting button move in combat): a kill shows as a tick
    in place, and the list moves on to the next bosses when the fight ends.
  - **Footer** is **Time** (since you came in), **Mobs XP** (from kills only) and **Gold**.
- **Gold on the dungeon tracker** now counts what your loot sells for too, so it lands much closer to other trackers
  (yours read 2g 37s where another read 16g 74s). Hover **Gold** for the split: coin you looted and your shares, quest
  rewards, and your items at vendor price.
- **Loot read 0c all run** on some clients: the loot line was only recognised with a full stop at the end. It's now
  read by how it starts, with stack counts, so every item you loot counts.

## 2.11.0 (2026-12-14)
- **Dungeon tracker** (the small window in a dungeon or raid) is redone as a framed panel in Leon's Academy's style.
  The Dungeons page upgrade in 2.9.97 to 2.9.100 didn't touch it.
  - **Bosses in kill order**, each with a portrait where the game has one (a skull otherwise). A boss you've killed
    gets a green tick and its kill time. The line under the name reads **3 / 13 defeated**, with a progress bar.
  - **The right count**: Scholomance has 13 bosses (Lady Illucia Barov added); Kormok and Death Knight Darkreaver
    are **optional**, like rares and summoned bosses elsewhere, so they show but don't count. 27 classic dungeons
    and raids have their usual order; WoW: Forever's raids follow the Raids page, and the newer dungeons learn the
    order from your fullest past run.
  - **Loot marks** on each boss still up: a star when it drops something in your plan, **BiS** for your goal, and a
    green arrow for an upgrade over what you wear. Hover a boss for its level, kill time and the items it drops for
    you; click it to open its loot on the **Dungeons** page.
  - **Collapsed** shows the next five bosses still up and **+ 10 more**; the **+** in the header (or that row) opens
    every boss, optional ones last.
  - **Wings that share a map** are picked at the first kill: Scarlet Monastery (Graveyard, Library, Armory,
    Cathedral) and Blackrock Spire (Lower or Upper), as Dire Maul and Stratholme already were.
  - **Footer**: **Time**, **XP**, **Gold** and **Loot** (vendor value), then deaths, instances this hour and your
    best time there. Coins show in short (22g 44s).
  - **Lock** in the header stops it moving; **x** still hides it until you leave (/lab tracker shows it again), and
    right-click still opens **Dungeon runs**.
- **Gold on the dungeon tracker** was too low (1g 65s where another tracker showed 4g 6s). It counted rises in your
  balance, which dropped any money that came in while the game still counted a vendor window open, and missed money
  that came in around a zone change. It now reads the loot money lines your chat shows: the coin you loot and **your
  share of the group's** ("Your share of the loot is 1 Silver, 27 Copper."), plus quest rewards handed in inside.
  Selling and repairs still don't count. A client with no such lines counts your balance as before.
## 2.10.0 (2026-12-14)
- **Version 2.10.0** starts a new numbering. The first number goes up for something new, the second for new or updated
  features, the third for fixes. Before this, features went into the last number too (up to 2.9.100).
- **Professions** knows your recipes without opening the window. Many recipes you've learned now show **Known** as soon
  as you open the page, read from your spellbook; opening a profession window once fills in the rest and their colours.
- **Show** on the Professions page works again: **known**, **can learn now** and **not known** now go by what you
  really know, so a 250 Blacksmith no longer reads "0 of 240 recipes known".
- **Sort** has three choices: **skill** (low to high), **skill, high** (your best recipes first) and **name**.
  Right-click **Show** or **Sort** to step back one. Changing either goes back to the top of the list.
- **An empty list** now says why: no recipes read yet (with what to open), nothing left to learn at your skill, or you
  know every recipe there. "Nothing matches" shows only when your search or Show really hid recipes.
- **Merchant's Favor** recipes: each slot's count now matches what's listed under it after Slot, Hide known and search.
- **Profit** sorted by margin keeps recipes without a margin last.
- **Fixed:** a profession window could be read too early or not at all: when the game sent a skill-list update just
  before the window opened, the read was skipped (`Enchanting.lua`, the profession event handler). Every window event
  in a burst now counts, and an empty window is read again after 0.5, 1.5 and 3 seconds.
- **Fixed:** a recipe list someone linked in chat (or a guild list) could be saved as yours (`PROF.scan`). Those
  windows are now skipped.
## 2.9.100 (2026-12-14)
- **Dungeons** now has each dungeon's **Quests** and **Key**, and the list shows your progress on both.
  - **The list** gains two columns: **Key** (**Have**, **Need** for a required key you don't have yet, **Optional**,
    or **Raids page** for a raid unlock) and **Quests** (how many of your side's quests there you've finished, of all of
    them, green when you've done every one).
  - **A dungeon** now has three tabs under its name: **Bosses & Loot** (as before), **Quests** with your count done,
    and **Key**.
  - **Quests**: every quest for the dungeon, for **Alliance** or **Horde** (your own side first), in level order. Each
    is marked from the game: **Completed**, **Ready to turn in**, **In log**, **Chain 2/3** (a later step whose step
    before isn't done yet), **Available**, or the **Level** it needs. Click one for where it starts, where it's turned
    in, its objective, every step of its chain marked done or in your log, and its gear rewards.
  - **Key**: the key or attunement the dungeon needs, required or optional, whether you have it (in your bags or bank,
    or its quest done), what it opens and how to get it. The **Skeleton Key**, **Seal of Ascension**, **Crescent Key**,
    **Key to the City**, **Shadowforge Key**, **Workshop Key**, **Scarlet Key**, **Mallet of Zul'Farrak**, **Scepter
    of Celebras**, **Dalaran Sewer Key**, and the raid attunements are in. Hyjal Summit and the Barrow Deeps point to
    the **Raids** page.
  - Dire Maul's and Stratholme's wings show the whole dungeon's quests.
## 2.9.99 (2026-12-14)
- **Dungeons** is now a list first, then one dungeon at a time. What's worth farming moved to **Gear Hunter** in 2.9.97,
  so this page is the reference.
  - **The list**: every dungeon by level band (10-19 up to 50-60), raids last. Each row shows its **levels**, its
    **zone** and entrance, **NEW** for WoW: Forever's own dungeons, how many items **Gear Hunter** would hunt there,
    and a **Map** button.
  - **Search** by a dungeon's name, its zone or a boss (try "Gandling" or "Feralas").
  - **A dungeon**: click a row. Its bosses are numbered on the left with their level and **Elite**, **Rare** or **Boss**.
    Trash, chests and kinds of mob that drop loot are listed after them under **Other drops**.
  - **A boss's loot** on the right: every drop with its drop chance and the kills it comes from. Items are marked
    **Have**, **Plan** or **upgrade** (beats what you wear for your goal), with **Hunt** to add it to Gear Hunter.
  - **< Dungeons** goes back to the list, and **<** and **>** step to the dungeon before or after. **Map** opens the
    world map on its zone, and **Gear Hunter** opens what to farm.
  - **Usable by me** stays. Goal picks and the BiS and rank marks are gone from this page; Gear Hunter ranks those.
  - Opened inside a dungeon, the page shows that dungeon.
## 2.9.98 (2026-12-14)
- **Merchant's Favor** on the Professions page now has three views, picked with the buttons beside the search box. Your
  Favor, camp standing and crates stay across the top of each.
  - **Recipes** (the first view): every recipe the camps sell for Merchant's Favor, grouped by slot (Head, Hands, Relic,
    Potion and so on) with its armor type, skill, level, standing and cost, and **Known** for the ones you have. The
    list comes from a guide until you open the camp vendor's window; then the game's own prices, standings and skills
    win, and anything the guide misses is added. **Slot** filters the list (right-click goes back), **Hide known** drops
    what you know, **How to earn Favor** opens the Overview and **Vendor (map)** marks the recipe vendor on your map.
  - **Overview**: how many Favor recipes each profession has (click one to see its list), how to get Merchant's
    Favor in five steps, what each crate rank pays (gathered and crafted), the quests that pay Favor, the **Performance
    Bonus**, and your camp with its crate, rewards, mount and recipe NPCs. Click your camp or an NPC to mark it on your
    map. The camp's other rewards and how to earn Favor moved here.
  - **Calculator**: type the Favor you want and it finds the cheapest crates to fill, using your last auction house scan
    and vendor prices. It shows the total, the cost per Favor, the **crates to fill**, a **shopping list** (click it to
    search the auction house) and **every crate compared**, cheapest first. **Use crates and materials from my bags and
    bank first** counts what you already have as free, and **Performance Bonus** (ranks 1 to 3) counts its chance of
    double Favor. Crates above your level are left out.
## 2.9.97 (2026-12-14)
- **Gear Hunter** now tells you what to farm, not only your plan. It looks through every dungeon's loot for what you
  still need and puts the best first.
  - **Top 10 to farm**: the ten items most worth your time across every dungeon you haven't cleared today, each with
    its dungeon, boss, drop chance, why you want it and its priority.
  - **Priority**: High is your plan and your goal's BiS, Medium your goal's ranks #1 to #8, Low its ranks #9 to #15,
    what you marked **Hunt** and your other specs' gear. A dungeon's place is each item's priority times its drop
    chance, so **Best run right now** is the clear with the most of what matters.
  - **By dungeon**: every dungeon best first with how many items you still need, the top 5 of each, **+ more** for the
    rest, **Mark cleared**, and **Dungeon** to open its loot on the Dungeons page.
  - **Goal picks** (on by default) counts your goal's BiS and ranked items. Turn it off to hunt only your plan, what
    you marked Hunt and your other specs' gear, as before.
  - **Hunt** on any row adds or takes an item off your hunt list. Items you have or wear are left out.
## 2.9.96 (2026-12-14)
- **Built-in weights are locked** on the **Stat weights** page. Every goal that ships with the addon shows its weights,
  but its boxes no longer take numbers, so the shared weights stay as they were simmed. A line under the buttons says
  how to make your own.
- **New weights**, a new button on Stat weights, makes a set of your own from nothing: name it and every weight starts
  empty for you to fill in. It ranks items the way the goal on screen does and shows on Character's **Weights** row
  for that spec, like any goal.
- **Copy** still makes an editable copy of any goal. Your own sets are marked **(yours)** in the Goal list, and only they
  take edits, **Rename**, **Delete** and **Reset this set** (the new name of Reset this goal).
- **Import** on a built-in goal now makes a new set of your own, named after the string, and leaves the goal alone. On
  one of your own sets it still replaces its weights.
- **Your changed weights are kept.** If you had changed a built-in goal's weights, your first login on 2.9.95 turns
  them into your own copy named **My** and the goal's name (My EHP, say), and your pick, favourite, custom sims and
  profiles move to it, so nothing ranks differently. Chat and the Stat weights page say which copies were made.
- **Restore all to defaults** now puts your own sets back where they started (copies to the goal they came from, New
  weights sets to empty) and turns both switches on. Your sets stay.
- The Stat weights buttons are in two new rows: **Your own weights** (New weights, Copy, Rename, Delete, Reset this
  set), then **Share** and **Start over** (Export, Import, Start from EHP, Restore all to defaults).
- **Fixed: copying Prot added a second Avoid button** to the Weights row. A copy took Prot's "Avoid comes after me" mark
  with its weights (`Core.lua`, `W.forSpec`); now only the built-in Prot puts Avoid after it.
## 2.9.95 (2026-12-14)
- **Fixed: 440 Defense was missing from the Weights row** on Character for Protection Paladins (and Feral druids) since
  2.9.92. The row had room for five buttons, and Forever gear made a sixth, so the last one was left off. The row now
  has a button for every goal your spec has (`UI.lua`, the Weights row built in `CH.layoutGoals`, was a fixed five).
  - Each button is as wide as its name needs, so **Forever gear** no longer runs past its button's edges.
  - Feral druids' two sets read **Forever (Cat)** and **Forever (Bear)** on the row; hover for the full name.
  - With more than seven (your own copies from Stat weights), the last button lists the rest; a goal picked from that
    list shows on it.
## 2.9.94 (2026-12-13)
- **The feature guide** (`/lab guide`) is rewritten: every entry is shorter and plainer, checked against every page.
  - **Character screen** is a new entry under Everywhere else: the stats in your character screen and the button
    under it. The window's note names every way to open it, Ctrl+C included.
  - **Bank pieces** is the new, shorter name of "Sets keep their pieces" on Character.
  - **Settings** no longer mentions Precision, which left Settings in 2.9.34; Numbers is just the boss level now.
## 2.9.93 (2026-12-13)
- **Merchant's Favor**, a new tab on the Professions page, after Profit.
  - Across the top: your **Merchant's Favor**, your standing with your camp (Azeroth Commerce Authority in Redridge or
    Durotar Supply and Logistics near the Crossroads), the camp's crate and reward NPCs, and the **Waylaid Crates** in
    your bags.
  - **Recipes for Merchant's Favor**: open your profession's recipe vendor at the camp once and every recipe it sells
    shows here with what it makes, its price, the standing and skill it needs, and whether you know it. Prices you
    can't afford yet are grey. Before that, the tab names the vendor and where they stand.
  - **Other rewards** at your camp (certification, licence, mount, tabard) with their cost and standing, and **Earning
    it**: where to hand in crates and the first Shipping Label.
- **Trainers**, a new tab after Merchant's Favor.
  - **Ranks**: Apprentice, Journeyman, Expert and Artisan with the skill and level each needs, whether you've trained
    it, and where: any trainer, or Artisan's trainer by name and map position for your faction.
  - **Trainers you've visited**, with where they stand and the highest rank they teach.
  - **Recipes from the trainer**, with the price you were charged.
  - Open any profession trainer's window and its prices are saved for that character.
- **Skill-Up Helper**: **Training** now counts the trainer prices you've seen and goes into the total (a "+" means some
  aren't seen yet). Route steps add their training price.
- The profession tabs share the card's width, so all six fit.
## 2.9.92 (2026-12-13)
- **Forever gear** is a new set on the **Weights** row for every spec of every class: the community's hand-built
  level 60 weights for Forever gear, the same numbers the other popular Forever gear planners rank with. Pick it to
  rank your gear, Top 10 and the BiS list by them; it sits after the spec's simmed sets.
  - Feral druids get two: **Forever gear (Cat)** and **Forever gear (Bear)**.
  - Hit counts to the cap and expertise to 6.5%, as in every set here. Weapon DPS counts for the main hand, off hand
    and ranged slot; weapon speed isn't weighed.
  - Relics have no stats, so a Paladin, Shaman or Druid set borrows the relic worth of the spec's simmed set, scaled
    to Forever gear's numbers.
  - Stat weights shows each one with its source, and **Copy** makes your own version to edit.
- **Leon's Academy is now GPL-3.0** (it was MIT), to match the licence of the Forever gear weights. Nothing changes in
  game; anyone who shares a changed copy must keep it GPL-3.0 with its source.
## 2.9.91 (2026-12-13)
- **Crafting costs** on the Professions page's **Skill-Up Helper**, the third part of the profession window.
  - **Totals** across the top: **Total**, **Auction house** (reagents you'd buy from players), **Vendors** (thread,
    vials, flux), **Patterns**, **Training**, **Crafts** (with the number of steps) and **Resale value** (what the crafted
    items sell for). Hover a total for what's in it.
  - **Each step** of the route shows what it costs, like "3g 40s for the step (68s each)".
  - **Materials** say where yours are: "3 in bags, 2 in bank" (the bank count is from your last visit).
  - **Patterns from the auction house**, a new choice (on by default): a pattern that drops or comes from a quest counts
    when your last auction house scan has a price for it, and that price goes into Patterns.
  - **Count my bags and bank** is the new, shorter name of "Count what's in my bags and bank".
  - Trainer prices aren't known yet, so Training counts the recipes and ranks to train and stays out of the total.
- **Profit**, a new tab after the Skill-Up Helper: every recipe that makes an item, with what it costs to craft, what it
  sells for and the profit a craft, best first.
  - Reagents count at a vendor's price or your last auction house scan; the item sells at the auction house after its
    5% cut, or to a vendor, whichever pays more. Your own materials count at their price too, since you could sell them.
  - A recipe with a reagent you haven't scanned shows **about** and **estimate** (that reagent counts at its vendor
    sell price, so the real cost is likely higher) and comes after the fully priced ones.
  - **Can make** says how many you could craft now and what that would earn. **Sort** switches between profit and
    margin; search and **Show** work as on All recipes. Enchants put on gear make no item, so they aren't listed.
- **Recipe prices**: hover any recipe for what it costs to craft (auction house and vendor parts), what it sells for
  and the profit.
- `/lab selftest` has a Profit line: how many of your known recipes are priced and the best one.

## 2.9.90 (2026-12-13)
- **Skill-Up Helper**, a new tab on the Professions page. It plans the cheapest way to level a profession from your skill
  to a target.
  - **Target**: 75, 150, 225 or 300, or **Next cap** (your current cap, or the next rank above you). **Recalculate**
    reads your skills again.
  - **The route**: one row per stretch of skill, like "250 - 260 Dense Sharpening Stone", with the expected number of
    crafts (yellow and green recipes don't always give a point, so it counts the misses), the cost of each craft,
    whether you know it or where to learn it, and the pattern's price. Rows show the recipe's colour for that stretch.
  - **Training**: when the route passes a rank cap it says which rank to train, at what skill and level
    (Journeyman, Expert, Artisan).
  - **Choices**: which patterns count (trainer recipes, patterns from vendors, patterns from drops and quests, or only
    recipes you know) and whether what's in your bags and bank counts. Vendor patterns for the other faction are left
    out, and so are crafts on a cooldown (Mooncloth, transmutes).
  - **Progress bar** with the rank caps marked, and totals for crafts, steps, reagents, patterns to buy and recipes to
    learn.
  - **Materials**: every reagent the route needs, how many you have and need, and the cost of what's left.
  - **Prices** come from the vendor price when a vendor sells it, then your last auction house scan, then the vendor
    sell price.
  - **Skill-up colours** (when a recipe turns yellow, green and grey) come from the game's own skill-up table for
    Classic Era (1.15.8), for about 1,235 of the 1,280 recipes. Recipes new to Forever without that data aren't used
    in routes.
  - When no recipe you picked gives a point at some skill, the route stops there and says so. Gathering professions
    say they level by gathering.
  - `/lab selftest` checks the colours against the ones your profession window shows.

## 2.9.89 (2026-12-13)
- **A Professions page** under My Character (`/lab professions`), the first part of a full profession window.
  - **Overview**: every profession with your skill and rank, how many of its recipes you know and your favorites.
    Click one to open it.
  - **Profession list** on the left: Crafting (Alchemy, Blacksmithing, Enchanting, Engineering, Leatherworking,
    Tailoring), Secondary (Cooking, First Aid, Fishing) and Gathering (Herbalism, Mining, Skinning), with your skill
    beside each one you have.
  - **All recipes**: about 1,280 recipes, lowest skill first: what each makes, the skill it needs, where you learn it
    (trainer, vendor and their price, quest, or the drop and its chance), its reagents with how many you have (green
    when you have enough), and **Known** (in the game's difficulty colour), **Can learn** or **Needs** a higher skill.
    **Can make** counts how many you could craft from your bags and bank. Search by recipe, reagent or source; **Show**
    cycles all, can learn now, known and not known; **Sort** by skill or name.
  - **Favorites**: click a recipe's star (or right-click the row) to keep it on the Favorites tab.
  - Gathering professions list what they bring in, with how many recipes use each material and how many you have.
  - **It learns from the game.** Your skills come from your skill list. Open a profession window and Leon's Academy
    reads every recipe you know there, with its difficulty and reagents, so recipes new to Forever show up too
    (marked "learned in game"), and enchants get their reagents.
  - Coming next as their own updates: Skill-Up Helper, costs and profit, and trainers.
- The self-check (`/lab selftest`) has a Professions line: the recipe data, your skills and which of the game's
  profession functions this client has.
## 2.9.88 (2026-12-13)
- **A tidier sidebar**: 21 entries down to 14, in four groups.
  - **My Character**: Character, Talents (with your specs), Enchanting, Stat weights.
  - **Simulate**: Sim, Profiles.
  - **Bulwark**: Gear Hunter, Item database, Dungeons, Raids and **Sets**.
  - **Tools**: Dungeon runs, Gold, WoWSims data.
- **Sets** holds the seven set lists behind a row of tabs: Tiered, Pre-Raid .5, Dungeon, Raid, PvP, Crafted, World.
  It opens the one you used last. `/lab pvp`, `/lab crafted`, `/lab quests` and the rest still open their list.
- **Settings** is a cog next to Reload UI in the header (`/lab settings` too).
## 2.9.87 (2026-12-12)
- **Talents is talents only.** The "Gear for this spec" card (its item row, Not ready line, Edit on Character and
  Gear set buttons) is gone from the Talents page; the three trees get its room. Gear lives on Character, where the
  GS row links your Equipment Manager sets. A set already linked to a spec stays linked, and item tooltips still say
  which of your specs' gear holds an item.
## 2.9.86 (2026-12-12)
- **The key is Ctrl+C now, and it works.** 2.9.85's Shift+C did nothing: the game presses a bound button on key down,
  and the button only listened for key up. It now takes either, once per press, and binds again after the game
  loads your key bindings. Ctrl+C opens Leon's Academy on Character and closes it again; C is still the game's
  character screen. Settings, General: **Ctrl+C opens Leon's Academy**. `/lab key` says what Ctrl+C does right now.
## 2.9.85 (2026-12-12)
- **Shift+C opens Leon's Academy** on the Character page, and closes it again. C still opens the game's character
  screen. It's a key of its own that isn't written into your key bindings, it's never set in combat, and if Shift+C
  is already bound to something in your key bindings it's left alone (`/lab` still opens the window). Settings,
  General: **Shift+C opens Leon's Academy** turns it off.
## 2.9.84 (2026-12-12)
- **Leon's Academy learns items from the game.** It still carries every item's stats, so nothing waits on the server,
  but now it also checks them against the game:
  - **Hotfixed items**: when an item you see (a tooltip, what you wear, your bags) has different numbers in the game,
    it's scored with the game's from then on, and its tooltip says which. When a later version's item data changes
    for that item, the correction goes.
  - **New items**: an item the game has and the item data doesn't is added, with its slot, armor or weapon type and
    stats, and ranks like any other ("Seen in the game" as its source). A slow look through Forever's new item
    numbers runs in the background, out of combat, so new items turn up without you finding them first.
  - It's on by default: Settings, Items, **Learn items from the game**. `/lab check` lists what was learned.
## 2.9.83 (2026-12-12)
- **Gear sets is folded into Profiles.** The Gear sets page is gone from the sidebar. Its list, your custom sims (the
  sets made when you change a slot while simming), now sits on **Profiles** under your profiles, with a heading per
  spec and the same Sim, Copy, Rename, Export and Delete buttons. `/lab gearsets` opens Profiles. Nothing is lost: the
  sims are the same ones Character's Custom row lists. "Gear set" elsewhere (the GS row on Character and the Gear set
  button on Talents) still means the game's Equipment Manager sets.
## 2.9.82 (2026-12-12)
- **Fixed: "Bulwark has been blocked from an action only available to the Blizzard UI."** The dungeon tracker (2.9.78)
  listened to the combat log for boss deaths. WoW Forever keeps the combat log to Blizzard's own UI, so asking for it
  brought up that box at login and when zoning. It no longer touches the combat log. Bosses still count from the
  game's encounter events; the fallback is now a boss you or your party had targeted seen dead.
- What's new now shows the newest version's notes (2.9.81's showed 2.9.80's).
## 2.9.81 (2026-12-12)
- **"Not obtainable yet" instead of "raid loot".** Some items in the item data can't be had in WoW Forever yet, by
  WoWSims Forever's phase data: Amulet of the Dawn and the other Epic Armaments of Battle rewards cost the Scourge
  Invasion's insignias, and the invasion isn't running. They were already left out of rankings, but their tooltip
  wrongly called them raid loot. It now says they aren't obtainable yet. **Rank raid loot** still counts them if you
  want to plan ahead.
## 2.9.80 (2026-12-12)
- **The tooltip's UPGRADE line says what it measures.** Under the big percent, a line names your spec and goal and
  what it's against, in the same form as your other specs' lines: for example **Protection · Avoid · your whole gear,
  vs what you wear** (or **vs Prot set** when the spec's linked set is what it's judged against). The percent is how
  much the item adds to your whole gear's score for that goal.
## 2.9.79 (2026-12-12)
- **What I wear is gone from Talents.** A spec's gear card now shows its linked gear set (the **Gear set** button links
  one from the game's Equipment Manager, bank pieces included), or else your theory for that spec. The saved
  "What I wear" copy kept going stale and fought with the linked set, so it's no longer read.
## 2.9.78 (2026-12-12)
- **Dungeon tracker.** In a dungeon or raid, a small window (drag to move) shows:
  - the run's clock, which starts at your first fight;
  - each boss as it dies, with its time, then the bosses still up (with Dire Maul and Stratholme, the wing shows at
    the first kill);
  - the gold you looted, your loot's vendor value, XP, deaths and how many instances you entered this hour.
  A run goes on if you die and run back (or come back within the hour). It ends when the game says the instance was
  reset, when you go into another one, or with **End run**. The x hides the window until you leave; `/lab tracker`
  shows it again.
- **Dungeon runs page** under Tools (`/lab history`): this run, each dungeon's number of runs with its best and average
  time, and every run, newest first. Click a run for its kills with their times and your loot. **Tracker: on/off**
  turns the window off.
## 2.9.77 (2026-12-12)
- **Gold tracker.** A new **Gold** page under Tools (`/lab gold`). It shows:
  - your gold, this realm's and every character's together;
  - this session's earnings, spending, net and gold an hour;
  - today, yesterday, the last 7 and 30 days, for this character or all of them;
  - where the money came from and went: loot, quests, vendors and repairs, the auction house, mail, trainers, flights
    and trades (the window that was open when the money moved).
  Your characters are listed by realm, richest first, with when you last played each. **Forget** (two clicks) removes
  one you deleted. Each character joins the list the first time you log in on it with this version.
## 2.9.76 (2026-12-12)
- **Ring and trinket tooltips compare against both.** The "If you wear it" list now has two columns, one for each
  ring (or trinket) you have, named in its header in the same order as the "in place of" percents above it. Each
  change (health, effective health, spell power, Intellect...) shows what you'd get swapping out the first, then the
  second. Before, the list only went against the weaker of the two.
## 2.9.75 (2026-12-12)
- **Healers' and Feral relics are ranked too.** Holy Paladin librams, Restoration Druid idols and Restoration Shaman
  totems now count in your points, so the relic slot shows a best pick for every spec. Healing has no sim yet, so
  these are estimates worked out from each effect's text (how often you cast the spell it helps, and what the mana it
  saves is worth). Without raid gear (the default): **Libram of Economy** leads for Holy, **Idol of Synthesis** for
  Restoration Druid, **Totem of Urgency** for Restoration Shaman. With Rank raid gear on, the raid ones take over:
  Libram of Light, Idol of Health, Totem of Life. Feral idols were simmed with WoWSims Forever: **Idol of the Dream** for Cat, **Idol of the
  Ursine Twins** for Bear. Shockadin ranks **Libram of Infusion**. Ranged weapons and wands were checked for every
  class: each spec's relic slot now has a ranking.
## 2.9.74 (2026-12-12)
- **Librams, idols and totems are ranked.** They have no stats, only an effect, so the relic slot used to stay
  empty. Each one was now simmed with WoWSims Forever, in the relic slot against an empty one, and its gain counts
  in your goal's points. Protection: **Libram of Fervor** first (worth about 36 spell damage), then Libram of Law
  and Steadfast Libram. Retribution: Fervor, then Law (and Libram of Infusion for Holy Shock builds). Balance,
  Elemental and Enhancement get their idols and totems too. Holy, Feral and Restoration relics aren't simmed yet
  (WoWSims has no setup for them), so they stay unranked.
## 2.9.73 (2026-12-12)
- **Rank PvP gear.** A new setting under Settings, Items, off by default. On, your faction's PvP gear (honor pieces,
  Forever's Premier sets and the battleground reputation gear) counts in every ranking, BiS list, upgrade mark and
  Best. The other faction's never does. Off, a PvP item's tooltip says how to turn it on. Before, PvP gear was never
  ranked: that was the largest part of what other pre-raid lists have and ours didn't (24 of 135 Protection picks
  in one of them).
## 2.9.72 (2026-12-12)
- **Ready for CurseForge.** The addon now carries its CurseForge project number (Leon's Academy, 1866211), so a tagged
  release uploads there as well as to GitHub Releases. Nothing changes in game.
## 2.9.71 (2026-12-12)
- **Clearer spec labels on Character.** The Spec header now reads **Role(Spec) - Based on WoW Forever Sim**, since
  each tree's weights come from WoWSims Forever. The saved-spec row under it is labelled **Custom Spec** (it was
  "Custom", the same word the Sim row uses for custom sims).
## 2.9.70 (2026-12-12)
- **The Gear page under Tools is gone.** Its jobs already live on Character: **Equip theory** puts your plan on, and
  Talents' **What I wear** keeps what you have on. `/lab gear` now opens Character. Sets you built under My sets still
  go on with `/lab set <name>`.
## 2.9.69 (2026-12-12)
- **Threat is now called Prot.** The Protection weights that blend threat and staying alive are named **Prot** on
  Character's Weights row, the Stat weights page, BiS lists and tooltips. The numbers are the same, and your saved
  pick, preferred star and any edits carry over.
## 2.9.68 (2026-12-12)
- **Equipped and Theory switch Sim.** On Character, **Equipped** now turns Sim off and shows what you have on.
  **Theory** turns Sim on. Before, they only changed the view, so Sim could be on while you looked at Equipped. The
  header's Sim button and these two now always agree.
## 2.9.67 (2026-12-12)
- **Auto gear set.** A new **Auto** box at the top right of Character's Profile row, ticked by default. While it's
  ticked, the Equipment Manager set you have on picks your spec and weights (from the set's link, or what its name
  says), at login and whenever you put on another set. Untick it to keep your own picks.
## 2.9.66 (2026-12-12)
- **Ring and trinket tooltips show both.** Under the big UPGRADE / DOWNGRADE line, a ring now shows its percent
  "in place of" each of the two rings you wear (trinkets the same). Before, it only showed the change against the
  weaker one. The "If you wear it" list says which one it's measured against.
## 2.9.65 (2026-12-12)
- **Stat weights rechecked for every class and spec.** WoWSims Forever's own weights haven't changed since our last
  check, and our sim runs were rerun on today's WoWSims. Two problems turned up and are fixed:
  - **Weapon DPS, haste and school damage now count.** Most classes' weights had left out stats WoWSims gives
    numbers for. So a Warrior, Rogue, Hunter, Enhancement Shaman or Feral Druid ranked weapons by their stats only,
    not their damage. Shadow Priests ignored +shadow damage, Elemental and Balance ignored their school's damage,
    and Mages and Warlocks ignored arcane, fire, frost and shadow damage. Every goal now has WoWSims' full set of
    weights. Only armor penetration and a few stats Forever items don't carry are left out.
  - **Protection Threat values hit properly.** The old run's gear sat exactly at the 8% melee cap, so it only
    measured hit past it. A new run below the cap puts 1% hit at 23.7 Stamina (it was 8.1). Past 8%, hit still
    counts at 7.8 per 1% up to 16%, because your spells keep landing more often up to the spell cap. EHP now gives
    hit a little weight too, since landed swings feed Seal of Fury's absorb.
  - **Dodge and parry in Threat and EHP are lower.** A longer run (100,000 fights) showed the old survival numbers
    were high from noise: dodge 2.5 to 0.9 and parry 2.3 to 1.3 Stamina per 1%.
- The Stat weights page calls the second hit row **Hit past the cap**. Item rankings, BiS lists and tooltips
  change to match. Weights you edited yourself stay as you set them.
## 2.9.64 (2026-12-12)
- **The Sim button is in the header now, under Reload UI.** It works the same (click to sim, click again to stop) and
  can be reached from every page, not just Character. Character's SIM row still says what you're simming ("Simming
  Best for Threat").
## 2.9.63 (2026-12-12)
- **The stat sheet shows your theory, with every change marked.** With Sim on, or with **Theory** picked on
  Character, every tab shows your theory: its gear, its planned enchants, and the talents of the spec you picked.
  Each changed number shows its gain in green or its loss in red against what you wear. That covers armor,
  effective HP, Defense, crit immunity, dodge, parry, block, block value, avoidance, uncrushable, attack power, hit,
  expertise, crit, spell damage, spell hit, healing, mana and regen. Overview and the headline tiles already did.
- **Talents that add a flat amount now count when you sim another spec.** That's Anticipation's Defense,
  Deflection's parry, Precision's hit, Conviction's crit and Shield Specialization's block, read from each
  talent's text at its rank. Before, only talents that raise a stat by a percent counted, so a spec with less
  Anticipation still showed your full Defense. Procs and short buffs (Redoubt, Holy Shield) aren't counted.
- Weapon damage, haste and paper DPS still come from what you wear.
## 2.9.62 (2026-12-12)
- **Fix: a new spec shows under Talents in the sidebar straight away.** A spec made from Character's Custom list
  (+ New) only appeared in the sidebar's spec list after you clicked Talents. The list now updates the moment the spec
  is made, picked or deleted, from any page.
## 2.9.61 (2026-12-12)
- **Profile row on Character, above your sets.** A new top row picks who you're planning for: **you** (your own theory,
  Sim off) or one of your profiles (it sims it). The list also has **+ New profile from my theory** and **Manage
  profiles...**. The sets row under it is now labelled **GS** (gear sets).
- **Profiles is now a management page.** Every profile and saved character in one list, yours first, then other
  classes'. Each row has **Sim**, **Copy**, **Rename**, **Export** and **Delete** (click Delete twice: it asks "Sure?"
  first). At the top: **+ New profile from my theory** and **Import**, which takes the text another profile's Export
  gave (the same text Gear sets uses). Copies and imports are profiles too.
## 2.9.60 (2026-12-12)
- **Profiles: "Back to my character" only when it does something.** It's now **Stop simming, back to Armageddon** and
  shows only while you're simming another class or one of your profiles. On your own character it's hidden, so it
  can't turn Sim off by accident.
## 2.9.59 (2026-12-12)
- **Enchanting opens on what you have on.** **On you** shows each slot's current enchant by its icon (an empty slot
  where there's none), marked green for the best, gold where a better one fits, red for none. **Planned** shows your
  plan, marked green when it's on you, gold while it's still to get. Enchant icons in both; no gear icons.
## 2.9.58 (2026-12-12)
- **Enchanting is about enchants.** Each slot around the model now shows its planned enchant's icon, not the gear. Its
  mark and name say where it stands: **green** when it's on you, **gold** while it's still to get, **red** where
  nothing is planned but an enchant would help. The totals read "12 of 12 slots planned · 0 on you · 12 to get".
- **Gone:** the Equipped / Theory switch and **Plan what I have on**. Enchants fit your theory's item for each slot (or
  what you wear where the theory has none), and Best for every slot plans them all.
## 2.9.57 (2026-12-12)
- **Preferred weights for each spec.** On Character, right-click a Weights button (Threat, say) to make it the spec's
  preferred weights: it gets a star, and the spec starts on those weights whenever you come to it (switching spec or
  logging in), even after a sim or a set picked others. You can still click other weights while you're on it.
  Right-click the starred one again to clear it. Your other specs' lines in item tooltips use their preferred weights.
## 2.9.56 (2026-12-12)
- **Colour-coded stats in item tooltips.** In "If you wear it", each stat's name is in the colour of what it's for:
  survival blue (Defense, avoidance, health, armor, block, Stamina), physical damage orange (Strength, Agility, hit,
  crit, attack power), spells purple (spell power, Intellect, spell crit), healing and mana green (Healing, Mana per 5,
  Spirit), and each resistance in its school's colour (fire orange, nature green, frost light blue, shadow purple). The
  number stays green for a gain and red for a loss.
## 2.9.55 (2026-12-12)
- **Sets row on Character, simpler.**
  - **Click** a set: shows its **cached version**, every piece as you saved it, bank pieces too, with its spec. The
    line under your name says "showing Holy, cached" (not "theory") until you change something.
  - **Shift-click** puts the set on.
  - **Right-click** opens a menu: link the set to the spec and goal on screen (or clear it), or **delete** the set from
    the Equipment Manager, which asks for a second click. Your items stay where they are.
- A set piece the game hasn't loaded yet ("item 10279") is asked for, so the set's tooltip names it the next time.
## 2.9.54 (2026-12-12)
- **Item tooltips, laid out like your sketch.**
  - **BiS** comes first: every class's specs the item is in the top 10 for, in class colours, best first
    ("Retribution Paladin · Holy Shock  BiS", "Balance Druid  3rd BiS"). Your own class follows your weights; the
    others come from the item list's ranks.
  - Then the big **UPGRADE / DOWNGRADE** with the percent, and your other specs right under it, each in its role's
    colour (healer green, tank blue, damage orange) with its own percent.
  - Then **If you wear it**: each change once.
  - Gone: the sentence under the verdict, the "instead of ..." after If you wear it, and the leftover "Your tank
    numbers" block at the bottom.
## 2.9.53 (2026-12-12)
- **Fixed: your Holy set's bank pieces didn't show.** Four Holy pieces are random-suffix greens (Emerald Helm, Legplates
  and Sabatons, Lofty Breastplate of Holy Wrath). The game's set list gives only their base item, so Leon's Academy needs
  each one's full link, and it only kept a link when it happened to look at the set while the piece was within reach.
  It never had for yours. Now it keeps the link of every set piece it can see at login, whenever your gear, bags or sets
  change, and the moment you open your bank. **Open your bank once** and the Holy set shows in full anywhere.
- **Holy and Prot follow their specs again.** Both sets were saved as "No set: my own picks" on Talents, so Talents'
  Holy and the tooltips didn't use the Holy set. Once, a set named after a spec that was kept off it goes back to its
  spec; chat says so, and Talents' Gear set menu changes it again if you want.
## 2.9.52 (2026-12-11)
- **"Usable by me" means what your class wears.** Raids' and Dungeons' Usable by me, the "Only sets a Paladin wears"
  switch on Raid, Dungeon, PvP, Crafted and World sets, and the Item database's usable filter showed cloth, leather and
  mail to a Paladin, because a Paladin *can* put them on. They now show only your class's best armor type (plate for a
  Paladin, leather for a Rogue or Druid), plus cloaks, shields and the weapons you can wield. Rankings are unchanged.
## 2.9.51 (2026-12-11)
- **Raid sets**: a new page before PvP sets: every class's tier sets and the other raid sets, by class.
- **Fixed: raid pieces mixed into other set pages.** A set's raid pieces are now a set of their own. The Justice sets
  (Justice Armor, Battleplate and Battlegear, the Paladin Tier 1) come crafted at item level 60 and from raids at 65
  under the same names: the 4 crafted pieces stay on Crafted sets, the 6 raid pieces (head and chest too) are on Raid
  sets. Where the raid pieces drop isn't confirmed yet, and the page says so. `/lab raidsets` opens it.
## 2.9.50 (2026-12-11)
- **PvP sets shows your faction's sets.** A Horde character sees Champion's, Warlord's and The Defiler's sets; the
  **Show Alliance sets too** button adds the other faction's (and Alliance characters get the same the other way round).
  The faction comes from the set's name, since the item data doesn't say. Each set's note names its faction.
## 2.9.49 (2026-12-11)
- **PvP sets, Crafted sets and World sets**: three new pages after Dungeon sets.
  - **PvP sets**: every set with a PvP piece, by quality (Epic, Rare, Uncommon).
  - **Crafted sets**: every crafted set, by profession (Blacksmithing, Tailoring, Leatherworking...).
  - **World sets**: sets from world drops, quests, vendors and reputation, outside dungeons and raids.
  - Each works like Dungeon sets: pick a class (yours to start), only the sets it wears or all of them, every piece
    with where it comes from and its auction price, the game's own set bonus text, and a checklist that ticks pieces
    you own. `/lab pvp`, `/lab crafted` and `/lab world` open them.
## 2.9.48 (2026-12-11)
- **Fixed: What I wear on Talents didn't stay saved.** The active spec's gear was your theory, so Sim filling Best (or
  any change on Character) overwrote it. Now What I wear saves the spec's own gear apart from your theory, and Sim and
  theory edits leave it alone. The heading says which you're looking at: your linked set, "saved (What I wear)", or
  "your theory". The Gear set menu's **My theory** row forgets the saved gear. Filling from a set saves there too.
## 2.9.47 (2026-12-11)
- **One "If you wear it" list in item tooltips.** The stat changes and the tank numbers were two lists saying the same
  thing. Now there's one, with each change once: your real Defense (and how far from crit immune), avoidance, health,
  effective health, armor, block value, spell power, hit and expertise first, then the item's other stats (Strength,
  Intellect, Healing and so on). Against a set you aren't wearing, it lists the stat changes against that set.
- The "Against your theory's ..." line is gone.
## 2.9.46 (2026-12-11)
- **Item tooltips read in plain words.**
  - The big line says what the item adds to your whole gear for your goal: "UPGRADE +2.9%", with an up arrow (it showed
    a down arrow). That's how other gear tools count it, so the numbers line up; before, it compared only against the one
    item it replaces, which made upgrades look huge (+32.9%).
  - Under it, a sentence: "to your Threat score overall · 33% better than Lightforge Helm (worn)".
  - **You gain** and **You lose** list the stat changes in two plain lines.
  - **Best in slot** shows the item's place for every spec and goal of your class: "Protection · EHP  BiS",
    "Retribution · DPS  2nd best", down to #10.
  - Your other specs show the same overall percent. "If you wear it" is now "Your tank numbers with it", and "Against
    your plan's" is "Against your theory's".
- **Rank raid loot** (Settings, Items): puts Hyjal Summit and Barrow Deeps drops in every ranking, list, mark and Best,
  like other addons' suggested lists. Off by default, so pre-raid lists stay pre-raid. A raid item's tooltip says where to turn
  it on.
## 2.9.45 (2026-12-11)
- **Clicking a set switches to it.** On Character's Sets row, a click puts the set on when the game can: nothing in
  your bank (or your bank open) and not in combat. When it can't, Leon's Academy shows its saved copy in Theory instead,
  bank pieces included, and says why ("Holy can't go on (14 pieces are in your bank)"). **Shift-click** only shows the
  set in Theory, without swapping.
## 2.9.44 (2026-12-11)
- **Clicking a set shows it, anywhere.** On Character's Sets row, a click now shows that set in Theory from Leon's
  Academy's own saved copy: every piece as you saved it, the ones in your bank too, with its spec and weights. Nothing
  is equipped and the bank doesn't need to be open, so you can look at your Holy gear and compare items in a dungeon.
  **Shift-click wears the set** through the Equipment Manager. (It was the other way round, and a click tried to wear
  a set whose pieces sat in the bank.)
- A set you keep off Talents ("No set: my own picks") still shows the spec its name points to when you click it.
## 2.9.43 (2026-12-11)
- **Fixed: a tooltip's "Your other specs" could read below -100%** (Holy -141.0% on Soulforge Greathelm). An item worth
  nothing, or less, to a spec's weights now reads **no value** in red.
- Off hand's note on Character is short enough to fit: "no off hand: DPS takes a two-hander".
## 2.9.42 (2026-12-11)
- **Two-handed weights rank two-handers only.** When a goal's best hands are a two-hander (Retribution's DPS and Holy
  Shock; a caster whose staff beats a one-hander and off hand), Main hand's Top 10 lists only two-handers and the off
  hand is off: no off hands in its lists, Gear Hunter, Dungeons, upgrade marks or Best. Your tank and healing goals keep
  one-handers and shields. This works for every class from its own weights.
- **Both hands work as in the game:** picking a two-hander empties the off hand in your theory, and picking an off hand
  empties a two-handed main hand. With a two-hander in your theory, Off hand on Character is dimmed and says why.
## 2.9.41 (2026-12-11)
- **Fixed: simming another spec kept the last sim's gear.** A custom sim (Custom 18, made while you were Protection)
  stayed in use when you picked Retribution, so Ret's theory and preview showed Prot's gear. A custom sim belongs to
  the spec and weights it was made for: change either while Sim is on and it fills Best for the new ones, for every
  class, spec and goal. The custom sim waits in its own spec's Custom list, and picking it brings that spec back.
  Saved characters still follow what you pick while they're on. This was Sim, not the Equipment Manager: your sets
  aren't read into the theory.
## 2.9.40 (2026-12-11)
- **Sim** is a new page under Profiles: every class with its Sim button, yours included, and the characters saved for
  each. Save the sim as a character from the bottom. Your profiles show under your own class there too. `/lab classes`
  opens it.
- **Profiles** is only your character and its profiles now, across the whole page, with Back to my character and
  + New profile from my theory side by side.
## 2.9.39 (2026-12-11)
- **Fixed: Best for every slot on Enchanting changes only enchants.** It switched the page to Theory, which showed your
  theory gear instead of what you wear, and while simming Best it turned your sim into a new custom one. Now the view
  stays where it is: on Equipped it plans the best enchant for each item you wear, on Theory for your theory's items.
  No gear changes and no sim is made; a custom sim you're on keeps the enchants. Picking one enchant, No enchant and
  Plan what I have on work the same way.
## 2.9.38 (2026-12-11)
- **Fixed: the stats on the character screen shrinking again.** Each time Leon's Academy placed its sheet, it sized the
  window from the sheet's current size, which already held the last shrink, so the sheet got a little smaller every
  time (0.94 in your self-check). It now sizes the window from the sheet's full size, plus the border and the list's
  inset that it was missing, so the stats stay full size. (`widen` in `UI.lua` read `GetEffectiveScale` from the
  sheet itself; it now uses UIParent's and the measured gap.)
- **Fixed: the stat sheet's Auto showed the wrong role after you changed spec in game.** A saved spec picked in the
  Talents sub-menu ("New spec 7" here) kept driving Auto, the goals and the plan after you switched to Protection in
  game. When the game's spec changes (a respec, a loadout or the other spec group), Leon's Academy now picks your game
  spec again; a pick made after that holds until the next change. This also clears the stuck pick once after
  `/reload`. (`NS.talentTree` in `Talents.lua` now notices the active spec's tree changing.)
- The self-check's spec line names the spec in use and says when it's a saved one.
## 2.9.37 (2026-12-11)
- **440 Def shows only on tank specs:** Protection Paladin, Protection Warrior and Feral Druid (Bear). It was on every
  spec's Weights row, Holy and Retribution included. Every other goal already sits under the spec WoWSims Forever sims
  or ships weights for, so each spec's Weights now lists only its own goals.
## 2.9.36 (2026-12-11)
- **Fixed:** a gear set's random-suffix pieces (Emerald Helm of Holy Wrath and the like) were missing from Talents'
  Gear for this spec, Shift-click planning and loot comparisons, so your Holy set showed empty slots. The game's
  Equipment Manager gives only an item's base number, not its suffix. Leon's Academy now reads each piece's full link
  where it is (worn, in your bags, or in your bank while it's open) and remembers it, so a banked suffix piece still
  shows. (`NS.setKeys` in `UI.lua` looked items up by number alone; `Live.setLink` in `Live.lua` is new.)
## 2.9.35 (2026-12-11)
- **Raids credits Wowhead first:** each raid's sources start with Wowhead, and the loot section says where it comes
  from. On Hyjal Summit each boss shows **Wowhead:** with the drops Wowhead's guide names, then "timesaver.gg: the rest,
  seen in raid logs". The two agree on every item Wowhead names.
- The Barrow Deeps credits Wowhead for its bosses and Brooch shards; its loot is timesaver.gg's until Wowhead lists it.
## 2.9.34 (2026-12-11)
- **Gear** sits under **Settings** in the sidebar, indented as one of its parts.
- **Settings has plain names:** the first card is **General**, and its switches read Item tooltips, Defense panel on
  screen, Minimap button, Tank numbers in tooltips, Stats on the character screen and Replace the game's stats.
  **Items** reads Rank greens and low-level gear, Upgrade arrows on items, Upgrade % in tooltips and Show the guide after
  updates, each with a one-line note.
- **Precision** is gone from Settings: it was the Precision talent, used only when the game didn't report your hit, and
  Forever always does. (`/lab precision` still sets it.)
## 2.9.33 (2026-12-11)
- **Profiles** is a new page right under Character.
  - The left side is your character, by name, with its profiles: theories you kept, named after you
    ("Armageddon 1", "Armageddon 2"). Click one to sim it; right-click renames, Shift-right-click deletes.
    **+ New profile from my theory** keeps the theory on screen as one, and **Back to my character** returns to you.
  - The right side lists the other eight classes. **Sim** on a class sims it (Sim turns on), and **Save this Mage as a
    character** keeps it, listed under its class.
- **Character** no longer has the Class and Characters rows: they're on Profiles. Spec and Weights moved up, so the
  item list is longer.
- Profiles Sim keeps for you when you turn it on are named after your character too (they were "Armageddon theory").
## 2.9.32 (2026-12-11)
- **DPS** replaces Melee (and Caster) on the stat sheet's Show as row, so it reads Auto, Tank, DPS, Healer. DPS picks
  what to show for you, and its button says which: **DPS · Melee**, **DPS · Ranged** or **DPS · Caster**.
  - Hunters are ranged; Mages, Warlocks and Priests casters; Warriors and Rogues melee.
  - Paladins, Shamans and Druids go by their tree (Balance and Elemental are casters), and on a tree that isn't a
    damage one, by gear: more spell damage than half your attack power (a Shockadin) shows as caster.
- **Ranged tiles** are new: Ranged DPS from your Auto Shot, ranged hit against the boss cap, and ranged crit.
## 2.9.31 (2026-12-11)
- **Item tooltips say if it's an upgrade**, in big letters: the percent better or worse for your goal, with a green or
  red arrow and UPGRADE, DOWNGRADE or SIDEGRADE, and what it's compared with (what you wear in that slot, or the spec's
  set when you aren't wearing it; the weaker ring or trinket; both hands for a two-hander).
- **Every stat you gain or lose** is listed under it by its full name, two to a line, gains in green first.
- **Your other specs:** each of your class's other trees gets its own percent for its goal, against its own set (for a
  Protection paladin: Holy for Healing against your Holy set, Retribution for DPS).
- Settings, Items: **Upgrade verdict in item tooltips** turns it off.
## 2.9.30 (2026-12-11)
- **Gear Hunter** is the new name of the Farm page: the gear in your theory you don't own yet, by where it drops.
  `/lab hunt` opens it (`/lab farm` still works).
- **Hunt** is the new name of the Farm button on Dungeons and Raids rows: it adds the item to Gear Hunter.
## 2.9.29 (2026-12-11)
- **Sim keeps your own theory:** turning Sim on no longer loses gear you picked by hand. Your theory is kept first as a
  profile under your character, "Armageddon theory", on Character's Characters row. Click it to get it back.
- **Sim shows Theory:** turning Sim on from anywhere (the toggle, a custom sim, a class, a saved character) switches
  Character to Theory.
- **Custom sims stop piling up:** changing Best keeps your change in one unnamed custom sim for the spec, and the next
  change replaces it. Rename a sim to keep it; the next change then starts a new one.
- **Custom (sims) is a dropdown** under Sim: pick a sim, right-click to rename it, Shift-right-click to delete it.
  **Clear unnamed** and **Delete all custom sims** (it asks twice) are at the bottom of the list.
- **Custom (saved specs) is a dropdown** under Spec, with the same specs as Talents' sub-menu, and a way back to the spec
  the game has active.
- **+ New** at the end of the Sets row saves what you wear as a new set in the game's Equipment Manager. Name it Prot,
  Holy or Ret and it goes with that spec.
## 2.9.28 (2026-12-11)
- **Talents, Gear for this spec:** a spec now follows the Equipment Manager set that goes with its tree: Prot with
  Protection, Holy with Holy, Ret with Retribution (by the set's name), or the set you pick. It shows what's saved in
  that set, pieces in your bank included, and its "ready to swap" counts those pieces. The heading names the set.
- **Set** (was Gear set) on that card picks which set the spec follows, or **No set: my own picks** to go back to the
  spec's own gear. Picking a set no longer copies it once; the spec follows it as you save it again in the game.
  **What I wear** shows only for a spec with no set.
- **Loot marks** (the upgrade arrow on bags, loot and quest rewards) judge an item against the set of the spec you're
  looking at when you aren't wearing it, so Holy loot picked up while you tank is compared with your Holy set in the
  bank, not your Prot gear.
## 2.9.27 (2026-12-11)
- **Fixed:** Leon's Academy stats in the character screen were small again. Something set the character window back to
  its own width without the resize Leon's Academy listens for, so the stats shrank to fit the narrow column. While the
  character screen is open, Leon's Academy now checks the window's width a few times a second and widens it again
  when it's been put back (`DK.watch` in `UI.lua` only re-placed the sheet when the stats list changed, and
  `setWidths` skipped a width it believed was already applied).
- The self-check's character screen line now gives the window's and the stats column's widths, and warns when the
  stats are shrunk.
## 2.9.26 (2026-12-11)
- **Fixed:** the header's theme name ran over its < and > buttons for long names like Forsaken (Undead paladin). The
  name's button now grows to fit (`HB.show` in `UI.lua` kept it at 100 wide).
- **Fixed:** the stat sheet's subtitle ran off the panel while simming. It now reads "Sim: Best for 440 Def · vs level
  63 boss" and is cut short inside the panel if it's still too long.
- **Fixed:** Enchanting marked a slot red (no enchant) and named a "best" enchant even when nothing that fits adds
  anything for your goal, such as a spell power necklace for a tank. Those slots are no longer red and show no "best".
- **Fixed:** the squares in Enchanting's legend (best, a better one fits, none) showed as empty boxes; they're coloured
  squares now (the game font has no "■").
- **WoWSims data:** each row under Ratings says what it counts ("rating per 1%", or "per Defense point" for Defense),
  and a weight set borrowed from another class says so, such as Druid's "priest/healer (borrowed from Priest)".
## 2.9.25 (2026-12-11)
- **Enchanting** is a new page in the sidebar, right under Character (`/lab enchants`). It's laid out like Character,
  your model with every slot around it, with **Equipped** and **Theory**, but each slot shows its enchant: the one on
  it now, read from the game, or the one you planned.
- Each slot is marked against the best enchant for your goal: green when it has the best, gold when a better one fits,
  red when it can be enchanted and has none. The weapons' enchants sit under the doll, and the doll counts how many
  slots are enchanted.
- **Click a slot** for every enchant that fits it, best for your goal first, with its stats, where it comes from and
  its score. Click one to plan it, or **No enchant** to clear the slot's plan.
- **With no slot picked**, the right side lists each slot's enchant now and planned, then **To get**: the planned
  enchants you don't have on yet, grouped by where they come from.
- **Best for every slot** plans the best enchant everywhere, and **Plan what I have on** copies the enchants you wear
  into your plan.
- The game needs a full restart, not just a reload, to load the new page.

## 2.9.24 (2026-12-11)
- **Spec on Character**: Auto is now a checkbox on the Spec line instead of a button, and your class's three trees
  fill the row. Ticked, the tree with the most talent points is your spec (it shows in gold). Clicking a tree picks it
  and unticks Auto; unticking Auto keeps the tree it had found.
- **Custom row under Spec**: your saved specs from Talents (New spec 1 and the rest) sit on their own row, up to four.
  Click one to switch to it, with its talents, goals and gear plan, and click it again to go back to the spec the game
  has active. **+ New** starts a saved spec with no talents and the gear you wear.
- The Weights row moved down a little to make room, so the item list under it is a bit shorter.

## 2.9.22 (2026-12-11)
- **Class row:** your own class is its own button at the left of Character's Class row, always there. The other eight
  classes sit to its right as class icons. They're locked (dimmed) while Sim is off; turn Sim on and click one to sim
  that class: its specs, goals, the gear it can wear, Best and enchants. Each class keeps its own theory, as before.
- **Characters row** (new, under Class): your character's name first, then the characters you saved, then **Save**.
  With Sim on, Save keeps the sim on screen as a new character, named Mage 1, Paladin 1 and so on until you name it.
  It keeps the class, spec, goal, items and enchants, and for your own class the talent spec picked on Talents. Sim
  works for your own class too, so you can save more than one version of your own character.
- Click a saved character to sim it; what you change while it's on is kept in it, like a custom sim. Right-click
  renames it and shift-right-click deletes it. Saved characters show only on the Characters row, not on the Custom row.
- **Sim off brings you back to your own class.** Logging in with Sim off does too, if you were planning for another
  class before this version.

## 2.9.21 (2026-12-11)
- **Fixed:** the stat sheet lost the sim's green and red changes. While Sim is on, the three headline tiles (Avoidance,
  Effective HP and Defense for a tank, and the tiles for the other roles) and the Overview's Attributes rows now show the
  sim'd character, each with its gain (green), loss (red) or no change (grey =) against what you wear beside the number,
  and the subtitle says which sim (for example "Simming Best for EHP"). Turn Sim off and the sheet shows only live
  numbers again. 2.9.10 took the changes off the sheet (it dropped `simPair` and each tile's `c.d` text in
  `Sheet.lua`); they're back, now with the sim'd number on the tile, from `NS.planStats` against `NS.wearStats`.
- Paper DPS on the Melee tiles comes from the game's weapon swing, so it stays live and shows the sim's attack power
  change beside it. The Defense, Offense, Healing, Gear and Talents tabs stay live.

## 2.9.20 (2026-12-11)
- **Stat weights is tidier.** The Goal list now starts with your spec's goals, with the one you picked marked, then
  your class's other specs, then every other class. Each class is a heading in its class color that you click to open
  or close: yours starts open and the others start closed, so the list is short. Specs are subheadings under their
  class, and goals for any spec come last.
- The left card's parts each sit under their own label (Goal, then Ranking, every goal), so the intro text no longer
  runs into the Goal box.
- The buttons are in two labelled rows: **Share and copy this goal** (Export, Import, Copy, Rename, Delete) and
  **Start over** (Reset this goal, Start from EHP or Threat, Restore all to defaults).
- **Restore all to defaults** is new: it puts every goal's weights back to default, turns Drop weights at caps and
  Custom's best armor only back on, and keeps your copies. It asks twice, like Delete.
## 2.9.19 (2026-12-11)
- **Fixed:** a gear set on Character's Sets row lost its pieces when they weren't on you. When a piece of a set is in
  your bank, the game's Equipment Manager can drop it from the set, so the set no longer held what you saved. Leon's
  Academy now keeps its own copy of each set's pieces, taken whenever it reads the sets. A piece the game drops while
  it's in your bank (or anywhere off you) stays in the set; a piece the game drops while it's on you leaves the set, since
  that's you taking it out; a re-saved set's new pieces replace the old. `Live.gearSets` in `Live.lua` counted a set
  from the game's own item list, which loses banked pieces; it now counts from `Live.setItems`, the saved copy
  (`DB.setItems`, by set name).
- Clicking a set puts on only the pieces you carry and says which are in your bank or missing. Shift-click still plans
  the whole set in Theory, banked pieces included, and so does filling a spec's gear from a set on Talents. A set's
  tooltip lists each piece that isn't on you and where it is, and its counts say how many are in your bank.
- A set the game already emptied before this version has nothing for Leon's Academy to keep: wear it once (from the
  bank) and save it again on the Equipment tab, and from then on it stays whole.
## 2.9.18 (2026-12-11)
- **Item database** is a new page at the top of Bulwark in the sidebar: every item Leon's Academy knows, in one list.
  Search by name or where it comes from, filter by slot, source and **Usable by me**, and sort by your goal's score,
  item level or name. Hover a row for the item's tooltip; **Sim** puts it in your theory, like Top 10. `/lab items`
  opens it.
- **Renamed:** the Tier 0 and Tier 0.5 page is now **Tiered sets**, and the page for every other level 50-60 dungeon
  set is now **Dungeon sets** (it was Other dungeon sets).
- **Tiered sets:** a Tier 0 piece ticks itself when you have the Tier 0.5 piece it became, since the Pre-Raid .5 quests
  take the Tier 0 piece. Soulforge Sabatons tick Lightforge Boots, and the row says which upgrade you have.
## 2.9.17 (2026-12-11)
- **Fixed:** clicking one of your Equipment Manager sets on Character's Sets row (Prot, Holy, Ret) didn't put it on.
  The game's swap can say no without an error, and Leon's Academy took that as done. It now checks what the game says
  and, a moment later, whether the set is really on; if not, it puts the set's items on itself, one at a time, and says
  which are missing from your bags. `R.wear` in `UI.lua` read only `pcall`'s first result, never `UseEquipmentSet`'s own
  `false`.
## 2.9.16 (2026-12-11)
- **Custom row under Sim** is back on Character and now follows you: change one slot while **Best** is on and your
  theory becomes a new custom sim (Custom 1, Custom 2 and so on) for your spec, with your change in it. Best stays as it
  was. Click the custom sim to keep working on it.
- **Custom sims belong to a spec.** The Custom row shows only the sims for the spec you picked (older sims show for
  every spec).
- **Gear sets** is a new page under Theory Crafter, like Talents and Stat weights: Best for your goal first, then your
  sets by spec, each with its slots, items and enchants. Sim it, Copy, Rename, Export, Delete, and **Import a set**.
  New sets show on Character's Custom row straight away.
- **Stat weights** moved up into Theory Crafter, after Gear sets. It gains **Copy**, **Rename** and **Delete**: copy a
  goal to make your own, listed beside the original.
## 2.9.15 (2026-12-11)
- **Search** moved to the left of the header, right beside the title.
- **Theme switcher** in the header, right of the search: < and > step through the themes (or click the theme's name;
  right-click goes back). Like the Settings page's switcher, a new theme applies after a reload.
- **Reload UI** button beside it. Once you pick a new theme it reads **Reload to apply**.
- The Sets row already lists only your Equipment Manager sets, with Sim on its own row under it (since 2.9.8), so it
  is unchanged here.

## 2.9.14 (2026-12-11)
- **WoWSims data:** the raw runs and shipped weight sets now sit with the class and spec they feed, under the goal's
  math, instead of in one long list at the bottom. The one behind the goal you picked comes first, then the rest of
  that class's. Each starts closed; click its header to open it, and it stays open.

## 2.9.13 (2026-12-11)
- **The title's subtitle** now names the sidebar's headers in their order: Theory Crafter · Bulwark · Tools, in place
  of "Bulwark - Theory Crafting". It reads them from the sidebar, so if a header is renamed or added, the subtitle
  follows.

## 2.9.12 (2026-12-11)
- **Raids** is a new page at the end of the Bulwark section of the sidebar, for the three raids that opened December 9:
  Hyjal Summit, The Barrow Deeps and Onyxia's Lair. `/lab raids` opens it too.
- **How to get in:** where each raid is and what unlocks it. Hyjal Summit is open at 60. The Barrow Deeps' last three
  bosses need the Brooch of the Wardens. Onyxia's Lair shows the Drakefire Amulet quest chain for your faction, with a
  button for the other one.
- **Bosses and loot:** every boss by wing with the loot seen in raid logs, marked Plan and Have, with Usable by me and
  Farm like the Dungeons page. Tier tokens are listed by name.
- **The Watchers:** for The Barrow Deeps, how the reputation is earned and the sixteen rings it sells.
- **Not confirmed yet** keeps apart what no source has settled, such as the reputation the brooch needs. **Sources**
  lists where it all came from; click one to copy its address.
- The item data is updated to the newest WoWSims Forever database. The new raid gear stays out of your goal's
  rankings, like other raid gear, and Hyjal Summit and The Barrow Deeps join the Dungeons page's raids.
- The game needs a full restart, not just a reload, to load the new page.

## 2.9.11 (2026-12-11)
- **Feature guide** is a new window with every feature, page by page in the sidebar's order, a name and a line or two
  each. It shows once after an update, when you close What's new.
- **Don't show this after updates** at the bottom of the guide stops it showing after updates, for your whole account.
  Settings has **Show the feature guide after updates** to turn it back on.
- Open the guide any time with `/lab guide`, the **Feature guide** button on What's new, or **Open the feature guide**
  in Settings.

## 2.9.10 (2026-12-11)
- **The stat sheet shows only live numbers.** The window's Stat Sheet and the Leon's Academy panel on the game's
  Character frame no longer show the sim's green and red changes on their headline tiles, or the sim's name in the
  subtitle. Its "Now and with your plan" section hides while Sim is on.
- **The sim's gains and losses** now sit on Character's stat strip, under each of the five numbers (for example
  STAMINA +53). Hover the strip for every number the sim changes: health, armor, defense, avoidance, stats and more.
- **Specs count in the sim.** When you pick a saved spec or your other game spec on Talents, the sim uses that spec's
  talents, so a talent that raises Stamina, Strength, armor, health or mana by a percent changes the sim's numbers.

## 2.9.9 (2026-12-11)
- **Sim mode** is a small header in the Talents sub-menu that groups every spec you sim (your saved specs and
  New spec) under Primary and Secondary, the game's own two.
- **The sidebar scrolls** with the mouse wheel when it's taller than the window (Talents open with several saved
  specs), so the last pages no longer run off the bottom.

## 2.9.8 (2026-12-11)
- **Sim** has its own row on Character, under the Sets line, and the row says what it's simming (Best for your
  weights, or a custom sim's name).
- **Custom** is a new row under Sim that holds your custom sims (Custom 1, Custom 2 and so on). With none yet, it says
  how to make one.
- **Sets** now holds only your Equipment Manager sets, so set names have more room.

## 2.9.7 (2026-12-11)
- **Clear and sync** replaces Clear my ticks on the Pre-Raid .5 page. It clears the steps and shopping items you ticked
  by hand, asks the game to load the Tier 0.5 items, and reads everything again from the game: your quests, bags, bank,
  what you wear and your gold.
- The Pre-Raid .5 page now follows the game while it's open. Handing in a quest, looting or banking an item, changing
  gear or gaining gold updates it without a click.
- A part counts as done when you have its Tier 0.5 pieces in your bags, your bank or on you, so its steps and shopping
  list tick too.

## 2.9.6 (2026-12-11)
- **Equipped** is the new name of Character's Wearing view (and the Wearing line in the slot panel).
- **Class** has its own row at the top of Character's right side, with the **Spec** row under it, each with its own
  header.
- **Weights** is the new name of the Goal row: the buttons pick which stat weights rank your gear.
- **Sidebar headers** are bigger, in the title font and gold, each with a gold line: **Theory Crafter** (was Planner),
  **Bulwark** (was Dungeons and sets) and **Tools**.
- **Top 10** is the new name of Top picks, and it lists ten. With no slot selected it lists every slot's ten best, each
  slot under its own header (rings and trinkets once); a selected slot shows only its ten.
- **BiS list** stays one best item per slot, the whole set at a glance, so it no longer matches Top 10 with no slot
  selected.

## 2.9.5 (2026-12-11)
- **Sim** on Character: a toggle at the start of the sets line. On, your theory (the plan) is the best gear for your
  goal by your weights, every slot, and it fills again when you pick another goal. The Farm page follows whatever sim
  is on, and its heading names it.
- **Custom sims**: picking an item in Top picks or the BiS list turns Sim on and keeps your picks in a custom sim
  (Custom 1, Custom 2...) on the sets line. Further picks and enchants go into the same sim. Click one to sim it again;
  right-click to rename it; Shift-right-click to delete it.
- **Gains and losses on the stat sheet**: while simming, each headline tile shows what the sim's gear gains (green)
  or loses (red) against what you wear, beside the number (avoidance, effective health and Defense for a tank; the
  matching numbers for melee, casters and healers). The sheet's status line names the sim.
- **Theory**: Character's Plan view is now Theory, and Equip plan is Equip theory.
- The **Set** view is gone (its button, the set picker and Plan this set).
- **Sim** replaces each top-picks and BiS row's **Farm** button: it puts that item in your sim (a custom sim when you
  pick), so the Farm page farms it too. The row reads **In sim** once your sim has it. (Stars from the Dungeons page
  still count for Farm.)
- **Headers and dividers** on Character's right side: Class and spec, Goal, then the slot, each set off by a line.
- **Sidebar headers**: Planner (Character, Talents, Farm), Dungeons and sets (Dungeons, Dungeon sets, Pre-Raid .5,
  Other dungeon sets), Tools.
- **Pre-Raid .5** is the new name of the Tier 0.5 quests page. `/lab quests` still opens it.
## 2.9.4 (2026-12-11)
- **Tier 0.5 quests** is the new name of the Upgrade chain page (/lab quests opens it). A part whose last quest the game
  says is done ticks everything in it: its steps, its gold and its whole shopping list (shown as handed in). A step whose
  quest is done ticks the steps before it too, since each part's quests go in order.
- **Talents** in the sidebar has an arrow that opens and closes its specs (Primary, Secondary, your saved specs and New
  spec). It starts open and lists them on every page; closed, it keeps just the spec you picked.
- **WoWSims data**: the picker reads top down: Overall (the goals for every class), Class, then each of that class's
  specs with its goals. Buttons fit their names and wrap to a new line, so none is cut off or runs into the next.
- **WoWSims data**: each goal's stats sit under headers: Attributes, Attack, Spell power, Hit, crit and haste, Defense,
  Health and mana.
- Fixed: set bonuses on Other dungeon sets showed bare "(3)" lines when the game hadn't filled the bonus text in yet.
  Those wait and are read again a moment later; two bonuses at one piece count share one line with both texts.
## 2.9.3 (2026-12-11)
- **Other dungeon sets** is its own page, under Upgrade chain: the Scholomance class sets, Ironweave, the Postmaster,
  the Gladiator, Spider's Kiss, Dal'Rend's Arms and Forever's own sets, each a section with its pieces, drops, prices and
  set bonuses. The sets your class wears start open; "Open all" and "Close all" on the left, with what you've collected.
- Dungeon sets now holds Tier 0 and Tier 0.5 only.
## 2.9.2 (2026-12-11)
- **Sets line** at the top of Character: a button for each of your Equipment Manager sets (the character screen's
  Equipment tab), with its icon. The set you wear is lit; the one that goes with the spec on screen reads gold; one with
  pieces missing, red.
  - Each set goes with a spec: the one its name starts like (Prot, Holy, Ret), or the spec and goal you link it to.
  - Click: wear the set and show its spec and goal. Shift-click: plan its items. Right-click: link it to the spec and
    goal shown now (again to clear).
  - When a set goes on any other way (the Equipment tab, a macro), the page follows to its spec and goal.
## 2.9.1 (2026-12-11)
- **Shopping lists with prices**: every material in the Upgrade chain's shopping lists is linked by item id: its icon,
  the game's tooltip on hover (with your auction house addon's price line), and how many you carry. With an auction house
  scanning addon, each line shows
  its last scanned auction price (and how old the scan is), and the list's heading what the rest will cost you.
- Each part's gold is its own line, ticked when you carry enough.
- "Search the auction house for ... items you still need" opens them in your auction house addon's shopping search (the auction house
  must be open).
- Dungeon set pieces that sell show their auction price too.
- Fixed: Part 3 needs 4 Dark Runes and 8 Large Brilliant Shards (not 8 and 16). Part 2's list now has the three
  Ectoplasms, Goblin Rocket Fuel and the Fel Elemental Rod; Part 4's the Bloodkelp and 40 Blackrock Bracers.
## 2.9.0 (2026-12-11)
- **Dungeon sets**, reorganised as a checklist of sections you open and close: Tier 0, Tier 0.5 (the version for your
  spec, with which upgrade part gives each piece) and its bonuses, then every other level 50-60 dungeon set: the
  Scholomance class sets (Necropile, Cadaverous, Bloodmail, Deathbone), Ironweave, the Postmaster, the Gladiator,
  Spider's Kiss, Dal'Rend's Arms, and Forever's Defias Enforcer's Garb and Partners in Crime. Each piece shows where it
  drops and ticks itself when it's in your bags, bank or worn; tick the rest by hand. Bonuses of the other sets come from
  the game's own tooltips. Sets your class can't wear are hidden; "Showing every dungeon set" shows them all.
- **Upgrade chain** is its own page: Parts 1 to 4 as sections, each with what you get and hand in, the cost, a shopping
  list (with how many you carry) and every step. A step ticks itself when the game says its quest is done; tick the
  others as you go. Part 4's steps are your class's own.
## 2.8.0 (2026-12-11)
- **Every item and every enchant**: all 7,429 items in WoWSims Forever's database (every level and quality; level 50+
  random suffixes spelled out, about 19,000 entries) and all 215 enchants, armor kits, spikes, scopes and arcanums.
  Rankings, top picks and the BiS list still leave out green and below-50 gear unless Settings, Items, "Rank green and
  low-level items" is on (random world-drop greens would crowd out what you can farm).
- **Enchants in your plan**: Character, pick a slot, "Plan an enchant" lists every enchant that fits (your class, a
  two-hander, a shield or an off-hand item), best for your goal first; "Best for every slot" plans them all. Planned
  enchants count in your plan's numbers, the strip under the doll and the Set view.
- **Plan for any class**: the class button by the specs on Character. Its specs, goals, the gear it can wear, rankings,
  BiS list and enchants; each class keeps its own plan. The stat sheet and talent trees stay your character's.
- **Talent bonuses count**: Divine Strength, Toughness, Survivalist, Arcane Mind, Demonic Embrace and the rest (read from
  each talent's own text), and Blessing of Kings, in your plan's numbers, "What +10 of each gets you", item tooltips and
  rankings: +10 Strength on an item is +11 on you with Divine Strength.
- **Glancing blows** come from the game itself (its glancing chance and damage for your weapon skill) where it says.
- **Measured in your fights** (Defense tab): every physical swing enemies aim at you, counted as missed, dodged, parried,
  blocked, crit, crushing or hit, to check the sheet's numbers. /lab measured shows them, /lab measured reset clears them.
- **This session** (Gear tab): what each gear swap, Defense skill-up and level did to your numbers since you logged in.
- **Upgrade marks**: a gold star on items in your plan and a green arrow on upgrades for your goal, in your bags (the
  game's and bag addons built on its item buttons), the loot roll window and quest rewards. Settings, Items, "Upgrade marks on items".
- **My sets** (Gear page): build gear sets from items you own, slot by slot, with an icon; Equip, Plan this set, or
  /lab set name.
- **Search** in the window's header: items, pages, goals, dungeons and bosses. An item opens its slot on Character
  (Shift-click links it), a dungeon or boss opens it on the Dungeons page.
- **WoWSims data** page: pick a class, then its spec's goal.
- **What's new** (this box): shown once after each update; /lab news shows it again.
- Leon's Academy is in the game's addon menu by the minimap.
- New file (Extras.lua): restart the game once after updating.
- Character screen: Leon's Academy's stats always replace the game's stats there. The window widens to fit them the way
  other stat sheet addons do: Forever's widths (631, a 233 stats pane) plus the difference, set directly and again after each of
  Forever's own resizes, and back to Forever's widths when they stop covering the list. As a fallback the sheet is
  scaled to fit inside the window. No Show/Hide button and no x on it; Settings still has the switch. Switched back on
  once for anyone who had hidden it.
- Mark of the Chosen is in the item list (a green quest trinket the quality filter left out).
- Accuracy check (`/lab check`, self-check): an item's bonus armor counts as armor, not block value (Stalwart Cloak showed
  "Block value game 0 / Bulwark 80; Armor game 126 / Bulwark 46"). The item data was right; only the check was wrong.
- Character screen: the stat sheet docks over Forever's stats column (`CharacterStatsPaneScrollBox`) even when a hidden
  pane named `CharacterStatsPane` exists, re-docks when the column shows or hides (tabs, folding the pane), and keeps the
  game's list hidden when the game redraws it.
- **Stat weights**: the goal is a dropdown (your spec's goals first, then every class and spec under its own heading)
  instead of a column of 40 buttons running off the page.
- No other addon is named in Leon's Academy's own screens: the BiS list's picks from another addon and the tooltip's
  BiS line from it are gone (and their key from `goals.json`). The page Leon's Academy adds inside an addon suite's
  window stays.
- Self-check: chat text the game hides in combat no longer raises an error in the self-check's chat watcher (it
  fired once per chat line in combat: 113 times in one session).
- **Dungeons** page (`/lab dungeons`): every dungeon, wing and raid with each boss's loot and drop chances, marked BiS,
  ranked for your goal, Plan and Have. Filters: Usable by me, Goal picks; Farm adds an item to your farm list.
  New file `Dungeons.lua`: restart the game (not just /reload) after updating.
- **WoWSims data** page under Tools (`/lab sims`): every raw number WoWSims Forever gave us and the math from it
  to each goal's default weights, stat by stat (raw, worked out, what the goal ships, same / differs / own and why),
  the full Protection run (DPS, TPS, DTPS, TMI, Death), every spec's shipped weights, the rating table and the licence.
- The same tables are in `docs/research/wowsims-math.md`, written by `tools/build_addon_data.py` from the same code
  (`tools/sims_math.py`), so the page and the file always match. Goals built from a run say how in `goals.json` (`"sim"`).
- WoWSims Forever's MIT notice ships with its data (`docs/research/snapshots/WOWSIMS-LICENSE.txt`).
- **Dungeon sets** tab: every class's Tier 0 to Tier 0.5 set, piece by piece (where Tier 0 drops, the Tier 0.5
  stats, which part upgrades it, set bonuses), and the four-part upgrade chain with your class's Part 4 steps.
  Facts from Method.gg's guide, checked against the WoWSims Forever database. New files: needs a full game restart.
- Stat sheet, **Healing** tab: your biggest heal with and without a crit, its average, Lay on Hands, burst HPS (first 10
  seconds), sustained HPS over a 1, 3 or 5 minute fight on your mana, when you'd run out at burst pace, and healing from a
  full bar. Each heal in a table: average, top, crit top, per second, per mana, casts from full. Every healing class.
- **Offense** tab: the same for damage spells (with your chance to land them on a boss), your biggest swing and crit,
  melee DPS from behind and from the front (glances, crit suppression, parries counted), and Auto Shot for hunters.
- **Talents** tab (Paladin): block, avoidance with block and crushing blows with neither proc, Holy Shield alone,
  Redoubt alone, and **both up**, plus the swing table with both. The tank tile shows avoidance with both procs.
- Spell numbers come from the game's own spell files (WoWSims Forever's copy): `tools/build_spells.py`, `data/spells.json`.
- Readable: long labels wrap instead of running under their value or being cut off, talent descriptions show in full.
- Character screen (WoW: Forever): the stat sheet now finds Forever's stats list (it looked for a retail pane that
  Forever doesn't have). It covers the list on the Character tab and sits beside the window on Equipment and Titles,
  or when the right pane is folded. If it can't dock, the chat says why instead of failing silently.
- **Self-check**: `/lab selftest` tests the addon inside the game (loading, every page, the stat sheet and character
  screen, live stats, item data, talents and both specs, goals switching weights and gear, gear sets, the slot filter,
  dual-wield hit, tooltips, title font, minimap button, Lua errors) and puts your settings back when it's done.
  Results, and the Lua errors the addon raises while you play, are saved account-wide in `BulwarkCheckDB`;
  `python tools/read_selfcheck.py` finds them on your PC after a `/reload` and prints the report. Checks for features
  a build doesn't have are skipped. New file: restart the game once.
- A **Leon's Academy** button under the character screen's bottom right corner opens the whole window.
- The sheet's x turned it off for good with no hint; it now says how to turn it back on, and it's switched back on once.
- Item data for every class: cloth, leather and mail, every weapon type including two-handers and held-in-off-hand
  items, wands, bows, guns, thrown, totems and idols, and every random suffix ("of the Owl" and the rest). 3,749 items, up from 1,905.
- Rankings, the BiS list and the Set view show only what your class can wear and wield (WoWSims Forever's class rules).
  Tank goals rank the best armor your class wears; a class that carries a shield skips two-handers for tank and healing goals and tanks with a shield.
- The off-hand and ranged slots are named for your class (Shield, Off hand, Libram, Totem, Idol, Ranged), and only
  paladins start with the Protection starter plan.
- Custom's switch is now "best armor only" (was "plate only").
- Item data now carries weapon DPS (main hand, off hand and ranged), haste, arcane, fire, frost, nature and shadow
  damage, spell penetration, ranged-only and feral attack power, and the percent bonuses WoWSims keeps apart (ranged
  hit, spell crit, Blackhand's Breadth's crit, feral combat skill). Same 3,749 items; no stat on an item changed.
- Stat weights has a row for each of those (the list scrolls), and imported weights strings carry them.
- Retribution weights now count main hand DPS, haste and spell penetration (WoWSims Forever's presets), and Threat
  counts haste and main hand DPS (the same WoWSims run as its other weights). Ret's best main hand is now a two-hander.
- BiS list: the hands show the better of a two-hander alone or a one-hander with an off hand (the off hand stays empty
  under a two-hander); a class that dual wields can get a weapon in the off hand; ring 2 and trinket 2 are never the
  same item as ring 1 and trinket 1.
- New title: **Leon's Academy** in a script font (Great Vibes, bundled with its open license) over **Bulwark - Theory Crafting**,
  in the window and on its page in an addon suite's window. The font is a new file: restart the game once after updating.
- **Gear set** line on Character, under your name: the Equipment Manager set you have on (green), then your other
  sets (red when some of their items can't be reached). Hover it for each set's pieces worn, in bags and missing.
- Talents, Healing and roles follow your class, not just Paladin:
  - With no talent points, your spec comes from your stance and gear (Righteous Fury, Defensive Stance, Bear Form, healing or spell power), not always Protection. A Paladin with nothing else to go on still starts on Protection.
  - `NS.spec()` also gives `id`, the class and tree together (`priest_holy`, `paladin_holy`), so a Holy Priest and a Holy Paladin can be told apart.
  - Show as only offers the roles your class plays (a Mage: Auto and Caster; a Warrior: Auto, Tank and Melee).
  - Caster tiles and the Offense tab show spell power in your spec's school (Fire, Frost, Shadow and so on), not always Holy.
  - "+10 spell power" names your own class's spells.
  - Talents tab: the damage-taken section shows for any tank or anyone with a tanking talent, not only Paladins; every class gets its talent list.
  - Healing tab: heals over time (Renew, Rejuvenation) count duration / 15s of your healing; absorbs and Lay on Hands show their size; classes with no heals say so.
- **Dual wield**: with a weapon in each hand, the Offense tab shows a second hit bar for white hits, which miss 19% more
  and cap at 27% vs a level 63 boss (specials, Heroic Strike and Cleave still cap at 8%). Where your swings go counts
  the extra misses, and the Melee tiles show both caps.
- **Ranged hit**: read from the game (`CR_HIT_RANGED`), shown on the Offense tab when you carry a ranged weapon or play
  a Hunter, against its 8% cap.
- Stat weights: **Hit past it (dual-wield)** (`hi2`) counts from 8% to 27%; goals can set `hitDW` for it and
  `hitKind: "ranged"` to rank on ranged hit. Item tooltips compare a one-hander with your off hand too while you dual wield.
- The goal you pick drives everything: the **Stat weights** page opens on it and follows it (picking one of your
  spec's goals there picks it on Character), and Avoid's fixed weights show there too.
- **BiS list**: the other addon's blue picks show only for a goal it has a list for (a key in `goals.json`);
  DPS, 440 Defense and Holy Shock say it has no list instead of showing Protection's or Retribution's.
- Character: the gear list follows the slot you select. **BiS list** shows only that slot (both rings or both
  trinkets for a ring or trinket). Click the selected slot again to see every slot's best item, in either view.

## 2.7.1 (2026-12-10)
- The web planner is gone: the addon is the whole tool. Removed the planner page, its sims, the local server and
  `Start Bulwark.bat`, and the addon's import and export of web plans (`/lab import`, `/lab export`).
- The Sync page is now **Gear** (equip your plan, or make what you wear your plan); `/lab gear` opens it, `/lab sync` still works.
- The item list moved from `web/items.json` to `data/items.json`. The WoWSims data stays in the addon's SIMS tab.

## 2.7.0 (2026-12-10)
- Protection goals: **DPS** (was Dungeon) first, then EHP, Threat, Avoid, **440 Defense** (was Custom).
- **Set** view on Character (Wearing, Plan, Set): any item set on you, owned or not, with its numbers; Plan this set.
- **BiS list**: your goal's best item for every slot, with another addon's BiS pick for your spec when you use it.
- The strip under the doll shows your goal's five most valuable stats, now / plan / set.
- **SIMS** side tab: the WoWSims Forever data behind your goals (the Protection run, the Retribution presets, ratings).
- Tooltips: colour-coded, separated sections (ranks, source, another addon's BiS, plan, "If you wear it").
- Labels fit: Auto shows the tree or role it picked in gold; shorter tile lines; regen split into resting and casting.
- Character screen: when its stats pane is folded, the stat sheet sits beside it instead of hiding.

## 2.6.1 (2026-12-10)
- The stat sheet takes the place of the game's stats in your character screen (Settings: "...in place of the game's stats"; off puts it beside the window). The header's Stat sheet button is gone: the STATS tab opens it.
- "Show as" changes the headline tiles on every tab (Tank: avoidance, effective health, Defense; Melee: paper DPS, hit, expertise; Caster: spell power, spell hit, spell crit; Healer: healing, heal crit, regen).
- The sidebar summary follows your goal: Defense for tank goals, hit and expertise for damage, spell hit for Shockadin, healing and mana for Healing.
- Talents read Forever's own trees (trait groups, in the game's order) and lay talents out on the game's grid even when a few sit off their line.

## 2.6.0 (2026-12-10)
- `/lab` is the command (`/blw` and `/bulwark` still work); the addon calls itself Leon's Academy everywhere.
- **Spec**: read from your talent points (or picked) at the top of Character; each spec shows its own goals and remembers its pick. Protection: EHP, Threat, Dungeon, Avoid, Custom. Retribution: DPS (Unsealed Wrath) and Holy Shock, both WoWSims Forever. Holy: Healing, Shockadin. Aggressive Threat is gone (it was Threat without survival).
- **Custom** starts as 440 Defense: Defense first until crit immune, then survival.
- **Talents page**: your class's three trees from the game, current and a plan you click (more or fewer ranks), points against what you can spend, export as text.
- Sidebar: Character, Talents, Farm (was Best runs); Stat weights, Sync, Settings (Sync and Settings are separate pages now).
- Stat sheet: paper DPS, swing, weapon skill, durability and item level now show (a helper kept only the first number the game returned). Talents tab lists every talent you have for any class; Healing lists your class's heals; Auto role uses your spec.
- New file (`Talents.lua`): restart the game after updating.

## 2.5.2 (2026-12-10)
- WoWSims Forever is the default: EHP, Threat and Aggressive Threat now use WoWSims' simmed Protection weights (survival, both, threat), Retribution its shipped preset.
- Item tooltips show another addon's pre-raid BiS ranks for your class (read live through its public API).
- Research docs keep only our own text and references; other tools' numbers are compared locally with `tools/research_check.py --compare`.

## 2.5.1 (2026-12-10)
- Expertise and hit in both units: the stat sheet shows percent and rating (and expertise points: 1 point = 0.25% = 2.5 rating); the Stat weights page shows each rating weight per 1% and per rating. Imported weights strings may use ExpertisePoint.
- Detailed README; research folder (`docs/research/`: summary, full report, notes, sources, snapshot) and `tools/research_check.py` to recheck it; `refresh-research` skill.

## 2.5.0 (2026-12-10)
- Weights drop at the caps: hit counts to 8% (16% spell for Shockadin), expertise to 6.5% (tanks: half to 14%), Defense to the crit-immune target, then its past-cap value. Items are judged against your stats without what you wear in their slot. Switch on the Stat weights page.
- Retribution weights now come from WoWSims Forever's Unsealed Wrath sim (MIT).
- Stat sheet: Avoidance shows miss + dodge + parry, with block and with Holy Shield up underneath; "Now and with your plan" on the Overview; resistances as coloured chips; empty swing-table entries hidden.
- The Defense page is gone: the stat sheet (side tab) has all of it. `/blw stats` opens the sheet.
- Fixes: Agility crit and Intellect spell crit read through the client's real calls; plan Health uses 15 per Stamina; plan expertise includes talents.
- Docs: `docs/STATS.md` (conversions, caps, API calls), `docs/research/stat-weights.md`; skills `forever-stats` and `stat-weights`.

## 2.4.0 (2026-12-10)
- Stat weights page (`/blw weights`): edit any goal's weights, Export a string to share, Import a Leon's Academy or stat weights addon string, Reset to default.
- New Custom goal for your own or imported weights, with a plate-only switch.
- Rankings (top picks, tooltip ranks) are worked out in game from the weights in force, so an edit re-ranks everything.
- Fix: Dungeon, Holy and Shockadin valued health per 5 where they meant mana per 5.

## 2.3.0 (2026-12-10)
- New stat sheet (Sheet.lua) with tabs: Overview, Defense, Offense, Healing, Gear, Talents, and a "Show as" role (Auto, Tank, Melee, Caster, Healer) that picks the headline tiles.
- Overview: what each attribute gives you, what +10 of each gets you, and your plan against what you wear.
- Defense: armor reduction, Defense skill and crit-immune bars, resistances and what a boss's spells lose to them, and where a level 60 enemy's and a raid boss's swings land.
- Offense: paper DPS, swing, weapon skill, hit, expertise and crit caps, and where your swings go against a boss.
- Healing: mana and regen, and each heal you know: cast, mana, size, per second, per mana, casts from full.
- Gear: item level, durability, what your items add up to, your weakest pieces, and the accuracy check.
- Item comparison: two-handers are compared with both hands, and losing your shield costs its block chance and block value.
- New file: restart the game (not just /reload) after updating.

## 2.2.0 (2026-12-10)
- Goals rebuilt: EHP, Threat, Aggressive Threat, Dungeon (tank guide style), plus Holy (healer), Retribution and Shockadin (previews), and Avoidance in the addon.
- Web planner: "Maintain Defense" picker (goal decides, 440, 435, off); EHP aims for 188 spell power.
- Themes: every class colour plus Light's Hope, Forsaken, Blackrock, Naxxramas, Scarlet Crusade and Undermine.
- Addon title is now Leon's Academy.

## 2.1.0
- Defense read through Forever's UnitDefenseSkill (was always 300). Armor reduction from the game's own rule.
- Avoidance replaces Holy damage on the Defense page.

## 2.0.0
- Live stat sheet rebuilt on game numbers; docked beside the character screen.
- Item tooltips compare with what you wear (replaces another addon's block); divider line before Bulwark's lines.
- Accuracy check (`/blw check`).
- A launcher for data broker displays (UI suite top bars and info bars); plugin and settings pages in an addon suite's window; minimap button collected by minimap skins.

## 1.x
- Window with sidebar, paper doll with the 3D model, suggestions per slot, Defense page, best runs, sync and settings.
- Item icons, farm list, plan import / export with the web planner.
