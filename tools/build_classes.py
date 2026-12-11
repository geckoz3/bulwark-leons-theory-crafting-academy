"""Reads WoWSims Forever's ui/sim/player/classes/capabilities_auto_gen.ts and writes tools/classes.json:
what each class can wear and wield.

    python tools/build_classes.py <forever>/ui/sim/player/classes/capabilities_auto_gen.ts <commit> tools/classes.json
"""
import json, re, sys
src, commit, out = sys.argv[1], sys.argv[2], sys.argv[3]
t = open(src).read()
TOK = {'Warrior':'WARRIOR','Paladin':'PALADIN','Hunter':'HUNTER','Rogue':'ROGUE','Priest':'PRIEST','Shaman':'SHAMAN','Mage':'MAGE','Warlock':'WARLOCK','Druid':'DRUID'}
ID = {'WARRIOR':1,'PALADIN':2,'HUNTER':3,'ROGUE':4,'PRIEST':5,'SHAMAN':7,'MAGE':8,'WARLOCK':9,'DRUID':11}
AT = {'Cloth':1,'Leather':2,'Mail':3,'Plate':4}
WT = {'Axe':1,'Dagger':2,'Fist':3,'Mace':4,'OffHand':5,'Polearm':6,'Shield':7,'Staff':8,'Sword':9}
RT = {'Bow':1,'Crossbow':2,'Gun':3,'Thrown':4,'Wand':5,'Idol':6,'Libram':7,'Totem':8,'Sigil':9}
def block(name):
    m = re.search(name + r'[^=]*=\s*\{(.*?)\n\};', t, re.S); return m.group(1) + '\n'
def rows(b):
    return {TOK[c]: body for c, body in re.findall(r'\[Class\.Class(\w+)\]:\s*\[(.*?)\],?\n', b)}
C = {tok: {'id': ID[tok]} for tok in TOK.values()}
for c, body in rows(block('CLASS_ARMOR_TYPES')).items():
    C[c]['armor'] = sorted(AT[a] for a in re.findall(r'ArmorType(\w+)', body))
for c, body in rows(block('CLASS_WEAPON_TYPES')).items():
    C[c]['weapons'] = {str(WT[w]): (2 if th == 'true' else 1) for w, th in re.findall(r'WeaponType(\w+), canUseTwoHand: (\w+)', body)}
for c, body in rows(block('CLASS_RANGED_WEAPON_TYPES')).items():
    C[c]['ranged'] = sorted(RT[r] for r in re.findall(r'RangedWeaponType(\w+)', body))
dw = set(re.findall(r'Spec\.Spec(\w+)', re.search(r'SPEC_CAN_DUAL_WIELD.*?\]\);', t, re.S).group(0)))
DWCLASS = {'Hunter':'HUNTER','Rogue':'ROGUE','DpsWarrior':'WARRIOR','ProtectionWarrior':'WARRIOR'}
for s in dw: C[DWCLASS[s]]['dualWield'] = True
for c in C.values(): c.setdefault('dualWield', False)
doc = {"source": f"WoWSims Forever (MIT), ui/sim/player/classes/capabilities_auto_gen.ts at {commit}",
       "keys": "armor: 1 cloth, 2 leather, 3 mail, 4 plate. weapons: weapon type -> 1 one-hand only, 2 two-hand too (1 axe, 2 dagger, 3 fist, 4 mace, 5 held in off hand, 6 polearm, 7 shield, 8 staff, 9 sword). ranged: 1 bow, 2 crossbow, 3 gun, 4 thrown, 5 wand, 6 idol, 7 libram, 8 totem. dualWield: a spec of the class can dual-wield.",
       "classes": C}
lines = ['{', ' "source": ' + json.dumps(doc["source"]) + ',', ' "keys": ' + json.dumps(doc["keys"]) + ',', ' "classes": {']
lines += ['  ' + json.dumps(k) + ': ' + json.dumps(v) + (',' if n < len(C) - 1 else '') for n, (k, v) in enumerate(C.items())]
lines += [' }', '}']
open(out, 'w').write('\n'.join(lines) + '\n')
