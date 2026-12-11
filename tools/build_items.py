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
# what each class can wear and wield (tools/classes.json, from WoWSims Forever)
CLASSES = json.load(open(os.path.join(HERE, 'classes.json')))['classes']
def users(x):
    """The class ids that can use an item: its class allowlist, then armor, weapon and ranged types."""
    t = x.get('type') or 0
    if not 1 <= t <= 14: return []
    ca = x.get('classAllowlist')
    out = []
    for c in CLASSES.values():
        if ca and c['id'] not in ca: continue
        if x.get('armorType') and t != 4 and x['armorType'] not in c['armor']: continue
        if t == 13:
            wt, h = x.get('weaponType'), x.get('handType')
            hands = c['weapons'].get(str(wt))
            if not hands or h not in (1, 2, 3, 4): continue
            if h == 4 and hands < 2: continue
            # an off-hand-only weapon needs dual wield; shields and held-in-off-hand items don't
            if h == 3 and wt not in (5, 7) and not c['dualWield']: continue
        if t == 14 and x.get('rangedWeaponType') not in c['ranged']: continue
        out.append(c['id'])
    return out
def usable(x): return bool(users(x))
SLOT = {1:'head',2:'neck',3:'shoulder',4:'back',5:'chest',6:'wrist',7:'hands',8:'waist',9:'legs',10:'feet',11:'finger',12:'trinket'}
# WoWSims stat ids (proto/common.proto) -> item keys. Points stay points; ratings become percent at level 60.
# School damage: 6 arcane, 7 fire, 8 frost, 9 holy, 10 nature, 11 shadow; 12 spell penetration; 16 feral attack power.
MAP = {0:'sr',1:'ag',2:'st',3:'in',4:'hl',5:'sp',6:'ad',7:'fd',8:'frd',9:'hd',10:'nd',11:'shd',12:'spn',13:'sv',14:'ap',16:'fap',
       27:'ar',28:'ba',29:'hp',31:'mp',24:'bv',22:'df',32:'rA',33:'rF',34:'rR',35:'rN',36:'rS',39:'h5'}
RATE = {17:('hi',10),18:('cr',14),21:('ex',10),23:('bl',5),25:('dg',12),26:('pa',15),19:('hs',10)}
def stats_of(raw):
    s = {}
    for k, v in raw.items():
        k = int(k)
        if k in MAP and v: s[MAP[k]] = round(v)
        elif k in RATE and v: key, r = RATE[k]; s[key] = round(v / r, 2)
    # ranged attack power: generic attack power carries both 14 and 15, so only what 15 adds past 14 is ranged-only
    rap = round(raw.get('15', raw.get(15, 0)) or 0) - round(raw.get('14', raw.get(14, 0)) or 0)
    if rap > 0: s['rap'] = rap
    return s
# percent bonuses WoWSims keeps apart (pseudoStats): melee or ranged crit, spell crit, ranged hit, feral combat skill
def pseudo_of(ps):
    s = {}
    if not ps: return s
    g = lambda i: ps[i] if i < len(ps) else 0
    if max(g(14), g(25)): s['cr'] = max(g(14), g(25))
    if g(15): s['scr'] = g(15)
    if g(24): s['rhi'] = g(24)
    if g(37): s['fsk'] = g(37)
    return s
dropzones = collections.Counter()
DROPS = json.load(open(os.path.join(HERE, 'drops.json')))
recs = []
def add(x, name, stats, suffix=None):
    t = x['type']
    slot = SLOT.get(t) or ('oh' if t == 13 and x.get('handType') == 3 else 'mh' if t == 13 else 'relic')
    so = x.get('scalingOptions', {}).get('0', {})
    r = {'i': x['id'], 'n': name, 'q': x.get('quality', 0), 's': slot, 'l': so.get('ilvl', 0), 'st': stats}
    if x.get('icon'): r['ic'] = x['icon']
    if suffix: r['x'] = suffix[0]; r['xs'] = suffix[1]
    if x.get('armorType') and t not in (4,): r['a'] = x['armorType']
    # class allowlist (WoWSims class ids), weapon type and hands, ranged type: the addon filters by your class
    if x.get('classAllowlist'): r['c'] = sorted(x['classAllowlist'])
    if t == 13: r['wt'] = x.get('weaponType'); r['h'] = x.get('handType')
    if t == 14: r['rt'] = x.get('rangedWeaponType')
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
USERS = {}
for x in d['items']:
    if not usable(x): continue
    so = x.get('scalingOptions', {}).get('0', {})
    lvl = so.get('ilvl', 0)
    keep = x['id'] in EXTRA
    if not keep and not (x.get('reqLvl', 0) >= 50 or (not x.get('reqLvl') and lvl >= 55)): continue
    if not keep and not (x.get('quality', 0) >= 3 or (x.get('quality') == 2 and x['type'] in (12, 14))): continue
    USERS[x['id']] = users(x)
    base = stats_of(so.get('stats', {}))
    for k, v in pseudo_of(x.get('pseudoStats') or so.get('pseudoStats')).items(): base[k] = round(base.get(k, 0) + v, 2)
    # weapon damage per second: melee weapons (not shields or held-in-off-hand items) and ranged weapons
    if x['type'] in (13, 14) and so.get('weaponDamageMin') and x.get('weaponSpeed') and x.get('weaponType') not in (5, 7):
        base['rdps' if x['type'] == 14 else 'dps'] = round((so['weaponDamageMin'] + so['weaponDamageMax']) / 2 / x['weaponSpeed'], 1)
    if x.get('randomSuffixOptions'):
        rp = so.get('randPropPoints', 0)
        for sid in x['randomSuffixOptions']:
            sf = SUF.get(sid)
            if not sf: continue
            add_s = {i: v / 10000 * rp for i, v in enumerate(sf['stats']) if v}
            st = dict(base); st.update({k: st.get(k, 0) + v for k, v in stats_of(add_s).items()})
            add(x, f"{x['name']} {sf['name']}", st, (sf['name'], sid))
    else:
        add(x, x['name'], base)
json.dump(recs, open(out, 'w'), separators=(',', ':'), ensure_ascii=False)
c = collections.Counter(r['s'] for r in recs)
print(len(recs), dict(c))
zc = collections.Counter(s[1] for r in recs for s in r['src'] if s[0] == 'drop' and s[3])
print(zc.most_common(60))
print('per class', {k: sum(1 for r in recs if c['id'] in USERS[r['i']]) for k, c in CLASSES.items()})
