"""Writes WoWSims Forever's three Mage builds (Arcane, Fire, Frost Incin) as IndividualSimSettings JSON for labsw.

WoWSims keeps the Mage setup in ui/specs/mage/dps/presets.ts, not in a .siml or build file. This copies the same
gear, APL, talents, consumables, buffs and player options. Run from a WoWSims Forever clone's root:
    python <this file> /tmp      -> /tmp/mage_arcane.json, /tmp/mage_fire.json, /tmp/mage_frost.json
Recheck the ids against presets.ts and consumables_auto_gen.ts when WoWSims changes them.
"""
import json
import sys

out = sys.argv[1] if len(sys.argv) > 1 else "."
base = "ui/specs/mage/dps/"
cons = dict(flaskId=13512, elixirIds=[13454, 250348, 250341, 250329], foodId=13933, mhImbueId=20750, resourcePotId=13444)
builds = {"arcane": ("preraid", "arcane", "050205223101311531-5500003-003", 277502),
          "fire": ("preraidFire", "deepFire", "0502052001001-55500001230133031-003", 277500),
          "frost": ("preraidFrost", "frost", "203205-5-053500011121331251", 277501)}
for name, (gear, apl, talents, imbue) in builds.items():
    settings = {
        "raidBuffs": {"prayerOfSpirit": True, "arcaneIntellect": True, "markOfTheWild": True, "powerWordFortitude": True,
                      "moonkinAura": True},
        "partyBuffs": {"manaSpringTotem": 2, "manaTideTotems": 1, "darkInspiration": 5},
        "debuffs": {"curseOfElements": True, "judgementOfWisdom": True},
        "player": {"name": "Player", "race": "RaceHuman", "class": "ClassMage",
                   "equipment": json.load(open(f"{base}gear_sets/{gear}.gear.json")),
                   "consumables": dict(cons, mhWeaponImbueId=imbue),
                   "buffs": {"greaterBlessingOfKings": True, "greaterBlessingOfWisdom": 1},
                   "mage": {"options": {"classOptions": {"defaultMageArmor": "MageArmorMageArmor"}}},
                   "talentsString": talents, "profession1": "Engineering", "profession2": "Tailoring",
                   "rotation": json.load(open(f"{base}apls/{apl}.apl.json")),
                   "distanceFromTarget": 20, "reactionTimeMs": 150, "reactionTimeMaxMs": 350,
                   "channelClipDelayMs": 100, "channelClipDelayMaxMs": 250}}
    json.dump(settings, open(f"{out}/mage_{name}.json", "w"))
