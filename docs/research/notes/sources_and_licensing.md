> **Read with `../stat-weights.md`.** These are the raw research notes from 2026-12-10, kept as written. Corrections
> since then are in the corrections log there. Numbers quoted from other projects stay under their own terms (see
> `../README.md`).

# WoW: Forever stat-weight sources: methods, disagreements, licences (as of 2026-12-10)

Local sources inspected:
- OneForAll addon: `/mnt/user-data/uploads/AddOns/OneForAll/THIRD_PARTY_LICENSES.txt`, `Data/GearWeights.lua` (header), `LICENSE.txt`.
- WoWSims Forever: `/tmp/wsf`. Shallow clone at commit `32522a2`, dated 2026-12-10 01:06 +0100: "[DB] Dec 9 hotfix: pet swings -17%, tier 1 4-piece stats, Shadow 5-piece". Many files are only in git objects, so they were read with `git show HEAD:<path>`.
- Bulwark repo: `/home/claude/bulwark-leons-theory-crafting-academy` (`THIRD_PARTY.md`, `LICENSE`).

CurseForge pages for Geared Forever and SimGear Forever were read through `curseforge.com/projects/<id>`. The `/wow/addons/<slug>` URL failed, and api.cfwidget.com is blocked by the proxy. Neither addon's Lua source was available locally, so their internals are described only from their pages and from OneForAll's notes.

## Q1. Geared Forever (fistedwaffles05, CurseForge 1741641, GPL-3.0): how it computes weights per level and per spec; sim or hand-tuned

### Takeaway
Geared Forever's weights are a hand-built analytic model (a Lua `Core.lua` with per-level, per-class/spec weights). The author says they were checked against written guides and follow the majority view where guides disagree. Nothing indicates simulation. It is GPL-3.0, was updated to 1.4 on 2026-12-09, and is the source OneForAll currently embeds.

### Cited Findings
- Geared Forever is a WoW Forever addon by fistedwaffles05. It recommends gear per class, spec and level range and shows where each item comes from. Licence: GPLv3. Latest main file: v1.4, Dec 9 2026. About 71.2K downloads. — [CurseForge project 1741641](https://www.curseforge.com/projects/1741641)
- Method, in the author's words: "Stat weights for every class and spec checked against Icy Veins, Warcraft Tavern, Mobalytics and Wowhead". Where guides disagree, "it goes with what most of them say". — [CurseForge project 1741641](https://www.curseforge.com/projects/1741641)
- Leveling and level-60 rankings are blended between levels 50 and 60. Rating conversions are flat values (e.g. 14 crit rating per 1%). Spell power uses Forever's new coefficients. Hit caps and talent hit are set per spec. Racial bonuses and talents are counted. The page says it was built for Forever, not adapted from Classic. — [CurseForge project 1741641](https://www.curseforge.com/projects/1741641)
- The page states no objective function (DPS, threat or survival). — [CurseForge project 1741641](https://www.curseforge.com/projects/1741641) (absence noted by fetch)
- Recent data updates: item data for hotfixes "most recently November 17", source data Nov 20, raid loot (Onyxia, Hyjal Summit, Barrow Deeps) planned for Dec 9. — [CurseForge project 1741641](https://www.curseforge.com/projects/1741641)
- OneForAll's description of the model: "its stat weight model (Core.lua, the per level weights of every class and spec) is evaluated at OneForAll's level points by tools/gear-weights/gearedforever.lua". This means the model is a function of level per spec, not a fixed table. — `OneForAll/THIRD_PARTY_LICENSES.txt` (local)
- OneForAll's file header: "Geared Forever's leveling values count in full up to 50 and fade into the 60 ones". Profiles: raid = level 60, curve = below 60 as {level, weights} keyframes, linear between them. — `OneForAll/Data/GearWeights.lua` lines 1–7 (local)

### Inferences
- The weights reflect a guide consensus, encoded as rules: stat priorities from guides, converted to numbers with flat rating conversions and per-spec caps. They are not derivatives measured from a sim. They cannot react to a player's actual gear (for example, being past the hit or expertise cap) unless the model encodes caps explicitly.
- Guide-consensus weights lag patches and hotfixes until the guides update and then the author updates. No page states whether v1.4 (Dec 9) folds in the Dec 7 paladin hotfix.

### Gaps
- Geared Forever's `Core.lua` was not available, so the exact functional form (piecewise linear by level? cap handling?) is not confirmed.
- No accuracy evidence (comparison with sims or logs) was found.
- No public GitHub repo was found.

## Q2. SimGear Forever: what it is, how it derived weights, licence

### Takeaway
SimGear Forever (Frostmil, CurseForge 1754471) is a gear advisor. Its page says level-60 weights come from simulations ("thousands of fights for each spec") on the MythicSim engine, crediting wowsims. Weights below 60 are hand-tuned ("curated"). Its code is MIT, but its class weight data and item data are GPL-3.0-or-later (derived from cMaNGOS classic-db).

### Cited Findings
- Gear advisor that scores items and lists the top five upgrades per slot. Author/owner: Frostmil. Latest file SimGearForever-0.19.3 (Dec 8 2026, game version 1.60.1). — [CurseForge project 1754471](https://www.curseforge.com/projects/1754471)
- Weights "come from simulations run with the MythicSim engine on current Forever talents", "simulating thousands of fights for each spec". Credits wowsims, ElliotWood/Forever and MythicSim. Below 60: "hand-tuned leveling weights below 60", labelled "curated". — [CurseForge project 1754471](https://www.curseforge.com/projects/1754471)
- Healer scores show no percentage "until healing can be simmed accurately". Procs and on-use effects are marked "at least". Users can paste a Pawn string or edit any weight, and the Weights tab shows where each value came from. — [CurseForge project 1754471](https://www.curseforge.com/projects/1754471)
- Licence: the CurseForge details panel says GPLv3, while the description says code is MIT and class/item data is GPL-3.0-or-later. — [CurseForge project 1754471](https://www.curseforge.com/projects/1754471)
- SimGear's own licence text, as copied by OneForAll: "This MIT license covers SimGear Forever's own code: addon/SimGearForever/, pipeline/ and tests/. It does NOT cover the generated item data, which is derived from cMaNGOS classic-db (GPL-3.0) and is licensed GPL-3.0-or-later: data/items/, and the class data addons addon/SimGearForever_<Class>/". — `OneForAll/THIRD_PARTY_LICENSES.txt` (local)
- Structure of SimGear's weight data (per OneForAll): `SimGearForever_<Class>/data/weights/<CLASS>.lua` with "level brackets, survival layer, weapon speed lines". SimGear uses a bracket choice, a "fading survival layer" and weapon speed measured against normalized speed. — `OneForAll/THIRD_PARTY_LICENSES.txt` (local). The CurseForge page itself does not describe a survival layer.

### Inferences
- SimGear is the only third-party addon that claims sim-derived weights, and only at level 60. Its leveling weights are hand-tuned like Geared Forever's.
- The "survival layer" means its tank weights blend an output term and a survival term, so its tank numbers will not match a pure-threat or pure-EHP source.
- Even though SimGear's code is MIT, its weight files are GPL data.

### Gaps
- Which encounter, gear set and objective MythicSim ran per spec is not published on the page. "MythicSim" and "ElliotWood/Forever" were not investigated further.
- The 0.13.13 version (which OneForAll used) versus 0.19.3 differences are unknown.

## Q3. OneForAll: what its THIRD_PARTY_LICENSES says about converting the numbers

### Takeaway
OneForAll has used three weight sources in turn: Sharpie's Gear Judge (MIT, up to 6.2.5), SimGear Forever (GPL data, 6.2.6–6.2.12), and Geared Forever (GPL-3.0, since 6.2.13). It converts the numbers with a generator script and states "Only the resulting numbers are in OneForAll; no code was taken". It still credits Geared Forever, reproduces its copyright line, and ships the GPL text. OneForAll is itself GPL-3.0-or-later, so its own position does not test the MIT-plus-GPL-numbers question.

### Cited Findings
- Geared Forever: "Since 6.2.13 the stat weights of the gear planner ('Value', Data/GearWeights.lua) are taken unchanged from Geared Forever 1.4 (1.3.1 in 6.9.0 - 6.12.0, 1.2 up to 6.8.1) … its stat weight model (Core.lua …) is evaluated at OneForAll's level points by tools/gear-weights/gearedforever.lua and written in OneForAll's format (ratings per 1 %, weapon DPS and speed weights). Only the resulting numbers are in OneForAll; no code was taken. Geared Forever is Copyright (C) 2026 Nathan. Free software under the GNU General Public License version 3". — `OneForAll/THIRD_PARTY_LICENSES.txt` (local)
- SimGear (6.2.6–6.2.12): the weight sets were "adapted by OneForAll - converted to OneForAll's format, blended between the level brackets, and with OneForAll's own changes (tools/gear-weights/overrides.lua: mp5, healers' crit and mp5, hp5, Protection Paladin Block Value, Enhancement Strength)… no code was taken. The class weight data is licensed under the GNU General Public License version 3". — `OneForAll/THIRD_PARTY_LICENSES.txt` (local)
- Sharpie's Gear Judge (Forever Edition, MIT, up to 6.2.5): "the level-60 profiles and leveling curves of every class". Some OneForAll overrides start from Gear Judge's ratios (e.g. "Protection Paladin Block Value 30-50"). "No code was taken." — `OneForAll/THIRD_PARTY_LICENSES.txt` (local)
- OneForAll's own licence: "OneForAll itself is licensed under the GPL-3.0-or-later (see LICENSE.txt)". `LICENSE.txt` is the GPL v3 text. — `OneForAll/THIRD_PARTY_LICENSES.txt`, `OneForAll/LICENSE.txt` (local)
- Data file header: "Stat weights for the gear planner's 'Value', from Geared Forever 1.4 by fistedwaffles05 (GPL-3.0, see THIRD_PARTY_LICENSES.txt). Generated by tools/gear-weights/gearedforever.lua, do not edit by hand." Rating weights are "per 1 %". Defense is per skill point. `spdmh` is "% of the weapon DPS value per second above the kind's normalized speed". — `OneForAll/Data/GearWeights.lua` (local)
- The same file shows OneForAll's general practice of crediting and asking permission even for data, e.g. dungeon map data "used with the author's agreement", including from an "All Rights Reserved" release. — `OneForAll/THIRD_PARTY_LICENSES.txt` (local)

### Inferences
- OneForAll treats GPL numbers as attributable data: it credits them and keeps the GPL text. It does not claim they are free of licence. Because OneForAll is GPL itself, its "only the resulting numbers" wording is attribution practice, not a tested claim that GPL numbers can sit in a non-GPL work.
- OneForAll's own source history shows the churn: three weight sources in about two months, with hand overrides on top (including Prot Paladin Block Value). This shows how unstable third-party weights for Forever are.

### Gaps
- Whether fistedwaffles05 or Frostmil have said anything about reuse of their numbers in non-GPL addons was not found.

## Q4. WoWSims Forever (MIT): computing stat weights/EP, specs, objectives, offline use

### Takeaway
WoWSims Forever has a full stat-weights engine (`sim/core/statweight.go`, `StatWeightsRequest` → `StatWeightsResult`). It works by finite differences: paired Monte-Carlo runs at ±Δ per stat with shared RNG. It returns weights and EP for DPS, HPS, TPS, DTPS, TMI and chance-of-death, with standard deviations, for 20 specs including Protection Paladin. Offline, an addon author can call it through the local web server's `/statWeights` HTTP endpoint or through `statWeights` in the WASM build, which Bulwark already ships. The `wowsimcli` CLI has no stat-weights subcommand. The project ships preset EP weights for some specs but none for Protection Paladin.

### Cited Findings
- Licence: "MIT License, Copyright (c) 2022 wowsims team". The README asks users to "make sure there is a user visible link back to the original project" (a request, not a licence term). — [wowsims/forever](https://github.com/wowsims/forever) (`/tmp/wsf/LICENSE`, `README.md`)
- Specs (`proto/common.proto` enum Spec; `sim/register_all.go`): Balance Druid, Feral Cat Druid, Feral Bear Druid, Restoration Druid, Hunter, Mage, Holy Paladin, Protection Paladin, Retribution Paladin, DPS Priest, Healer Priest, Rogue, Elemental Shaman, Enhancement Shaman, Restoration Shaman, Warlock, DPS Warrior, Protection Warrior. That is 18 specs in the enum, all registered. (Hunter, Mage, Rogue and Warlock are single "spec" entries rather than per talent tree.) — `/tmp/wsf/proto/common.proto`, `/tmp/wsf/sim/register_all.go`
- API (`proto/api.proto`): `StatWeightsRequest{player, raid_buffs, party_buffs, debuffs, encounter, sim_options, tanks, stats_to_weigh, pseudo_stats_to_weigh, ep_reference_stat, hps_reference_stat, target, raid}`. `StatWeightsResult{dps, hps, tps, dtps, tmi, p_death}`, each a `StatWeightValues{weights, weights_stdev, ep_values, ep_values_stdev}`, plus `sample_counts`, `step_below`, `step_above`. A precision target (`StatWeightsTarget.ep_ci` = "the 90% ± of each EP to reach") can target DPS, HPS or TPS. — `/tmp/wsf/proto/api.proto` lines 953–1121
- Method (`sim/core/statweight.go`): the default step is 10 per stat, 100 for armor and armor penetration, and one rating-per-1% step for ratings. "Do half the iterations with a positive, and half with a negative value for better accuracy." Iterations are halved per side "so that RNG lines up perfectly" with the baseline. "UseLabeledRands" is used to reduce variance. Hit, expertise, weapon skill, spell penetration and HP5 are weighed "above baseline only", because "Hit and expertise stop counting at a cap, so a run below the baseline near one measures points the player already has and overstates the next ones". — `git show HEAD:sim/core/statweight.go` (lines 125–300)
- The DTPS reference stat is Armor (`const DTPSReferenceStat = stats.Armor`). — `sim/core/statweight.go`
- Offline entry points: the local web server registers `/statWeights`, `/statWeightsAsync`, `/statWeightRequests` and `/statWeightCompute` handlers (protobuf messages). The WASM build exports `statWeights`, `statWeightsAsync`, `statWeightRequests` and `statWeightCompute`. `wowsimcli` only has `sim` (RaidSimRequest) and SIML subcommands. — `/tmp/wsf/sim/web/main.go` lines 154–233, `/tmp/wsf/sim/wasm/main.go` lines 28–60, `cmd/wowsimcli/cmd/basic_sim.go`
- Protection Paladin spec config: `epStats` covers Stamina, HP5, Strength, Spell Damage, Holy Damage, Agility, AP, Hit, Haste, Crit, ArPen, Expertise, Defense, Block Rating, Block Value, Dodge, Parry, Armor/BonusArmor/ArmorNoMods, plus pseudo-stats MH DPS and ranged hit. `epReferenceStat: Stat.StatStrength`, `enableHealing: true`, a soft-cap breakpoint at 5.6% reduced-crit-taken, and `presets.epWeights: []` (no shipped EP preset). — `/tmp/wsf/ui/specs/paladin/protection/spec.ts`
- Specs with shipped EP presets (count of `makePresetEpWeights`): Balance 1, Feral Bear 2, Feral Cat 2, Hunter 3, Retribution 2, DPS Priest 2, Healer Priest 4, Rogue 4, Elemental 1, Enhancement 1, DPS Warrior 3, Prot Warrior 2. None for Resto Druid, Mage, Holy Paladin, Prot Paladin, Resto Shaman or Warlock. — `/tmp/wsf/ui/specs/*/presets.ts`
- Worked tank-objective example (Prot Warrior presets): weights were "Measured on each Pre-BiS gear set … (TestPreBiSEp): 0.6 x the threat weights (Strength = 1) plus 1.15 x the TMI weights (Stamina = 1)". Hit is valued "past" the 8% cap. "Block rating measures within noise of zero". Sample: Stamina 1.15, Strength 0.62, Expertise 3.55 (Offensive) vs 2.06 (Balanced). — `git show HEAD:ui/specs/warrior/protection/presets.ts`
- Feral Bear EP is documented as a composite score, "DPS + 0.0303848×DTPS reduction + 25.4540×TMI reduction", from "2,048 matched pulls per stat step and race at 7,640 base boss damage and 985 healing per second". — `git show HEAD:ui/specs/druid/feralbear/ep.ts`
- The sim tracks current hotfixes. Righteous Fury is implemented as "Increases all threat generated by 80%", matching the Dec 7 hotfix. The HEAD commit is a Dec 9 hotfix DB update. — `/tmp/wsf/sim/paladin/righteous_fury.go`; [Blizzard forums, Dec 7 hotfixes](https://us.forums.blizzard.com/en/wow/t/2403040/20)
- Bulwark already bundles WoWSims Forever data and "the sim engine (`lib.wasm`, `sim_worker.js` …)" under MIT. — `/home/claude/bulwark-leons-theory-crafting-academy/THIRD_PARTY.md`

### Inferences
- Offline workflow for an addon author:
  1. Build (or download) `wowsimforever` and run it locally, or load `lib.wasm` in Node.
  2. For each spec, level bracket and gear preset, POST a `StatWeightsRequest` (protojson) to `/statWeights`, with player, gear, talents, APL, encounter, `stats_to_weigh`, a reference stat and a precision `target`.
  3. Combine the TPS/DTPS/TMI (and DPS) weight vectors with chosen coefficients, as the Prot Warrior preset does.
  4. Write the resulting numbers and their standard deviations to a generated Lua file. Record the commit hash and the inputs used.
- The outputs are local derivatives for a given gear set and settings. A proper pipeline would run per gear tier (or per level bracket) to capture caps.
- Leveling (below 60) is the weak spot. The sim's encounters, gear presets and APLs target level 60, and level-scaled targets are not obviously supported.

### Gaps
- Whether the sim supports level-below-60 players and level-appropriate targets was not checked.
- No published accuracy study comparing WoWSims EP with in-game logs was found.
- Not verified whether the downloaded `wowsims-forever-lib.wasm.gz` in uploads matches HEAD.

## Q5. Pawn, Ask Mr. Robot-style services and Wowhead stat weights for Forever

### Takeaway
Pawn has a Forever build (2.14.12, Dec 4 2026) and is a scale container rather than a weight source. Its page credits "Ask Mr. Robot and others" generically and says all weights are customizable. Wowhead has a Forever stat-weighting help page with community-improvable presets and no stated method. No Ask Mr. Robot Forever service was found. One mainstream guide notes that "Forever hasn't published the hard calculations per stat".

### Cited Findings
- Pawn on CurseForge lists "2.14.12 (Forever) … Dec 4, 2026". Its scales come from "advice from the experts (Ask Mr. Robot and others)", and "all of Pawn's stat weights are customizable". Licence: "Custom License". — [CurseForge: Pawn](https://www.curseforge.com/wow/addons/pawn)
- Wowhead's Forever stat-weighting help page invites users to "improve our presets", says to "tweak the presets as needed", and gives no methodology, spec list or reuse licence. — [Wowhead Forever: stat weighting](https://www.wowhead.com/forever/help=stat-weighting)
- A Destructoid gear-upgrade guide (Nov 19, updated Nov 21 2026) uses Classic values as a proxy because "Forever hasn't published the hard calculations per stat", and recommends no weight addon. — [Destructoid](https://www.destructoid.com/how-to-tell-if-your-wow-forever-gear-is-an-upgrade/)
- SimGear accepts pasted Pawn strings, so Pawn's format is the common interchange format. — [CurseForge project 1754471](https://www.curseforge.com/projects/1754471)

### Inferences
- Pawn's "Custom License" and Wowhead's unlicensed presets are poor sources to embed. Pawn-string import/export is a useful compatibility feature for a ranking addon.

### Gaps
- Pawn's actual Forever default scales and its licence text were not read.
- No Ask Mr. Robot or Raidbots support for Forever was found. This was not searched exhaustively.

## Q6. Copyrightability of numbers and whether GPL numbers in an MIT addon make it GPL

### Takeaway
The common US position is that individual facts and numbers are not copyrightable (Feist). NYMEX v. ICE treated computed settlement prices as facts, uncopyrightable under the merger and short-phrase doctrines. A selected and arranged compilation can carry thin copyright, and CDN v. Kapes protected judgment-based price estimates as a compilation. The EU's sui generis database right protects investment in a database regardless of originality. The GPL is a copyright licence, so it reaches the numbers only if they are protectable expression, and the FSF says program output is generally not covered. The position "facts aren't covered" is defensible but not certain: a hand-curated table of per-spec, per-level weights is closer to CDN's "estimates" than to NYMEX's prices, and EU database rights may apply. The low-risk options are to generate your own numbers or ask the author for permission.

### Cited Findings
- "In the United States, facts by themselves are not protected by copyright." A database can be protected as a compilation only if its selection or arrangement is creative, and the factual content stays unprotected. — [Emory Libraries: Copyright for Data](https://libraries.emory.edu/research/copyright/copyright-data) (citing Feist v. Rural, 1991)
- EU: databases without originality may get a sui generis right protecting "the time and effort invested in obtaining, verifying, and entering the contents". — [Emory Libraries](https://libraries.emory.edu/research/copyright/copyright-data)
- NYMEX v. ICE, as summarised by the US government's amicus brief: settlement prices are not copyrightable because they are facts ("[a] settlement price is a fact because it is a calculation of a factual value"), they are short phrases, and the merger doctrine applies ("the only way to express the idea of a settlement price stated in numbers"). Judgment in measurement does not make the result less factual. The district court called extending CDN v. Kapes to individual prices "an unsupportable extension of copyright". — [US amicus brief, NYMEX v. ICE (2d Cir. 2007)](https://www.Copyright.Gov/rulings-filings/briefs/new-york-mercantile-exch-inc-v-intercontinentalexchange-inc-497-f-3d-109-2d-cir-2007.pdf)
- FSF GPL FAQ: "The output of a program is not, in general, covered by the copyright on the code of the program", except where the output copies substantial parts of the program itself ("the only way you have a say in the use of the output is if substantial parts of the output are copied"). — [GNU GPL FAQ](https://www.gnu.org/licenses/gpl-faq.en.html)
- FSF on aggregates: separate programs distributed together form an "aggregate". Whether something is one combined work is ultimately for judges. — [GNU GPL FAQ](https://www.gnu.org/licenses/gpl-faq.en.html)
- Practitioner position (OneForAll): "Only the resulting numbers are in OneForAll; no code was taken". OneForAll nevertheless credits Geared Forever, reproduces "Copyright (C) 2026 Nathan", ships the GPL text, and is GPL-3.0-or-later itself. — `OneForAll/THIRD_PARTY_LICENSES.txt` (local)
- SimGear's own licence split shows authors in this scene do assert GPL on generated weight/item data files ("class data addons … licensed GPL-3.0-or-later"). — `OneForAll/THIRD_PARTY_LICENSES.txt` (quoting SimGear's licence)

### Inferences
- Embedding Geared Forever's numbers unchanged in an MIT addon is a legally grey area, not settled practice:
  - Arguments it is fine: the numbers are facts; there is merger; no code is copied; the FSF says output is generally uncovered (though that FAQ concerns program output, not a curated table).
  - Arguments against: the author treats the table as a GPL work; there is a selection/arrangement compilation argument (CDN); the EU database right applies; and author or community expectations matter on CurseForge regardless of law.
- In practice, "the addon becomes GPL" would only follow if the table is copyrightable and the addon is a derivative or combined work. The realistic outcome is a takedown or community dispute, not automatic relicensing. It is not legal certainty either way.
- Using GPL numbers as a reference or validation (comparing your own sim output to them, not shipping them) carries far less risk.

### Gaps
- No case law specific to game stat weights or EP values was found.
- The full Feist, CDN v. Kapes and Second Circuit NYMEX opinions were not read directly. The NYMEX account comes from the US amicus brief describing the district court ruling.
- The authors' own stance on reuse of their numbers is unknown.

## Q7. Why the sources disagree

### Takeaway
They disagree for five reasons:
1. They optimise different objectives: guide-consensus priority, sim DPS, TPS plus survival composites, or bracketed survival layers.
2. They are evaluated at different gear points, and weights are local derivatives that collapse at caps.
3. Some are hand-tuned and some are simulated.
4. They model Forever's new mechanics differently (unified hit/crit, expertise, new spell coefficients, Seal of Fury, Holy Strike).
5. They were frozen at different patch and hotfix states. The Dec 7 2026 hotfix changed prot-paladin threat and absorb mechanics substantially.

### Cited Findings
- Objective differences:
  - WoWSims returns separate DPS, HPS, TPS, DTPS, TMI and p_death weight vectors (`api.proto` StatWeightsResult).
  - The Prot Warrior presets blend "0.6 x the threat weights … plus 1.15 x the TMI weights". — `/tmp/wsf/proto/api.proto`, `ui/specs/warrior/protection/presets.ts`
  - Feral Bear EP is a DPS + DTPS + TMI composite with documented coefficients. — `ui/specs/druid/feralbear/ep.ts`
  - SimGear uses a "fading survival layer". — `OneForAll/THIRD_PARTY_LICENSES.txt`
  - Geared Forever states no objective. — [CurseForge 1741641](https://www.curseforge.com/projects/1741641)
- Local derivatives and caps:
  - WoWSims weighs hit and expertise above the baseline only, because they "stop counting at a cap". Its Prot Warrior presets show hit at 0.04–0.07 "past" the 8% cap.
  - Expertise is 3.55 on the Offensive set vs 2.06 on the Balanced set: same spec, different gear.
  - Prot Paladin has a soft cap at 5.6% reduced-crit-taken with post-cap EP 0. — `/tmp/wsf/sim/core/statweight.go`; `ui/specs/warrior/protection/presets.ts`; `ui/specs/paladin/protection/spec.ts`
  - Wowhead advises not weighting stats you're "already capped on". — [Wowhead Forever stat weighting](https://www.wowhead.com/forever/help=stat-weighting)
- Sim vs hand-tuned:
  - Geared Forever follows the guide majority. — [CurseForge 1741641](https://www.curseforge.com/projects/1741641)
  - SimGear is simulated at 60 and "hand-tuned … below 60". — [CurseForge 1754471](https://www.curseforge.com/projects/1754471)
  - OneForAll layered its own overrides (e.g. Prot Paladin Block Value) on top. — `OneForAll/THIRD_PARTY_LICENSES.txt`
- Forever mechanics:
  - "Spell, melee, and ranged Hit are being combined into one Hit stat, and Crit is getting the same treatment". Bonus healing gives one-third as much bonus damage. Weapon skill stays but items grant less, plus new effects that reduce dodge and parry chance. — [Icy Veins](https://www.icy-veins.com/wow-forever/news/wow-forever-is-completely-reworking-classic-itemization/)
  - Geared Forever uses flat rating conversions and Forever's spell coefficients. — [CurseForge 1741641](https://www.curseforge.com/projects/1741641)
  - WoWSims models Expertise Rating, Holy Strike (e.g. "Shieldsworn: a Holy Strike that lands with a shield deals the shield's damage"), and Seal of Fury. — `/tmp/wsf/sim/paladin/holy_shield.go`, `seals.go`, `item_sets.go`
- Hotfix timing (Dec 7 2026, Paladin):
  - "Righteous Fury bonus to all threat generated increased to 80% (was 33%)."
  - "Damage from Seal of Fury, Judgement of Fury, and Holy Shield reduced by approximately 18%."
  - "Seal of Fury will now convert 100% of the damage it deals into an absorb (was 50%)."
  - Improved Righteous Fury damage reduction is now 4/8/12% (was 3/6/9%).
  - No rating changes. — [Blizzard forums: WoW Forever Hotfixes, Dec 7 2026](https://us.forums.blizzard.com/en/wow/t/2403040/20)
  - WoWSims already has Righteous Fury at 80%. — `/tmp/wsf/sim/paladin/righteous_fury.go`
  - Geared Forever 1.4 is dated Dec 9, and its page lists item data updates only up to Nov 17. — [CurseForge 1741641](https://www.curseforge.com/projects/1741641)

### Inferences
- For a Protection Paladin after Dec 7: a much larger threat multiplier lowers the marginal value of threat stats relative to survival, and Seal of Fury's absorb conversion couples damage stats to survival. Weights frozen before Dec 7 (or taken from guides) will over-weight threat and under-weight how Seal of Fury damage turns into survival. Sim weights regenerated against the current sim reflect these changes automatically.
- Comparing sources is only meaningful after normalising units: OneForAll uses rating per 1%, while WoWSims uses per point with ref = Strength. Some sources weigh "per rating point" and others "per %", which alone produces apparent differences of about 10–20×.

### Gaps
- No side-by-side numeric comparison of Geared Forever vs SimGear vs WoWSims Prot Paladin weights was done. It would require running the sim and having the addons' Lua.
- Whether Geared Forever 1.4 or SimGear 0.19.3 include the Dec 7 paladin changes is unconfirmed.

## Q8. Recommendation for Bulwark (MIT, CurseForge): embed, simulate or read live

### Takeaway
Compute your own weights offline with WoWSims Forever (MIT, already bundled by Bulwark). Ship them as generated Lua, with a provenance header (sim commit, gear preset, encounter, objective blend, standard deviations). Recompute at runtime or in a build step against the player's own gear where feasible. Read live game state (stats, caps, talents) to apply caps and breakpoints, but the game exposes no stat weights. Do not embed Geared Forever or SimGear numbers: they are GPL-asserted, and Bulwark would have to either take on licence risk or relicense. Use them only as cross-checks.

### Cited Findings
- WoWSims is MIT and exposes `/statWeights` and WASM `statWeights` with TPS, DTPS, TMI and DPS outputs and standard deviations. — `/tmp/wsf` (see Q4)
- Bulwark already ships WoWSims data and `lib.wasm` under MIT attribution. — `/home/claude/bulwark-leons-theory-crafting-academy/THIRD_PARTY.md`
- Geared Forever is GPLv3. SimGear's class weight data is GPL-3.0-or-later. — [CurseForge 1741641](https://www.curseforge.com/projects/1741641); `OneForAll/THIRD_PARTY_LICENSES.txt`
- WoWSims ships no Prot Paladin EP preset (`presets.epWeights: []`), so Bulwark would generate these itself. The Prot Warrior presets give a documented template for a threat plus TMI blend. — `/tmp/wsf/ui/specs/paladin/protection/spec.ts`, `ui/specs/warrior/protection/presets.ts`

### Inferences
- Option comparison:
  - (a) Embed GPL numbers: relicensing Bulwark to GPL-3.0 removes the licence risk but changes the project licence. Staying MIT relies on the "numbers are facts" argument (plausible in the US, uncertain under EU database rights and for curated tables), plus attribution. Either way the numbers are guide-consensus, stale relative to hotfixes, and not tied to the player's gear.
  - (b) Your own sim weights: MIT-clean (keep the WoWSims attribution). Reproducible, versionable per hotfix, and tied to the objective you choose (TPS/TMI/EHP blend). Costs: compute, and weak support below level 60.
  - (c) Live from the game: the client provides stats and ratings but no weights, so this only complements (b) through caps and breakpoints.
- A hybrid is best:
  - offline sim for level 60 (per gear tier);
  - for leveling, hand-authored or interpolated weights, written by you and documented;
  - optionally an in-addon WASM or analytic recompute against equipped gear;
  - Pawn-string import so users can bring their own scale.

### Gaps
- No lawyer-reviewed opinion. Present Q6 as positions, not advice.
- Feasibility of running the sim for levels below 60 is not established.
