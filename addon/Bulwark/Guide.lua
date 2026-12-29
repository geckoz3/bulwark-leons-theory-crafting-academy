-- Leon's Academy: the feature guide. Every feature, grouped by page in the sidebar's order, a line or two each.
-- (3.6.0) It opens first after an update, then What's new follows it, unless you tick its "Don't show again" (saved
-- account-wide in BulwarkCheckDB.guideNever; What's new has its own, newsNever). /lab guide, the Feature guide button on
-- What's new and the one in Settings open it any time.
-- The text lives here, in NS.GUIDE: a pull request that adds or changes a feature updates its entry.
local _, NS = ...
NS = NS or {}

-- {area, note, {{name, what it does}, ...}}
NS.GUIDE = {
  {"The window", "Open it with /lab, the minimap button, Ctrl+C or the button under your character screen.", {
    {"Sidebar", "Four groups: My Character, Simulate, Bulwark and Tools. The list scrolls inside its card. Settings is the cog by Reload UI."},
    {"Search", "Find any item, page, goal, dungeon or boss. Enter jumps there; Shift-click links an item in chat."},
    {"Theme", "A dropdown of all 20 themes: the nine classes, then 11 places, each with its colour and picture. The mouse wheel steps through them. Reload to apply."},
    {"Art", "Under the theme: the picture behind the window, from your client's loading screens for that theme. Rest the mouse on one for a large copy; a pick shows at once."},
    {"Look (3.0)", "Rounded slate cards in your theme's colour, and the Inter font. Your theme's loading screen sits behind the window; Settings > Look sets how strongly it shows."},
    {"Edges", "Settings > Look: Rounded or Square corners for the whole window, its cards, buttons and lists. Applies after a reload."},
    {"Reload UI", "One click reloads the interface. It reads Reload to apply after a theme change."},
    {"Comment and Report issue", "Under the close button. Each shows a web address to copy with Ctrl+C: Comment for the CurseForge page, Report issue for the GitHub page where bugs and ideas go."},
    {"Version", "The version you're running, left of Comment, the same number as the AddOns list and CurseForge."},
    {"Move it", "Drag the header. /lab reset puts it back in the middle."},
    {"Guide and What's new", "After an update this guide opens first, then What's new. Each has its own Don't show again box. /lab guide and /lab news open them."},
    {"Sets", "All seven set checklists in one place: Tiered, Pre-Raid .5, Dungeon, Raid, PvP, Crafted and World."},
  }},
  {"Character", "Your gear, your plan and the best items for your goal.", {
    {"Equipped and Theory", "Equipped shows what you wear, with Sim off. Theory turns Sim on: green you own it, gold you still need it."},
    {"Profile", "Plan for you or any saved profile. New keeps your theory; Manage opens Profiles."},
    {"Auto gear set", "Put on a gear set and its spec and weights follow, at login and on every swap."},
    {"GS (gear sets)", "Your Equipment Manager sets. Click to view, Shift-click to wear, right-click to link it to a spec or delete it."},
    {"Bank pieces", "Set pieces in your bank stay in the set. Hover a set to see where each piece is."},
    {"Sim", "The Sim button beside the art dropdown. Best fills every slot with your goal's top item."},
    {"Custom sims", "Change a slot while simming and it's kept as a custom sim. Rename it to keep it for good."},
    {"Class, Spec, Weights", "Weights is the goal that ranks your gear, with a button for each of your spec's goals. Right-click one to make it the spec's preferred weights: the spec starts on them."},
    {"Role(Spec)", "Tick Auto for the tree with the most points, or pick one. Custom Spec holds your saved specs."},
    {"Top 15 and BiS list", "Top 15: the 15 best for a slot or every slot, the same ranks Gear Hunter uses. BiS list: your goal's best for each slot."},
    {"Slots", "Click a slot for what you wear, what you planned and its Top 15, with drop sources. Click again for all."},
    {"Stat strip", "Your goal's five key stats under your model. With Sim on, the gain or loss under each."},
    {"Enchants", "Your plan carries the best enchant for your goal by itself. Pick a slot to plan another; Back to best undoes it."},
    {"Equip theory", "Puts your plan on from your bags, out of combat. /lab equip too."},
  }},
  {"Profiles", "Profiles, saved characters and custom sims in one list. /lab profiles", {
    {"Each profile", "Sim, Copy, Rename, Export or Delete (click twice). Yours first, then other classes."},
    {"Custom sims", "By spec, below your profiles. Unnamed ones get reused; rename one to keep it."},
    {"New and Import", "+ New profile keeps your theory. Import takes text from someone's Export."},
  }},
  {"Sim", "Sim any class, yours included. /lab classes", {
    {"Class rows", "Sim any class from its row. Save keeps it as a character under its class."},
  }},
  {"Enchanting", "Your enchants against the best for your goal. /lab enchants", {
    {"On you and Planned", "On you shows what you have. Planned shows your plan, on you or still to get."},
    {"Marks", "On you: green best, gold a better one fits, red none. Planned: green on you, gold to get, red nothing planned."},
    {"A slot", "Click one for every enchant that fits it, best first, with stats and source. Click another to keep it instead of the best."},
    {"Every slot", "No slot picked: each slot's enchant now and planned, and what's left to get, by source."},
    {"Always the best", "Planned always shows your goal's best enchant on every slot, and follows when your goal or gear changes. No button to press."},
    {"Back to best", "Shows once you've set a slot by hand: every slot goes back to the best. Your gear stays as it is."},
  }},
  {"Librams and Arcanums", "Under Enchanting: the head and legs arcanums and how to make them. /lab arcanums", {
    {"Dire Maul arcanums", "Rapidity, Focus, Protection and Binding: what each gives, its worth for your goal, the libram and the turn-in. Click one to see it on Enchanting."},
    {"Where it all comes from", "Which Dire Maul wing drops each libram, and where to farm the soulbound reagent."},
    {"Lesser arcanums", "Mathredis Firestar's five cheaper ones in the Burning Steppes, with their materials."},
    {"Glove enchants", "The two enchanter formulas that use the same reagents."},
    {"Your materials", "How many of each material you have, bags and bank, green once you have enough."},
    {"Getting started", "The Elven Legends quest that opens Lorekeeper Lydros, and why Zanza's Savage Guard can't be had yet."},
  }},
  {"Professions", "Every profession and recipe, and what you know. Under Bulwark in the sidebar. /lab professions", {
    {"Overview", "Each profession with your skill, rank, recipes known and favorites. Click one to open it."},
    {"Profession list", "Crafting, secondary and gathering on the left, with your skill beside each one you have."},
    {"All recipes", "Every recipe by skill: what it makes, where to learn it, reagents (green when you have enough), and whether you can learn it now or what it still needs."},
    {"Search and Show", "Search recipes, reagents and sources. Show cycles all, can learn now, known and not known."},
    {"Sort", "Skill low to high, skill high to low, or name. Right-click Show or Sort to go back one."},
    {"Favorites", "Star a recipe, or right-click its row, to keep it in Favorites. Shift-click links it in chat."},
    {"Learning from the game", "Many recipes you know show at once from your spellbook. Open a profession window to read the rest, with colours."},
    {"Skill-Up Helper", "The cheapest route to 75, 150, 225, 300 or your cap: which recipe, how many crafts, what to buy."},
    {"Skill-Up choices", "Pick which patterns count and whether your bags and bank do; the route leans toward what you have. Recalculate plans again with them."},
    {"Buy or craft", "Bolts, bars and other materials your professions make show both prices and what the cheaper saves. The route uses the cheaper; Craft it or Buy it switches."},
    {"Skill-Up costs", "Totals for the auction house, vendors, patterns, training and resale, plus each step's cost. Each reagent counts at the cheaper of vendor and auction house."},
    {"Skill-Up buffer", "Extra crafts for misses plans enough crafts and materials for a run of misses 9 times in 10. Each step shows the expected count too."},
    {"Skill-Up leave out", "x or right-click on a route step leaves its recipe out; + in the Left out list brings it back. The route stays until you press Recalculate."},
    {"Skill-Up shopping list", "What the route still needs to buy. With Leon's Loot Goblin, To list sends it to Loot Goblin's Shopping lists; without it, Search searches the auction house."},
    {"Skill-Up guide", "Open guide walks the route: what to buy, materials left and steps that tick off. Craft all stops at the step's end. /lab skillup, or a key in Key Bindings."},
    {"Skill-Up tools", "Steps show the rod, hammer or spanner they need. A missing rod gets a one-craft step first; a tool you can buy is in Materials."},
    {"Skill-Up can't learn yet", "Recipes you can't learn or craft yet stay out of the route; hover one for why. Include anyway lets them back in."},
    {"Guide", "On Herbalism, Mining, Skinning, Fishing and Cooking: where to go at each skill, when to train and who trains you. Your step is marked."},
    {"Guide buttons", "Faction shows the other side's places. On Fishing and Cooking, a second guide levels both together."},
    {"Lockpicking", "Under Gathering: where rogues find locks for each skill."},
    {"Profit", "Every craft's cost, sale price and profit, best first. Sort by profit or margin."},
    {"Merchant's Favor", "Your Favor, camp standing and crates, with Overview, Recipes and Calculator buttons beside the search."},
    {"Favor Overview", "Recipe counts by profession, how to earn Favor, what each crate rank pays and your camp. Click a name to mark it on the map."},
    {"Favor Recipes", "Every Favor recipe by slot with cost, skill and standing. Filter by slot or hide known. Opening the vendor adds the game's prices."},
    {"Favor Calculator", "The cheapest crates for the Favor you want and a shopping list, using your bags and bank first. Click the list to search the auction house."},
    {"Trainers", "Each rank, what it needs and where to train it. Visit a trainer once and its prices show here."},
    {"Recipe prices", "Hover a recipe for its cost to craft, each reagent's price and where it comes from, sale price, profit and what it needs beyond the skill."},
  }},
  {"Talents", "Your specs, listed under Talents in the sidebar.", {
    {"Sim mode", "A header in the sub-menu over the specs you sim, your saved specs and New spec."},
    {"Primary and Secondary", "Read from the game. A green dot marks the active one. Save a copy to edit it."},
    {"Saved specs", "Plan on paper: click a talent for a rank, right-click to take one off. The game's rules hold."},
    {"New spec", "A blank spec with the gear you wear. Rename, Copy, Clear and Delete sit above the trees."},
    {"Export", "The spec's talents as text."},
  }},
  {"Stat weights", "The weights behind every goal. Built-in ones are locked; make your own to change.", {
    {"Locked weights", "Built-in goals show their weights but don't take edits. Copy one, or make New weights, to change it."},
    {"New weights", "An empty set of your own, named by you. It ranks like the goal on screen and shows on the Weights row."},
    {"Edit", "Change any weight in your own sets. Hit and expertise stop counting at the cap (Drop weights at caps)."},
    {"Share", "Export a weights string, or Import one: on a built-in goal it becomes a new set of yours."},
    {"Relics", "Librams, idols and totems rank by their effect: simmed by WoWSims Forever, healers' from the text."},
    {"Your copies", "Copy any goal to make your own, listed right after it and marked (yours). Rename or delete them."},
    {"Goal list", "Your spec's goals first, then every class under a heading you click. Your own sets show the moment you make them, marked (yours). Your pick is marked."},
    {"Restore all to defaults", "Puts your sets back where they started and both switches on. It asks twice; your sets stay."},
    {"Forever gear", "The community's hand-built level 60 weights, for every spec. Pick it on the Weights row."},
  }},
  {"Gear Hunter", "What to farm and where, by priority.", {
    {"Best dungeon", "The dungeon or wing with the most of what you need per clear, by Wowhead drop chances."},
    {"Top 10", "The ten items most worth farming across every dungeon, with boss and drop chance."},
    {"Priority", "High: your plan and your goal's BiS. Medium: its ranks #1 to #8. Low: the rest, Hunt and other specs."},
    {"Goal picks", "The button says on or off. On: your goal's BiS and its ranks #1 to #15 count. Off: your plan, Hunt and other specs only."},
    {"By dungeon", "Best first, the top 5 each. + more shows the rest, Dungeon opens its loot."},
    {"Owned items", "Gear you wear, carry in your bags or bank, or have had before leaves every list and count by itself."},
    {"Vendors", "Vendor gear your goal wants gets a group per vendor, with what it costs. Vendor opens it on the Vendors page."},
  }},
  {"Item database", "Every item Leon's Academy knows, searchable.", {
    {"Search", "Part of a name, or where it comes from: a dungeon, a vendor, Crafting."},
    {"Filters", "Slot, Source and Usable by me. Clear filters resets them."},
    {"Sort", "By your goal's score, item level or name."},
    {"Sim", "Puts the item in your theory. Hover a row for its tooltip."},
  }},
  {"Dungeons", "Every dungeon and raid: levels, zone, bosses and loot, quests and keys.", {
    {"List", "By level band, raids last: levels, zone, NEW for WoW: Forever's own, your key, quests done of the total, and what Gear Hunter would hunt there."},
    {"Search", "A dungeon's name, its zone or a boss."},
    {"Dungeon", "Click one: its bosses numbered, with level and Elite or Rare, then other drops. < and > step through the list."},
    {"Loot", "A boss's drops with drop chance, marked Have, Plan or upgrade. Usable by me hides what you can't use."},
    {"Quests", "Its quests for Alliance or Horde, marked Completed, Ready to turn in, In log, Chain or Available. Click one for where it starts and ends, its chain and rewards."},
    {"Key", "The key or attunement a dungeon needs, if any: whether you have it, what it opens and how to get it."},
    {"Map", "Opens the world map on the dungeon's zone."},
    {"Hunt", "Adds an item to Gear Hunter, which ranks what's worth farming."},
  }},
  {"Tiered sets", "Your class's Tier 0 and Tier 0.5 sets, as a checklist.", {
    {"Checklist", "Every piece and where it drops. Pieces you own tick themselves."},
    {"Upgraded pieces", "A Tier 0 piece ticks itself when you own its Tier 0.5 upgrade."},
  }},
  {"Pre-Raid .5", "Tier 0 to Tier 0.5, in four parts.", {
    {"Steps", "Each part's quests in order. They tick themselves as you finish them."},
    {"Shopping lists", "What each part needs from the auction house, with prices when you've scanned. Click to search."},
    {"Clear and sync", "Clears your hand ticks and reads your quests, bags, bank, gear and gold again."},
  }},
  {"Dungeon sets", "Every other level 50 to 60 dungeon set.", {
    {"Checklist", "The same checklist as Tiered sets."},
  }},
  {"Raid sets", "Tier sets and other raid sets, by class. /lab raidsets", {
    {"Checklist", "The same checklist. Crafted raid pieces (Justice) live on Crafted sets."},
  }},
  {"PvP sets", "Your faction's PvP sets, by quality. A button shows the other side's. /lab pvp", {
    {"Checklist", "Pieces, sources, prices and set bonuses. Owned pieces tick themselves."},
  }},
  {"Crafted sets", "Every crafted set, by profession. /lab crafted", {
    {"Checklist", "Pieces, who makes them, prices and set bonuses."},
  }},
  {"World sets", "Sets from world drops, quests, vendors and reputation. /lab world", {
    {"Checklist", "The same checklist, outside dungeons and raids."},
  }},
  {"Raids", "Hyjal Summit, The Barrow Deeps and Onyxia's Lair.", {
    {"How to get in", "Where each raid is and what opens it: level 60, the Brooch of the Wardens or Onyxia's attunement."},
    {"Bosses and loot", "Every boss by wing with loot from raid logs, marked Have and Plan. Hunt adds it to Gear Hunter."},
    {"The Watchers", "How to earn The Barrow Deeps reputation, and the sixteen rings it sells."},
    {"Not confirmed yet", "What no source has settled, kept apart. Sources lists where each fact came from."},
  }},
  {"Vendors", "Gear you buy: Booty Bay, the PvP quartermasters and the battleground supply officers. /lab vendors", {
    {"Booty Bay", "Pix Xizzix sells level 60 belts, cloaks, rings, trinkets and relics for Tarnished Undermine Reals, from dungeon bosses and his weekly quest."},
    {"PvP quartermasters", "Your faction's Premier gear: the blue set for Honor and Marks of Honor, the Seals that make each piece epic (rank 8 to 13), weapons (rank 14), cloaks and necklaces."},
    {"Battleground supply", "Each battleground's reputation vendor, with the standing each item needs."},
    {"Items", "Each item's price, marked BiS, its rank in your goal, Plan or Have. Hunt adds it to Gear Hunter. Usable by me hides what you can't use."},
    {"Mark on map", "Puts a pin on the vendor. Horde side or Alliance side shows the other faction's vendors."},
    {"Gear Hunter and tooltips", "Vendor gear your goal wants shows in Gear Hunter with its price, and an item's tooltip says who sells it."},
  }},
  {"WoWSims data", "The raw sim numbers and the math behind each goal.", {
    {"Per goal", "Each stat's raw sim value, how its weight is worked out, and whether the shipped goal matches."},
    {"Raw runs", "By class and spec, with every setting, so you can sim it yourself."},
  }},
  {"Gold", "Every character's gold, where it came from and where it went. /lab gold", {
    {"This session", "Earned, spent, net and gold per hour since you logged in."},
    {"Earned and spent", "Today, yesterday, 7 and 30 days and All time, for this character or all. Only coin that entered or left your bags. Click one for its sources."},
    {"Sources", "Loot, quests, vendors, repairs, auction house, mail, trainers, flights and trades. Auction house sales count when their money comes in the mail."},
    {"Characters tab", "Your characters by realm, richest first. Forget removes a deleted one (click twice)."},
    {"History tab", "Your last 50 gold tracker sessions: where, how long, total, cash, loot and gold an hour. Clear history (click twice)."},
    {"Gold tracker", "Alt+Shift+G or /lab gt: cash (your coin and coin shares), your own loot estimated, gold an hour, XP and best loot. Same count as the dungeon tracker."},
    {"Tracker window", "Hover the total for your last sessions; right-click the window for the Gold page. Shift-click a best loot item to link it."},
    {"Loot prices", "Loot counts at its auction price where it has one, soulbound items, Poor items and the rest at a vendor. It's an estimate: not sold yet."},
    {"Leon's Loot Goblin", "With Leon's Loot Goblin on, every auction price here is its Goblin value, and its tooltip lines show instead of ours. Without it, your last auction scan."},
    {"Start", "The clock starts at your group's first kill or your first loot, or press Start (/lab gt start). Pause, new session (click twice), lock and fold."},
    {"Tracker controls", "Click Loot, estimated for vendor or auction prices. /lab gt alert 2 for loot worth 2g."},
    {"Keys", "Alt+Shift+G gold tracker, Alt+Shift+D dungeon tracker. Change them in Key Bindings, under Leon's Academy. /lab keys"},
  }},
  {"Dungeon runs", "Every dungeon and raid run: time, bosses, gold and loot. /lab history", {
    {"Tracker window", "Bosses in kill order, ticked when down, marked for plan, BiS and upgrades. Hover one for every drop; click to target, shift-click for its loot. Alt+Shift+D shows it."},
    {"Boss portraits", "Bosses show their own face, from the dungeon journal or learned when you target or hover one."},
    {"Tracker buttons", "Header buttons show every boss or the next few, lock it, or hide it (/lab tracker). Ctrl-click a boss links its best item; right-click lists its loot."},
    {"Run gold and time", "Gold is your cash and coin shares plus your own loot estimated, as in the gold tracker. Hover it for your five best items. The clock starts at the first kill."},
    {"Runs", "Come back within an hour and the run goes on. A reset, another instance or End run ends it."},
    {"By dungeon", "Runs, best time and average time of full runs."},
    {"Every run", "Newest first. Click one for its kills, times and your loot. Clear history (click twice)."},
  }},
  {"Settings", "How your numbers are worked out and what shows. The cog by Reload UI.", {
    {"Numbers", "Boss level 62 or 63, for every number against a boss."},
    {"Show", "Tooltip lines, item comparison, the Defense panel, minimap button, character screen stats, Ctrl+C, short stat lines."},
    {"Items", "Rank greens, raid loot and PvP gear (all off by default). Future rewards stay out of rankings. Set upgrade arrows, upgrade % and item learning here."},
    {"Look", "Your theme (reload to apply), the picture behind the window, and how strongly the art shows: Off, Soft, Medium or Strong."},
    {"Guide and What's new", "Opens this guide, and turns this guide or What's new back on after updates."},
  }},
  {"Stat sheet", "Every number, live from the game. With Sim or Theory on, it shows your plan. STATS tab, /lab stats or your character screen.", {
    {"Your theory", "Gear, planned enchants and the spec's talents all count. Gains in green, losses in red."},
    {"Show as", "Tank, DPS or Healer shows the six stats that role leans on most, picked by your goal's weights. DPS picks melee, ranged or caster for you."},
    {"Overview", "Your attributes and what each gives, what +10 of each gets you, and now versus your plan (hidden while Sim is on)."},
    {"Defense", "Armor, Defense and crit immune, avoidance, resistances, a boss's attack table and uncrushable."},
    {"Offense", "Attack power, hit, expertise and crit caps, where your swings land, and ranged hit."},
    {"Healing", "Mana and regen, and every heal you know: cast time, mana, heal per second and per mana."},
    {"Gear", "Item level, durability, your stat totals, your weakest pieces and an accuracy check."},
    {"Talents", "Procs and what they add, and every talent you have at your rank."},
  }},
  {"Everywhere else", "Outside the window.", {
    {"Item tooltips", "BiS places down to 15th and your goals' ranks down to #15, then UPGRADE or DOWNGRADE: what it adds to your gear for your goal, then your other specs."},
    {"Short stat lines", "Off by default. On, an item's long Equip: lines read short: +22 Healing, +12 Spell Damage and Healing, +1% Dodge."},
    {"Rings and trinkets", "Compared against both of yours, in two columns."},
    {"Upgrade marks", "A gold star on planned items and a green arrow on upgrades: bags, loot rolls, quest rewards."},
    {"Learned from the game", "Hotfixed items score as the game has them; items missing from the data are added."},
    {"Ctrl+C", "Opens or closes Leon's Academy on the page you last had open, unless Ctrl+C is bound to something else."},
    {"Character screen", "Leon's Academy stats in your character screen, and a button under it that opens the window."},
    {"Defense panel", "Your Defense and boss crit chance on screen. /lab mini."},
    {"Self-check", "/lab selftest checks the addon in game and saves the results."},
    {"Commands", "/lab help lists every command."},
  }},
}

local G = {}
NS.guide = G
local W, H = 620, 540

-- the newest version (What's new's), so the guide shows once after each update
local function version() return Bulwark_Data and Bulwark_Data.news and Bulwark_Data.news.version end
local function store()
  if type(BulwarkCheckDB) ~= "table" then BulwarkCheckDB = {} end
  return BulwarkCheckDB
end

function G.build()
  if G.frame then return G.frame end
  local K = NS.kit
  local C = K and K.C or {bg = {0.07, 0.04, 0.07}, text = {1, 1, 1}, mute = {0.7, 0.7, 0.7}, line = {0.96, 0.55, 0.73}, card2 = {0.12, 0.08, 0.11}, gold = {1, 0.82, 0}}
  local FONT, TITLE = (K and K.FONT) or STANDARD_TEXT_FONT, (K and K.TITLEFONT) or STANDARD_TEXT_FONT
  local f = CreateFrame("Frame", "LeonsAcademyGuide", UIParent)
  f:SetSize(W, H); f:SetPoint("CENTER", 0, 30); f:SetFrameStrata("DIALOG"); f:EnableMouse(true); f:SetMovable(true)
  f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  if UISpecialFrames then table.insert(UISpecialFrames, "LeonsAcademyGuide") end
  local bg = f:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(C.bg[1], C.bg[2], C.bg[3], 0.97)
  if K then K.border(f, C.line, 0.7) end
  local function fs(parent, size, col, font)
    local t = parent:CreateFontString(nil, "OVERLAY"); t:SetFont(font or FONT, size, "")
    t:SetTextColor(col[1], col[2], col[3]); t:SetJustifyH("LEFT")
    return t
  end
  f.title = fs(f, 22, C.text, TITLE); f.title:SetPoint("TOPLEFT", 18, -14); f.title:SetText("Leon's Academy feature guide")
  f.sub = fs(f, 11, C.mute); f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 1, -4)
  f.sub:SetText("Every feature, page by page. It opens first after an update; /lab guide opens it any time.")
  local sc, body
  if K then sc, body = K.scroller(f, W - 36, H - 126)
  else sc = CreateFrame("ScrollFrame", nil, f); sc:SetSize(W - 36, H - 126); body = CreateFrame("Frame", nil, sc); body:SetSize(W - 46, 1); sc:SetScrollChild(body) end
  sc:SetPoint("TOPLEFT", 18, -66)
  f.sc, f.body = sc, body
  -- one header and one block of entries per area
  local gold = C.gold or {1, 0.82, 0}
  local hex = string.format("|cff%02x%02x%02x", math.floor(C.line[1] * 255), math.floor(C.line[2] * 255), math.floor(C.line[3] * 255))
  local y = 0
  f.heads, f.blocks = {}, {}
  for _, area in ipairs(NS.GUIDE) do
    local h = fs(body, 15, gold, TITLE); h:SetPoint("TOPLEFT", 0, -y); h:SetText(area[1])
    local ln = body:CreateTexture(nil, "ARTWORK"); ln:SetColorTexture(gold[1], gold[2], gold[3], 0.35); ln:SetHeight(1)
    ln:SetPoint("TOPLEFT", 0, -y - 20); ln:SetWidth(W - 56)
    local n = fs(body, 10, C.mute); n:SetPoint("TOPLEFT", 0, -y - 25); n:SetWidth(W - 60); n:SetWordWrap(true); n:SetText(area[2] or "")
    local nh = (n.GetStringHeight and n:GetStringHeight()) or 12
    y = y + 25 + math.max(12, nh) + 6
    local lines = {}
    for _, e in ipairs(area[3]) do table.insert(lines, hex .. e[1] .. "|r  " .. e[2]) end
    local t = fs(body, 12, C.text); t:SetPoint("TOPLEFT", 6, -y); t:SetWidth(W - 66); t:SetWordWrap(true); t:SetSpacing(3)
    t:SetText(table.concat(lines, "\n"))
    local th = (t.GetStringHeight and t:GetStringHeight()) or (#lines * 34)
    y = y + math.max(#lines * 16, th) + 16
    table.insert(f.heads, h); table.insert(f.blocks, t)
  end
  body:SetHeight(math.max(1, y))
  if sc.SetContentHeight then sc:SetContentHeight(y) end
  -- (3.6.0) Don't show again: it stops opening by itself after updates (account-wide); What's new has its own
  local cb = CreateFrame("Button", nil, f)
  cb:SetSize(260, 22); cb:SetPoint("BOTTOMLEFT", 18, 16)
  cb.box = CreateFrame("Frame", nil, cb); cb.box:SetSize(16, 16); cb.box:SetPoint("LEFT")
  local cbg = cb.box:CreateTexture(nil, "BACKGROUND"); cbg:SetAllPoints(); cbg:SetColorTexture((C.card2 or C.bg)[1], (C.card2 or C.bg)[2], (C.card2 or C.bg)[3], 1)
  if K then K.border(cb.box, C.line, 0.6) end
  cb.fill = cb.box:CreateTexture(nil, "ARTWORK"); cb.fill:SetColorTexture(C.line[1], C.line[2], C.line[3], 1)
  cb.fill:SetPoint("TOPLEFT", 3, -3); cb.fill:SetPoint("BOTTOMRIGHT", -3, 3)
  cb.t = fs(cb, 12, C.text); cb.t:SetPoint("LEFT", 24, 0); cb.t:SetText("Don't show again")
  cb.Update = function() cb.fill:SetShown(store().guideNever and true or false) end
  cb:SetScript("OnClick", function() G.setNever(not store().guideNever) end)
  f.never = cb
  local ok = K and K.button(f, "Close", 110, 26, true) or CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  if not K then ok:SetSize(110, 26); ok:SetText("Close") end
  ok:SetPoint("BOTTOMRIGHT", -16, 14)
  ok:SetScript("OnClick", function() f:Hide() end)
  f.ok = ok
  -- (3.6.0) What's new from here, the way What's new has a button for the guide
  local nw = K and K.button(f, "What's new", 110, 26) or CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  if not K then nw:SetSize(110, 26); nw:SetText("What's new") end
  nw:SetPoint("RIGHT", ok, "LEFT", -8, 0)
  nw:SetScript("OnClick", function() f.thenNews = nil; f:Hide(); if NS.extras and NS.extras.showNews then NS.extras.showNews(true) end end)
  f.newsBtn = nw
  -- after an update What's new follows the guide (unless its own Don't show again is ticked)
  f:SetScript("OnHide", function()
    local v = version(); if v then store().guideSeen = v end
    if f.thenNews then f.thenNews = nil; if NS.extras and NS.extras.showNews then NS.extras.showNews(false) end end
  end)
  f:Hide()
  G.frame = f
  return f
end

-- show it; without force, only once per update and never after its "Don't show again"
function G.show(force)
  if not force then
    local d = store()
    if d.guideNever or (version() and d.guideSeen == version()) then return false end
  end
  local f = G.build()
  f.never.Update()
  if f.sc.Top then f.sc:Top() end
  f:Show()
  return true
end
function G.toggle() local f = G.build(); if f:IsShown() then f:Hide() else G.show(true) end end
function G.setNever(v)
  store().guideNever = v and true or nil
  if G.frame then G.frame.never.Update() end
  if NS.ui and NS.ui.guideSetting then NS.ui.guideSetting() end
end
function G.never() return store().guideNever and true or false end

-- (3.6.0) after an update: the guide first, then What's new when it closes. Each window has its own Don't show again;
-- with the guide's ticked, What's new opens straight away (unless its own is ticked too)
function G.afterUpdate()
  if G.show(false) then
    G.frame.thenNews = true
    return "guide first"
  end
  local X = NS.extras
  return (X and X.showNews and X.showNews(false)) and "news" or "skipped"
end
