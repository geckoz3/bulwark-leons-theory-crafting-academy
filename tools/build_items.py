import json, sys, collections, os
HERE = os.path.dirname(os.path.abspath(__file__))
src = sys.argv[1]; out = sys.argv[2]
d = json.load(open(src))
Z = {z['id']: z['name'] for z in d['zones']}
NPC = {n['id']: n['name'] for n in d['npcs']}
FAC = {f['id']: f['name'] for f in d['factions']}
PROF = {1:'Alchemy',2:'Blacksmithing',3:'Enchanting',4:'Engineering',8:'Leatherworking',11:'Tailoring',6:'Inscription',9:'Mining'}
REP = {5:'Friendly',6:'Honored',7:'Revered',8:'Exalted'}
REALS = {272403:100,272404:100,272405:100,272406:75,272407:75,272409:75,272411:75,272415:75,272434:50,272435:50,272436:50,272437:125,272438:125,272439:125,272440:125,228175:15}
CLASSIC_INST = {209,491,717,718,721,722,796,1176,1337,1477,1581,1583,1584,1977,2017,2057,2100,2159,2437,2557,2677,2717,3456}
RAIDS = {2159,2717,2677,1977,3456,16871}
WING = {
 'Stratholme': {'Living': ["Timmy the Cruel","Malor the Zealous","Cannon Master Willey","Archivist Galford","Balnazzar","Hearthsinger Forresten","The Unforgiven","Skul","Postmaster Malown","Fras Siabi","Crimson Hammersmith","Sothos and Jarien's Heirlooms","Jarien","Sothos","Stratholme Courier"],
                'Dead': ["Baron Rivendare","Ramstein the Gorger","Baroness Anastari","Nerub'enkan","Maleki the Pallid","Magistrate Barthilas","Black Guard Swordsmith","Stonespine"]},
 'Dire Maul': {'East': ["Alzzin the Wildshaper","Hydrospawn","Zevrim Thornhoof","Lethtendris","Pusillin","Isalien","Old Ironbark"],
               'West': ["Tendris Warpwood","Illyanna Ravenoak","Magister Kalendris","Immol'thar","Prince Tortheldrin","Tsu'zee","Lord Hel'nurath","Ancient Equine Spirit"],
               'North': ["King Gordok","Guard Mol'dar","Stomper Kreeg","Guard Fengus","Guard Slip'kik","Captain Kromcrush","Cho'Rush the Observer","Knot Thimblejack","Mizzle the Crafty","Gordok Tribute","Tribute"]},
 'Blackrock Spire': {'Lower': ["Highlord Omokk","Shadow Hunter Vosh'gajin","War Master Voone","Mother Smolderweb","Urok Doomhowl","Quartermaster Zigris","Halycon","Gizrul the Slavener","Overlord Wyrmthalak","Bannok Grimaxe","Ghok Bashguud","Crystal Fang","Burning Felguard","Spirestone Butcher","Spirestone Battle Lord","Spirestone Lord Magus","Jed Runewatcher"],
                     'Upper': ["Pyroguard Emberseer","Solakar Flamewreath","Goraluk Anvilcrack","Warchief Rend Blackhand","Gyth","The Beast","General Drakkisath","Lord Valthalak","Mor Grayhoof"]},
}
def wing(zone, who):
    w = WING.get(zone)
    if not w: return zone
    for k, names in w.items():
        if any(who.startswith(n) or n.startswith(who) for n in names if who):
            return {'Stratholme':'Stratholme '+k,'Dire Maul':'Dire Maul '+k,'Blackrock Spire':('Lower' if k=='Lower' else 'Upper')+' Blackrock Spire'}[zone]
    return zone
def usable(x):
    ca = x.get('classAllowlist')
    if ca and 2 not in ca: return False
    t = x.get('type') or 0
    if 1 <= t <= 12: return True
    if t == 13: return x.get('weaponType') in (1,4,9,7) and x.get('handType') in (1,2,3) and not (x.get('weaponType') != 7 and x.get('handType') == 3)
    if t == 14: return x.get('rangedWeaponType') == 7
    return False
SLOT = {1:'head',2:'neck',3:'shoulder',4:'back',5:'chest',6:'wrist',7:'hands',8:'waist',9:'legs',10:'feet',11:'finger',12:'trinket'}
MAP = {0:'sr',1:'ag',2:'st',3:'in',4:'hl',5:'sp',9:'hd',13:'sv',14:'ap',27:'ar',28:'ba',29:'hp',31:'mp',24:'bv',22:'df',32:'rA',33:'rF',34:'rR',35:'rN',36:'rS',39:'h5'}
RATE = {17:('hi',10),18:('cr',14),21:('ex',10),23:('bl',5),25:('dg',12),26:('pa',15),19:('hs',10)}
def stats_of(raw):
    s = {}
    for k, v in raw.items():
        k = int(k)
        if k in MAP and v: s[MAP[k]] = round(v)
        elif k in RATE and v: key, r = RATE[k]; s[key] = round(v / r, 2)
    return s
dropzones = collections.Counter()
DROPS = json.load(open(os.path.join(HERE, 'drops.json')))
recs = []
def add(x, name, stats, suffix=None):
    t = x['type']
    slot = SLOT.get(t) or ('oh' if t == 13 and x.get('weaponType') == 7 else 'mh' if t == 13 else 'relic')
    so = x.get('scalingOptions', {}).get('0', {})
    r = {'i': x['id'], 'n': name, 'q': x.get('quality', 0), 's': slot, 'l': so.get('ilvl', 0), 'st': stats}
    if x.get('icon'): r['ic'] = x['icon']
    if suffix: r['x'] = suffix[0]; r['xs'] = suffix[1]
    if x.get('armorType') and t not in (4,): r['a'] = x['armorType']
    if x.get('reqLvl'): r['r'] = x['reqLvl']
    if x.get('phase', 1) != 1: r['p'] = x['phase']
    if x.get('factionRestriction'): r['f'] = x['factionRestriction']
    if x.get('unique'): r['u'] = 1
    if x.get('limitCategory'): r['g'] = x['limitCategory']
    if x.get('setName'): r['set'] = x['setName']
    if t == 13 and so.get('weaponDamageMin'): r['w'] = f"{round(so['weaponDamageMin'])}–{round(so['weaponDamageMax'])} dmg, {x.get('weaponSpeed',0):.2f} speed"
    fx = [e.get('buffName','').split(' (')[0] for e in x.get('itemEffects', []) if e.get('buffName')]
    if fx: r['fx'] = '; '.join(dict.fromkeys(fx))
    srcs = []
    raid = False
    for sc in x.get('sources', []):
        k, v = next(iter(sc.items()))
        if k == 'drop':
            zid = v.get('zoneId'); zn = Z.get(zid, 'Unknown zone')
            who = NPC.get(v.get('npcId')) or v.get('otherName') or 'Trash'
            if zid in RAIDS: raid = True
            inst = zid in CLASSIC_INST or (zid or 0) >= 16000
            ent=['drop', wing(zn, who) if inst else zn, who, 1 if inst else 0]
            dr=DROPS.get(str(v.get('npcId')))
            if dr:
                m=dict(zip(dr[1::2],dr[2::2]))
                if str(x['id']) in m: ent += [m[str(x['id'])], dr[0]]
            srcs.append(ent)
        elif k == 'quest':
            srcs.append(['quest', Z.get(v.get('zoneId'), ''), v.get('name', 'Quest')])
        elif k == 'soldBy':
            c = REALS.get(x['id']) if v.get('npcName') == 'Pix Xizzix' else None
            srcs.append(['vendor', v.get('npcName', 'Vendor'), Z.get(v.get('zoneId'), ''), c or 0])
        elif k == 'crafted':
            srcs.append(['craft', PROF.get(v.get('profession'), 'Crafted')])
        elif k == 'rep':
            srcs.append(['rep', FAC.get(v.get('repFactionId'), 'Reputation'), REP.get(v.get('repLevel'), '')])
        elif k == 'pvp':
            srcs.append(['pvp'])
    # de-duplicate
    seen = []; [seen.append(s) for s in srcs if s not in seen]
    if raid or x.get('phase', 1) == 2: r['raid'] = 1
    r['src'] = seen[:4]
    recs.append(r)
SUF = {s['id']: s for s in d['randomSuffixes']}
# items the player owns or wears are kept even below the level/quality cut
EXTRA = set(json.load(open(os.path.join(HERE, 'extra_ids.json'))))
for x in d['items']:
    if not usable(x): continue
    so = x.get('scalingOptions', {}).get('0', {})
    lvl = so.get('ilvl', 0)
    keep = x['id'] in EXTRA
    if not keep and not (x.get('reqLvl', 0) >= 50 or (not x.get('reqLvl') and lvl >= 55)): continue
    if not keep and not (x.get('quality', 0) >= 3 or (x.get('quality') == 2 and x['type'] in (12, 14))): continue
    base = stats_of(so.get('stats', {}))
    if x.get('randomSuffixOptions'):
        rp = so.get('randPropPoints', 0)
        for sid in x['randomSuffixOptions']:
            sf = SUF.get(sid)
            if not sf: continue
            add_s = {i: v / 10000 * rp for i, v in enumerate(sf['stats']) if v}
            st = dict(base); st.update({k: st.get(k, 0) + v for k, v in stats_of(add_s).items()})
            if not any(k in st for k in ('df', 'st', 'rF', 'rN', 'rS', 'rR', 'rA')): continue
            add(x, f"{x['name']} {sf['name']}", st, (sf['name'], sid))
    else:
        add(x, x['name'], base)
json.dump(recs, open(out, 'w'), separators=(',', ':'), ensure_ascii=False)
c = collections.Counter(r['s'] for r in recs)
print(len(recs), dict(c))
zc = collections.Counter(s[1] for r in recs for s in r['src'] if s[0] == 'drop' and s[3])
print(zc.most_common(60))

# ---- enchants for the UI, and the sim engine's database ----
MAPE = {0:'sr',1:'ag',2:'st',3:'in',4:'hl',5:'sp',9:'hd',13:'sv',14:'ap',27:'ar',28:'ba',29:'hp',24:'bv',22:'df',32:'rA',33:'rF',34:'rR',35:'rN',36:'rS',31:'mp'}
TYPES = {1:'head',2:'neck',3:'shoulder',4:'back',5:'chest',6:'wrist',7:'hands',8:'waist',9:'legs',10:'feet',11:'finger',13:'weapon'}
ench = []
for e in d['enchants']:
    ts = [TYPES.get(t) for t in [e['type']] + (e.get('extraTypes') or []) if TYPES.get(t)]
    if not ts: continue
    if e.get('classAllowlist') and 2 not in e['classAllowlist']: continue
    if e.get('enchantType') == 1: continue
    st = {}
    for i, v in enumerate(e['stats']):
        if not v: continue
        if i in MAPE: st[MAPE[i]] = v
        elif i in RATE: k, r = RATE[i]; st[k] = round(v / r, 2)
    slots = []
    for t in ts:
        if t == 'weapon': slots.append('oh' if e.get('enchantType') == 2 else 'mh')
        elif t == 'finger': continue
        else: slots.append(t)
    if not slots: continue
    ench.append({'e': e['effectId'], 'n': e['name'], 's': sorted(set(slots)), 'st': st, 'p': e.get('phase', 1)})
json.dump(ench, open(out.replace('items.json', 'enchants.json'), 'w'), separators=(',', ':'))
KEEP = {'id','name','type','armorType','weaponType','handType','rangedWeaponType','qualityModifier','weaponSpeed','setName','setId','scalingOptions','itemEffects','limitCategory','unique','pseudoStats','classAllowlist','spellSchool'}
EK = {'effectId','name','type','stats','enchantEffects','enchantType','extraTypes','pseudoStats','weaponDamage','procKind'}
want = {r['i'] for r in recs}
simdb = {'items': [{k: v for k, v in x.items() if k in KEEP} for x in d['items'] if x['id'] in want],
         'enchants': [{k: v for k, v in e.items() if k in EK} for e in d['enchants']],
         'randomSuffixes': d['randomSuffixes'], 'consumables': d['consumables'],
         'spellEffects': d['spellEffects'], 'itemEffectRandPropPoints': d['itemEffectRandPropPoints']}
json.dump(simdb, open(out.replace('items.json', 'simdb.json'), 'w'), separators=(',', ':'))
print('enchants', len(ench))
