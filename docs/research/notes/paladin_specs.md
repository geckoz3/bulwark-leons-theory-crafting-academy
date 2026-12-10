> **Read with `../stat-weights.md`.** These are the raw research notes from 2026-12-10, kept as written. Corrections
> since then are in the corrections log there. Numbers quoted from other projects stay under their own terms (see
> `../README.md`).

> **Known error in these notes:** they say WoWSims Forever ships no Paladin weights and that Retribution and Holy have
> no sim page. Wrong: all three Paladin specs have sim pages, and Retribution ships two weight sets (Unsealed Wrath,
> Holy Shock). Checked in WoWSims' code on 2026-12-10.

# WoW: Forever Paladin stat weights and priorities (level 60, pre-raid and raid), as of 2026-12-10

Scope: WoW: Forever (client 1.60.x, patch 1.60.1). The specs covered are Protection, Retribution, Shockadin and Holy. Unless a note says otherwise, every number below was read straight from the named source. Wowhead Forever: searches turned up no Forever-specific Paladin stat guide, only Classic and retail pages, so it is not used. Licences: the guide sites (method.gg, icy-veins, mobalytics, warcrafttavern, timesaver.gg, conquestcapped) are proprietary site content, and none of them shows an open licence.

## 1. What numeric weights does each source give per Paladin spec?

### Takeaway
Two independent numeric weight sets exist for Paladins: Geared Forever 1.4 (via OneForAll's GearWeights.lua) and timesaver.gg's Upgrade Finder weights, dated 2026-12-01. Their Protection crit, haste, hit and Str values agree closely, but they differ by 2-5x on avoidance, expertise, block and Int. WoWSims Forever ships no EP weights for any Paladin spec. I found no published Paladin weights from Pawn Forever or SimGear Forever.

### Cited Findings

**Geared Forever 1.4 (by fistedwaffles05 / "Nathan", CurseForge project 1741641, GPL-3.0), as carried unchanged in OneForAll's Data/GearWeights.lua**
- Provenance: OneForAll's "gear planner 'Value'" weights have been "taken unchanged from Geared Forever 1.4" since OneForAll 6.2.13. OneForAll's tool evaluates Geared Forever's per-level stat weight model at its own level points and writes the result in OneForAll's format. The licence notice reads "Copyright (C) 2026 Nathan", GPL-3.0. — local file /mnt/user-data/uploads/AddOns/OneForAll/THIRD_PARTY_LICENSES.txt (lines 97-105)
- Units, from the file header: "Weights for ratings are per 1 % (GEAR_RATING = rating per 1 %), defense per skill point, the rest per point"; "raid = level 60"; "spdmh = weapon speed: % of the weapon DPS value per second above the kind's normalized speed". Key `holy` = Holy spell damage (ITEM_MOD_HOLY_DAMAGE). Key `heal` = healing power. Key `dpsmelee` = melee weapon DPS. — /mnt/user-data/uploads/AddOns/OneForAll/Data/GearWeights.lua lines 2-8, 35-36
- PALADIN raid (level 60) weights, exactly as written (lines 117-119):
  - **Holy**: `{armor=0.003,crit=8.4,dpsmelee=0,dpsoh=0,haste=4,heal=1,int=0.95,mp5=0.5,sp=1,spi=0.52,sta=0.1}`. The implied reference is heal = sp = 1. Crit and haste are per 1%.
  - **Protection**: `{agi=0.5868,ap=0.175,armor=0.077,block=3.92,bv=0.4,crit=10.78,def=0.947,dodge=5.6,dpsmelee=2,dpsoh=0,exp=2.5,haste=6.3,hit=17,holy=0.9,int=0.55,parry=5.04,sp=0.9,sta=1.5,str=0.35}`. Stamina is the largest per-point stat (1.5), and SP is 0.9. Hit, crit, haste, exp, block, dodge and parry are per 1%. Def is per skill point.
  - **Retribution**: `{agi=1.9,ap=1,armor=0.01,crit=37.8,dpsmelee=14.7,dpsoh=0,exp=12,haste=34,hit=67,holy=1.7,int=1.3,sp=1.7,spdmh=5,sta=0.3,str=2.2}`. The reference is AP = 1. Hit 67 is per 1%.
  — GearWeights.lua lines 117-119
- Geared Forever has no separate "Shockadin" profile. OneForAll has one profile per talent tree: Holy, Protection, Retribution. — GearWeights.lua line 5 and lines 116-120
- The level curves show cap-sensitive stats are deliberately muted below 50. For example, Protection at level 10 has hit=0.6894 and crit=0.2592, against hit=17 and crit=10.78 from level 50 on. Retribution reaches its full 60 values (hit=67, crit=37.8, haste=34) at the level-50 keyframe. Protection Def rises from 0.339 at level 10 to 0.9226 at 58 and 0.947 at 60. — GearWeights.lua lines 131-147
- For comparison in the same file, Warrior Protection raid has sta=1.5, def=0.8473, dodge=5.6, parry=5.04, block=3.36, hit=13.8 and exp=4.6. Paladin Protection is the same template, with higher hit (17) and crit (10.78) plus SP/Holy (0.9) and Int (0.55) added. — GearWeights.lua line 74 vs 118
- Earlier provenance: OneForAll 6.2.6-6.2.12 used SimGear Forever 0.13.13 (Frostmil, CurseForge project 1754471). Its class weight data is GPL-3.0 and its core addon is MIT. Those versions also applied OneForAll's own overrides, including "Protection Paladin Block Value". — THIRD_PARTY_LICENSES.txt lines 107-117
- I could not reach the CurseForge page for Geared Forever: the fetch returned a client error. Its stated objective and method (sim-derived or hand-tuned) are therefore not confirmed from the primary page. — [CurseForge Geared Forever](https://www.curseforge.com/wow/addons/geared-forever)

**timesaver.gg Upgrade Finder weights ("rounded display of Upgrade Finder weights dated 2026-12-01"); author Sam Okonkwo, reviewed by Feeldrummer; updated 5 Dec 2026; "verified after hotfixes" 8-9 Dec 2026, patch 1.60.1**
- **Protection** (Spell Power = 1): melee hit up to 8% = 21 per 1%; Dodge 15 per 1%; Parry 15 per 1%; Crit 12 per 1%; Block chance 8 per 1%; Weapon DPS 3 per point; Stamina 2; Defense 1.5; Spell Power 1; Agility 0.50; Strength 0.40; Healing 0.30; Block Value 0.30; Intellect 0.10; Armor 0.05. The page also gives the "value of 1%" in SP: Expertise before 6.5% = 15; Spell hit from 8% to 17% = 9; Expertise from 6.5% to 14% = 7.5; Haste = 7. The guide says these weights "blend threat and survival". — [timesaver.gg Prot Paladin stats](https://timesaver.gg/guides/wow-forever/paladin/protection/stats)
- **Retribution** (Attack Power = 1): 1% melee hit up to the 8% cap = 47; 1% crit = 27; 1 weapon DPS = 14; Strength 2; Spell Power 1.5; Agility 1.3; Intellect 1.1; AP 1; Stamina 0.25; Armor 0.01. "Expertise, Haste and weapon skill have no weights." — [timesaver.gg Ret stats](https://timesaver.gg/guides/wow-forever/paladin/retribution/stats)
- **Holy** (Healing = 1): 1% crit = 8; Healing 1; Spell Power 1; MP5 1; 1 wand DPS 1; Intellect 0.60; Spirit 0.30; Stamina 0.25; Armor 0.002. "Haste is unscored." — [timesaver.gg Holy stats](https://timesaver.gg/guides/wow-forever/paladin/holy/stats)
- **Shockadin**: the build page has no stat list, no weights and no spell power target. — [timesaver.gg Shockadin build](https://timesaver.gg/guides/wow-forever/paladin/builds/shockadin)

**WoWSims Forever (local clone /tmp/wsf, commit 32522a2, 2026-12-10 "Merge pull request #1497 from wowsims/db/hotfix-1209"; MIT licence, "Copyright (c) 2022 wowsims team")**
- Protection Paladin is the only Paladin spec UI: ui/specs/paladin/ contains only `protection/`. Retribution and Holy exist as sim code and tests (sim/paladin/retribution, sim/paladin/holy) but have no UI or presets. — /tmp/wsf/ui/specs/paladin, /tmp/wsf/sim/paladin
- The Protection UI ships **empty EP weights**: `epWeights: new Stats()` in defaults and `presets: { epWeights: [] }`. The EP reference stat is **Strength** (`epReferenceStat: Stat.StatStrength`). The EP stats it computes on demand are Stamina, HP5, Strength, Spell Damage, Holy Damage, Agility, AP, Hit, Haste, Crit, ArPen, Expertise, Defense, Block, Block Value, Dodge, Parry, Armor, Bonus Armor, plus MH DPS and ranged hit%. — /tmp/wsf/ui/specs/paladin/protection/spec.ts lines 23-47, 95-96, 126
- One soft cap is modelled: Reduced Crit Taken at **5.6%**, with post-cap EP = 0. This is the crit-immunity point vs level-63 bosses, equivalent to Defense 440. — spec.ts softCapBreakpoints (lines ~89-94)
- Presets ship gear sets ("Balanced" BiS: "Below the defense cap, sturdy, with high damage and threat"; "Offensive" BiS: "Built for damage and threat at the cost of more damage taken") but no weights. — /tmp/wsf/ui/specs/paladin/protection/presets.ts
- The sim test result files (TestProtection/TestRetribution/TestHolyPaladin.results) contain no stat-weight entries. — grep of /tmp/wsf/sim/paladin/*/*.results

**Pawn Forever / "Pawn Companion (Forever Weights)" (MoonLife10, CurseForge project 1792442, v1.4.2, updated Dec 9 2026, MIT)**
- Its spec weights "come from GearQuest Forever by Henrik8210, converted to Pawn's units, with Expertise added". It lists Shockadin among its scales. The CurseForge page shows no Paladin numbers, and the GitHub README says they live in `PawnForever/Weights.lua`, which I did not retrieve. — [CurseForge Pawn Companion](https://www.curseforge.com/projects/1792442); [GitHub pawn-forever](https://github.com/turlockmike/pawn-forever)

### Inferences
- Converting Geared Forever Protection to SP = 1 (divide by 0.9) and comparing with timesaver (SP = 1):

  | Stat | GF Prot / SP | timesaver Prot |
  |---|---|---|
  | hit (per 1%) | 18.9 | 21 |
  | crit (per 1%) | 12.0 | 12 |
  | haste (per 1%) | 7.0 | 7 |
  | expertise (per 1%) | 2.8 | 15 (below 6.5%) / 7.5 (6.5-14%) |
  | dodge / parry (per 1%) | 6.2 / 5.6 | 15 / 15 |
  | block (per 1%) | 4.4 | 8 |
  | stamina | 1.67 | 2 |
  | defense | 1.05 | 1.5 |
  | agility | 0.65 | 0.5 |
  | strength | 0.39 | 0.4 |
  | int | 0.61 | 0.1 |
  | block value | 0.44 | 0.3 |
  | armor | 0.086 | 0.05 |
  | weapon DPS | 2.2 | 3 |

  The offensive stats nearly coincide, which suggests a shared or similar threat model. Timesaver values avoidance, block, expertise and Defense much more highly, so it leans further toward survival. Geared Forever values Int about 6x higher.
- Retribution (AP = 1): GF has hit 67 vs timesaver 47, crit 37.8 vs 27, Str 2.2 vs 2, SP 1.7 vs 1.5, Agi 1.9 vs 1.3, Int 1.3 vs 1.1, weapon DPS 14.7 vs 14. GF also scores expertise (12 per 1%) and haste (34 per 1%), which timesaver leaves unscored. Overall, GF rates hit and crit about 40% higher.
- Holy (heal = 1): GF has crit 8.4 vs timesaver 8, Int 0.95 vs 0.60, Spirit 0.52 vs 0.30, mp5 0.5 vs 1, Stamina 0.1 vs 0.25, haste 4 vs unscored.

### Gaps
- No source gives numeric Shockadin weights. Geared Forever/OneForAll has no Shockadin profile, and timesaver and conquestcapped give none. Pawn Forever claims a Shockadin scale, but I did not retrieve the values.
- No source gives separate numeric "threat" and "survival" Protection weight sets. Timesaver says its single set blends them, and WSF can compute EP but ships none.
- The SimGear Forever Paladin weights file (SimGearForever_Paladin/data/weights/PALADIN.lua) and the GearQuest Forever weights were not accessible.
- I found no Forever "spell power target 188" anywhere.

## 2. What stat priority orders do the major guides give?

### Takeaway
Protection guides agree on Defense to 440 and Stamina first, then hit (8%), expertise (6.5%) and spell power as the threat stats. Retribution guides agree on hit 8% > expertise 6.5% > spell power/strength. Timesaver is the outlier, ranking crit and haste above weapon DPS and Str. Holy guides agree on Healing > Int > Crit, then mp5 and Spirit. Most guides are labelled provisional or "Work in Progress" and were written before level 60 was fully tested.

### Cited Findings

**Protection**
- method.gg (Jurdi; updated 1 Dec 2026; patch 1.60.1): "Defense > Stamina > Hit > Expertise > Spell Power > Block Chance > Crit Chance > Block". The numbered list is: crit immunity via 440 Defense, Stamina, 8% hit, Expertise, Spell Power, Block Chance, Crit, Block Value. The guide calls it "an early assumption" and says that if crush immunity is unobtainable, block chance drops. It has no separate threat or survival lists, but it does tag some items as "Threat" or "Survivability". — [method.gg Prot BiS & Stats](https://www.method.gg/wow-forever/class-guides/protection-paladin/bis-gear-and-stats)
- icy-veins (Mytholxgy; Oct 26 2026, "Guide added", beta-era): "Stamina, Defense (to 440), Spell Power, Intellect, Strength". — [Icy Veins Prot stat priority](https://www.icy-veins.com/wow-forever/protection-paladin-tank-pve-stat-priority)
- timesaver.gg (updated 5 Dec 2026, verified 8 Dec, 1.60.1) gives three lists. Balanced: "Stamina > Spell Power > Hit 8% > Defense 440 > Armor". Defensive: "Stamina > Defense to 440 > Armor > Agility". Offensive: "Spell Power > Hit 8% > Expertise 6.5% > Crit". In the full balanced list, Parry, Dodge, Crit, Spell hit, Expertise (hard cap), Haste, Strength and Intellect are near the bottom. — [timesaver.gg Prot](https://timesaver.gg/guides/wow-forever/paladin/protection/stats)
- conquestcapped (Kir; updated 06 Dec 2026, with a 06 Dec "Righteous Fury change" entry). Raid: Defense > Stamina > Hit > Expertise > Spell power > Armor & block chance > Dodge & parry > Crit, Strength & Intellect. In dungeons (level-62 bosses), Spell power moves ahead of Hit. — [ConquestCapped Prot stat priority](https://conquestcapped.com/guides/wow-forever/wow-forever-protection-paladin-stat-priority/)
- warcrafttavern (Passion; undated) has no ranked list: "We're waiting to see level 60 to figure out exact stat priorities". It calls Spell Power the "primary damaging stat" and Seal of Fury the "go-to Seal". — [Warcraft Tavern Prot guide](https://www.warcrafttavern.com/forever/guides/protection-paladin/)
- mobalytics (Sep 16 2026, beta-launch guide): Stamina first, then Strength/Agility, then Intellect, with Spirit least. It gives no caps or weights. This is outdated beta-era advice. — [Mobalytics Prot guide](https://mobalytics.gg/wow-forever/classes/protection-paladin-guide)

**Retribution**
- method.gg (Jurdi; 9 Nov 2026; 1.60.1; "Work in Progress"): "Hit > Expertise > Spell Power > Strength/Attack Power > Intellect > Crit Chance". — [method.gg Ret BiS & Stats](https://www.method.gg/wow-forever/class-guides/retribution-paladin/bis-gear-and-stats)
- icy-veins (Meyra; Oct 26 2026; beta-based) gives two builds. Twist of Light: "Weapon Damage / Hit Chance (8%) / Expertise (6.5%) / Spell Power / Strength". Holy Shock build: "Weapon Dps / Hit Chance (8%) / Spell Power / Critical Strike / Expertise (6.5%)". — [Icy Veins Ret stat priority](https://www.icy-veins.com/wow-forever/retribution-paladin-melee-dps-pve-stat-priority)
- timesaver.gg (5 Dec 2026, 1.60.1): "Hit 8% > Expertise 6.5% > Crit > Haste > Weapon DPS > Strength". The full table runs Hit, Expertise, Crit, Haste, Weapon skill, Weapon DPS, Strength, Spell damage, Agility, Intellect, AP, Stamina. — [timesaver.gg Ret](https://timesaver.gg/guides/wow-forever/paladin/retribution/stats)
- conquestcapped (Kir; updated 01 Dec 2026): Hit (8%) > Expertise (6.5%) > Spell power > Strength/AP > Intellect > Crit > Agility. The author says the AP, Agi and Int ratios "follow Classic formulas" and are unconfirmed. — [ConquestCapped Ret stat priority](https://conquestcapped.com/guides/wow-forever/wow-forever-retribution-paladin-stat-priority/)

**Shockadin**
- conquestcapped (Sibop; "Updated 08 Dec 2026"). PvE: "1. Hit up to the cap, 2. Spell damage, 3. Intellect, 4. Strength, 5. Crit, 6. Agility". PvP: Stamina, Spell damage, Intellect, Hit to 5%, Crit, Strength. In level-60 sims, spell damage, Strength and Int sit "within 10 to 20 DPS" of each other. It advises: "Aim for a mana pool of about 3,500 before stacking spell damage over Intellect." It gives no spell power target. — [ConquestCapped Shockadin stat priority](https://conquestcapped.com/guides/wow-forever/shockadin-paladin-stat-priority/)
- The icy-veins Ret page has a "Holy Shock build" list (above). The timesaver Shockadin page has no stat list. — [Icy Veins Ret](https://www.icy-veins.com/wow-forever/retribution-paladin-melee-dps-pve-stat-priority); [timesaver Shockadin](https://timesaver.gg/guides/wow-forever/paladin/builds/shockadin)

**Holy**
- method.gg (Joki; 30 Nov 2026; 1.60.1): "Healing Power > Intellect > Crit Chance > MP5 > Spirit > Haste". — [method.gg Holy BiS & Stats](https://www.method.gg/wow-forever/class-guides/holy-paladin/bis-gear-and-stats)
- timesaver.gg (5 Dec, verified 9 Dec 2026): "Healing power > Intellect > Crit > Spirit". — [timesaver.gg Holy](https://timesaver.gg/guides/wow-forever/paladin/holy/stats)
- conquestcapped (Kir; updated 01 Dec 2026): Healing Power > Intellect > Crit > mp5 > Spirit > Haste > Stamina. In long raid fights, Int and mp5 move up, and if you run out of mana, put mp5 above crit. — [ConquestCapped Holy stat priority](https://conquestcapped.com/guides/wow-forever/wow-forever-holy-paladin-stat-priority/)
- icy-veins (Mytholxgy; updated Nov 27 2026, "Stat prio updated"): Healing Power, Intellect, Critical Strike, Spirit, MP5. The page does not explicitly call this a ranking. — [Icy Veins Holy stat priority](https://www.icy-veins.com/wow-forever/holy-paladin-healer-pve-stat-priority)

**Caps cited across sources**
- Melee hit 8% vs level-63 bosses. Spell hit 17% vs bosses; by level difference, 60/61/62/63 = 4/6/11/17%, while melee is 5/5.5/6/8%. Expertise soft cap 6.5% removes dodge and the hard cap of 14% removes parry. — [method.gg Ret](https://www.method.gg/wow-forever/class-guides/retribution-paladin/bis-gear-and-stats); [timesaver Ret](https://timesaver.gg/guides/wow-forever/paladin/retribution/stats)
- Defense 440 gives crit immunity vs raid bosses, and 435 is enough vs level-62 dungeon bosses. Base Defense is 300 and Anticipation 5/5 adds 20, "so gear must supply 120". Crush immunity comes at 102.4% total of miss+dodge+parry+block, which the guide advises not building toward. — [ConquestCapped Prot](https://conquestcapped.com/guides/wow-forever/wow-forever-protection-paladin-stat-priority/). Icy-veins gives 102.34%. — [Icy Veins Prot](https://www.icy-veins.com/wow-forever/protection-paladin-tank-pve-stat-priority)
- Divine Precision 2/2 gives 8% Holy spell hit. — [ConquestCapped Shockadin](https://conquestcapped.com/guides/wow-forever/shockadin-paladin-stat-priority/). Precision 3/3 gives 3% melee hit, so gear needs 5% (4% for Dwarves). — [ConquestCapped Ret](https://conquestcapped.com/guides/wow-forever/wow-forever-retribution-paladin-stat-priority/)

### Inferences
- For Protection, Defense-to-440 and Stamina are consensus. Hit and Expertise are the threat stats, with Spell Power alongside. Avoidance and block chance are secondary, and timesaver's numeric weights rate them more highly than its own text list does.
- Icy-veins and mobalytics both pre-date launch, so their lists (for example Int and Str in Prot) are weaker evidence than the late-Nov/Dec guides.

### Gaps
- I found no Wowhead Forever Paladin stat-priority guide, and no lootguard page was found or fetched. The mobalytics Ret, Holy and Shockadin pages were not fetched.

## 3. How do Forever-specific mechanics change Paladin weights?

### Takeaway
Several Forever changes move Paladin weights. The Dec 4/7 tuning raised Righteous Fury to +80% threat. Spell power works through Holy Strike, Seal of Fury and the Judgements. Hit and crit are unified across melee and spells. Strength gives 2 AP. Champion of the Light converts up to 60% of Int into spell damage, which raises Int for Ret/Shockadin. Seal of Fury's absorb and Improved Righteous Fury/Iron Creed add survival that scales with damage dealt.

### Cited Findings
- **Righteous Fury.** Blizzard's class tuning, applied in two batches on Dec 4 and Dec 7, raised the threat bonus to 80% from 33%. — [Warcraft Tavern class tuning Dec 4 & 7](https://warcrafttavern.com/forever/news/hunter-nerfs-rogue-buffs-wow-forever-class-tuning-for-december-4-7). WSF's current code describes it as "Increases all threat generated by 80%, and all threat generated by your Holy attacks by an additional 90%." — /tmp/wsf/sim/paladin/righteous_fury.go lines 8-12. ConquestCapped's Prot page lists RF as 80%, 90% and 33% in different places, which looks like a mix of the generic bonus, the Holy bonus and the pre-hotfix value. — [ConquestCapped Prot](https://conquestcapped.com/guides/wow-forever/wow-forever-protection-paladin-stat-priority/)
- **Seal of Fury and Holy Shield.** The same tuning cut Seal of Fury, Judgement of Fury and Holy Shield damage by about 18%. Seal of Fury now converts 100% of its damage into an absorb, up from 50%. — [Warcraft Tavern class tuning](https://warcrafttavern.com/forever/news/hunter-nerfs-rogue-buffs-wow-forever-class-tuning-for-december-4-7). The WSF tooltip reads: "causing melee attacks to deal an additional 29 Holy damage. While a shield is equipped, each attack also grants an absorb shield equal to 100% of the Holy damage dealt." The Judgement deals 126-137 Holy damage and taunts for 3 sec. — /tmp/wsf/sim/paladin/seal_of_fury.go lines 10-18. The Judgement of Seal of Fury coefficient is 35.2% (42.9% before the Dec 7 tuning), and Holy Shield is 6.5% per block (8% before). — [ConquestCapped Prot](https://conquestcapped.com/guides/wow-forever/wow-forever-protection-paladin-stat-priority/)
- **Improved Righteous Fury.** It now reduces damage taken by 4/8/12% while active, up from 3/6/9%. — [Warcraft Tavern class tuning](https://warcrafttavern.com/forever/news/hunter-nerfs-rogue-buffs-wow-forever-class-tuning-for-december-4-7); WSF talents_protection.go line 117
- **Holy Strike.** "An instant strike that causes 50% weapon damage plus an additional 97 to 121 as Holy damage". In WSF, the paladin's own spell power goes through the weapon percent. — /tmp/wsf/sim/paladin/holy_strike.go lines 10-19. Its SP coefficient is 42.9%. — [method.gg Ret](https://www.method.gg/wow-forever/class-guides/retribution-paladin/bis-gear-and-stats); [ConquestCapped Prot](https://conquestcapped.com/guides/wow-forever/wow-forever-protection-paladin-stat-priority/)
- **Iron Creed.** It increases Holy Strike threat by 10/20/30%, and while RF is active, Holy Strike also reduces damage taken by 2/4/6% for 6 sec. — /tmp/wsf/sim/paladin/talents_protection.go lines 264-265
- **Shieldsworn.** It reduces Holy Strike's cooldown by 4 sec, and Holy Strike now strikes with the shield. This triggers Holy Shield and Shield Specialization without consuming charges, and lets you block spells for 6 sec. — talents_protection.go lines 301-304
- **Redoubt.** Melee attacks against you have a 10% chance to raise block chance by 6/12/18/24/30% for 10 sec or 5 blocks. WSF notes that in its test EV-0022 it "rolls on attacks taken", despite the tooltip saying "damaging". — talents_protection.go lines 61-95. **Shield Specialization**: blocks have a 50/100% chance to restore 4% max mana. — talents_protection.go line ~135
- **Champion of the Light (Retribution).** "Increases your spell damage by up to 12/24/36/48/60% of your Intellect, and reduces the cast time of your Hammer of Wrath by 0.2-1.0 sec." — /tmp/wsf/sim/paladin/talents_retribution.go lines 310-311; [ConquestCapped Shockadin](https://conquestcapped.com/guides/wow-forever/shockadin-paladin-stat-priority/); [Icy Veins Ret](https://www.icy-veins.com/wow-forever/retribution-paladin-melee-dps-pve-stat-priority)
- **Unified hit and crit; 1 Str = 2 AP.** "Hit Chance and Crit Chance are unified across Melee, Spell, and Ranged unless a specific item says otherwise." Judgement currently benefits from melee hit, not spell hit. 1 Str = 2 AP. — [method.gg Ret](https://www.method.gg/wow-forever/class-guides/retribution-paladin/bis-gear-and-stats). WSF code applies `AddStatDependency(stats.Strength, stats.AttackPower, 2)`. — /tmp/wsf/sim/paladin/paladin.go line 129
- **Holy and Oath of Light.** Holy Shock base healing was raised 20%, and Oath of Light benefits went up by about 50%. — [Warcraft Tavern class tuning](https://warcrafttavern.com/forever/news/hunter-nerfs-rogue-buffs-wow-forever-class-tuning-for-december-4-7)
- **Divine Intellect** is a Protection tier-1 talent in Forever: +2/4/6/8/10% Int. — talents_protection.go line 43
- **Stamina.** Stamina gives 15 health per point above the first 20, versus 10 before the 1 December hotfix. — [timesaver Holy](https://timesaver.gg/guides/wow-forever/paladin/holy/stats); also 15 in [ConquestCapped Prot](https://conquestcapped.com/guides/wow-forever/wow-forever-protection-paladin-stat-priority/). The older pages still say 10. — [Icy Veins Prot](https://www.icy-veins.com/wow-forever/protection-paladin-tank-pve-stat-priority); [method.gg Ret](https://www.method.gg/wow-forever/class-guides/retribution-paladin/bis-gear-and-stats)

### Inferences
- RF going from 33% to 80% multiplies all threat by about 1.35 (1.80/1.33). This makes threat easier to hold, so survival stats (Stamina, Defense) should gain value relative to threat stats in the Protection weights. Geared Forever 1.4 and timesaver's 2026-12-01 weights both pre-date the Dec 4/7 tuning, so neither reflects it.
- Seal of Fury now gives a 100% absorb but about 18% less damage. Both hit and spell power now feed Protection's survival as well as its threat, which supports keeping hit and SP high in a "survival" Protection set.
- Champion of the Light at 5/5 makes 1 Int ≈ 0.6 SP. With Holy at 1.7 per point, this partly explains GF Ret Int = 1.3 (AP = 1).
- Since Stamina went from 10 to 15 HP on Dec 1, weight sets built before then (Geared Forever 1.4 is undated here, and the beta-era guides) probably undervalue Stamina.

### Gaps
- I could not verify a Holy Strike tuning change or Iron Creed tuning from the hotfix sources, and the Warcraft Tavern article does not split which changes landed Dec 4 vs Dec 7.
- The Blizzard Dec 7 hotfix forum posts were not fetched directly; I relied on Warcraft Tavern's summary.

## 4. Do sources disagree, and why?

### Takeaway
Yes. The two numeric sets (Geared Forever 1.4 vs timesaver 2026-12-01) agree on Protection offence but differ widely on avoidance, block, expertise and Int. They also differ by about 40% on Ret hit and crit. The text guides disagree on smaller points: the Int-per-crit ratio, Stamina's HP value, and where crit and weapon DPS sit for Ret. Dates and objectives explain most of this.

### Cited Findings
- **Int per 1% spell crit.** Method.gg gives 60 Int for both Ret and Prot. — [method.gg Ret](https://www.method.gg/wow-forever/class-guides/retribution-paladin/bis-gear-and-stats); [method.gg Prot](https://www.method.gg/wow-forever/class-guides/protection-paladin/bis-gear-and-stats). Icy-veins and conquestcapped give about 54. — [Icy Veins Prot](https://www.icy-veins.com/wow-forever/protection-paladin-tank-pve-stat-priority); [ConquestCapped Ret](https://conquestcapped.com/guides/wow-forever/wow-forever-retribution-paladin-stat-priority/)
- **Ret crit.** Timesaver ranks crit 3rd, ahead of weapon DPS and Str (27 AP per 1%). — [timesaver Ret](https://timesaver.gg/guides/wow-forever/paladin/retribution/stats). Method.gg ranks crit last. — [method.gg Ret](https://www.method.gg/wow-forever/class-guides/retribution-paladin/bis-gear-and-stats). Icy-veins puts weapon damage first. — [Icy Veins Ret](https://www.icy-veins.com/wow-forever/retribution-paladin-melee-dps-pve-stat-priority)
- **Prot SP vs Defense ordering.** Timesaver's balanced list puts Spell Power above Defense 440. — [timesaver Prot](https://timesaver.gg/guides/wow-forever/paladin/protection/stats). Method.gg and conquestcapped put Defense first. — [method.gg Prot](https://www.method.gg/wow-forever/class-guides/protection-paladin/bis-gear-and-stats); [ConquestCapped Prot](https://conquestcapped.com/guides/wow-forever/wow-forever-protection-paladin-stat-priority/)
- **Stated objectives.** Timesaver Prot weights "blend threat and survival". — [timesaver Prot](https://timesaver.gg/guides/wow-forever/paladin/protection/stats). WSF Protection models threat, damage and incoming-damage settings (tank assignment, incoming HPS, absorb fraction, burst window), but publishes no EP. — /tmp/wsf/ui/specs/paladin/protection/spec.ts lines ~104-117. ConquestCapped says "survival first, then threat". — [ConquestCapped Prot](https://conquestcapped.com/guides/wow-forever/wow-forever-protection-paladin-stat-priority/)
- **Provisional status.** Method.gg calls its Prot and Ret lists early assumptions or work in progress. Warcraft Tavern Prot is "waiting to see level 60". ConquestCapped notes that its formulas follow Classic and are untested in game. — [method.gg Prot](https://www.method.gg/wow-forever/class-guides/protection-paladin/bis-gear-and-stats); [Warcraft Tavern Prot](https://www.warcrafttavern.com/forever/guides/protection-paladin/); [ConquestCapped Holy](https://conquestcapped.com/guides/wow-forever/wow-forever-holy-paladin-stat-priority/)

### Inferences
- The main causes of disagreement:
  1. **Patch date.** The Oct beta guides pre-date the 1 Dec Stamina change and the Dec 4/7 RF, Seal of Fury and Improved RF tuning.
  2. **Objective.** Timesaver blends threat and survival, while ConquestCapped and method.gg put survival first.
  3. **Method.** Geared Forever and timesaver are model-derived numeric weights from different authors. The guide lists are hand-ordered, and some explicitly assume Classic formulas.
  4. **Build.** Twist of Light vs Holy Shock Ret, and Shockadin vs Ret, change how much crit and spell damage are worth.
- For a planner, Geared Forever 1.4 is the only GPL-licensed numeric set covering all three trees with level curves. Timesaver is a useful cross-check (proprietary), especially for avoidance and block weights, where it is 2-3x higher.

### Gaps
- Neither numeric source documents the gear context it assumes (pre-raid or a raid set). How Geared Forever's weights were derived remains unconfirmed because the CurseForge page could not be fetched.
