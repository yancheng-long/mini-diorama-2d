"""Inspect, version and restore hand-written sites without editing a running save.

Examples:
    python tools/hand_level.py check
    python tools/hand_level.py snapshot first
    python tools/hand_level.py diff first
    python tools/hand_level.py lock compound/north
    python tools/hand_level.py restore first compound/north --apply
"""
import argparse
import copy
from datetime import datetime, timezone
import hashlib
import json
import math
import os
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
SOURCES = ('homes', 'shops', 'fronts', 'objects')
NAME = re.compile(r'[A-Za-z][A-Za-z0-9_-]*')


def require(test, msg):
    if not test:
        raise ValueError(msg)


def read(path):
    return json.loads(path.read_text(encoding='utf8'))


def serialize(item):
    return json.dumps(item, sort_keys=True, ensure_ascii=False, separators=(',', ':'))


def digest(item):
    return hashlib.sha256(serialize(item).encode('utf8')).hexdigest()


def write(path, data, compact=False):
    # Adjacent temporary and atomic replace even on different volumes.
    path.parent.mkdir(parents=True, exist_ok=True)
    if compact:
        rows = []
        for k, v in data.items():
            value = json.dumps(v, ensure_ascii=False, separators=(',', ':'))
            if isinstance(v, list) and v:
                value = '[\n    ' + ',\n    '.join(json.dumps(x, ensure_ascii=False,
                    separators=(',', ':')) for x in v) + '\n  ]'
            rows.append(f'  "{k}": {value}')
        data = '{\n' + ',\n'.join(rows) + '\n}'
    else:
        data = json.dumps(data, indent=2, ensure_ascii=False)
    tmp = path.with_name(path.name + f'.{os.getpid()}.tmp')
    with tmp.open('x', encoding='utf8', newline='\n') as f:
        f.write(data + '\n')
        f.flush()
        os.fsync(f.fileno())
    os.replace(tmp, path)


def xy(v):
    return isinstance(v, list) and len(v) == 2 and all(
        type(f) in (float, int) and math.isfinite(f) for f in v)


def inside(pt, rect):
    x, y, w, h = rect
    return x <= pt[0] < x+w and y <= pt[1] < y+h


def overlap(a, b):
    return (a[0] < b[0]+b[2] and a[1] < b[1]+b[3] and
            a[0]+a[2] > b[0] and a[1]+a[3] > b[1])


def index(doc):
    data = {}
    for key, region in doc['regions'].items():
        data[key] = {k:v for k,v in region.items() if k not in SOURCES}
        for kind in SOURCES:
            for obj in region.get(kind, []):
                name = key+'/'+obj['id']
                data[name] = [kind, obj]
        data[key+'/@order'] = {k:[i['id'] for i in region.get(k,[])] for k in SOURCES}
    data['@entry'] = doc['level']
    data['@terrain'] = doc.get('terrain')
    return data


def changes(left, right):
    a, b = index(left), index(right)
    return [('-' if k not in b else '+' if k not in a else '~', k)
            for k in sorted(a.keys() | b.keys()) if a.get(k) != b.get(k)]


def resolve(region):
    """A lock includes the transformation inherited from any parent."""
    frames = {}
    for house in region.get('homes',[]):
        for j, section in enumerate(house.get('sections',[{}])):
            k = house['id'] + ('_'+str(section['unit']) if j else '')
            frames[k] = frames[k+'.entry'] = [house['pos'], house.get('form'), house.get('sections')]
            if house.get('form')=='arcade': frames[k].append(house.get('turn',0))
    for shop in region.get('shops',[]):
        frames[shop['id']] = frames[shop['id']+'.entry'] = [shop['corner'],shop['size'],shop.get('right'),shop.get('shape'),shop.get('notch'),shop.get('run'),shop.get('desk')]
    for facade in region.get('fronts',[]):
        frames[facade['id']] = [facade['pos'],facade.get('angle',0)]
    for p in region.get('objects', []):
        parent = p.get('parent')
        require(not parent or parent in frames, f"{p['id']}: missing or forward parent {parent}")
        frames[p['id']] = [frames.get(parent),p['pos'],p.get('angle',0),p.get('z',0)]
    return frames


def fingerprint(doc, target):
    key, _, obj = target.partition('/')
    require(key in doc['regions'], 'Unknown region '+key)
    region = doc['regions'][key]
    if not obj:
        return digest(region)
    require(target in index(doc), 'Unknown object '+target)
    return digest([index(doc)[target],resolve(region).get(obj)])


def check_flats(flats, west, east):
    """Reject ambiguous anchors before compiling the drawing in Godot.
    The engine resolves inherited furniture, real materials and room extents.
    """
    require(isinstance(flats, dict), 'Invalid flats')
    for uid, flat in flats.items():
        require(re.fullmatch(r'[1-7]0[12]',uid) and int(uid[0]) <= (west if uid[-1]=='1' else east),
                'Unknown apartment '+uid)
        require(isinstance(flat,dict), 'Invalid flat '+uid)
        if 'interior' not in flat:
            continue
        plan = flat['interior']
        require(isinstance(plan,dict) and not set(plan)-{'furniture','rug','details','decor'}, 'Invalid interior '+uid)
        decor = plan.get('decor',{})
        require(isinstance(decor,dict) and not set(decor)-{'density','variant','max_count'} and
                type(decor.get('density',1)) in (float,int) and 0 <= decor.get('density',1) <= 1 and
                type(decor.get('max_count',0)) is int and 0 <= decor.get('max_count',0) < 2**31 and
                type(decor.get('variant',0)) is int and 0 <= decor.get('variant',0) < 2**31,
                'Invalid decor settings '+uid)
        pieces, details = plan.get('furniture',{}), plan.get('details',{})
        require(isinstance(pieces,dict) and isinstance(details,dict) and not pieces.keys() & details.keys(),
                'Conflicting indoor IDs '+uid)
        stock = read(ROOT/'assets'/'flat_stock.json')['pieces']
        for part, p in list(pieces.items()) + list(details.items()):
            ref = uid+'/'+part
            require(NAME.fullmatch(part) and isinstance(p,dict), 'Invalid indoor ID '+ref)
            if p.get('remove',False):
                require(part in pieces and part!='table' and p=={'remove':True}, 'Invalid removal '+ref)
                continue
            require(xy(p.get('at')) and all(i==int(i) for i in p['at']), 'Invalid indoor coordinates '+ref)
            angle = p.get('angle',0)
            require(type(angle) in (int,float) and math.isfinite(angle), 'Invalid indoor angle '+ref)
            require(('room' in p) != ('on' in p) and isinstance(p.get('room',p.get('on')),str),
                    'Expected one indoor anchor '+ref)
            if part in pieces:
                require('room' in p and not set(p)-{'room','at','asset','angle','row'} and
                        isinstance(p.get('asset',''),str) and p.get('asset','home/').startswith('home/') and
                        type(p.get('row',0)) is int and p.get('row',0) in range(3), 'Invalid furniture '+ref)
                if part=='table':
                    require(angle%90==0 and p['room'] in ('living','dining') and 'asset' not in p and 'row' not in p,
                            'Invalid movable table '+ref)
                continue
            anchor = p.get('on')
            if anchor is not None:
                require(anchor and anchor not in details and not pieces.get(anchor,{}).get('remove',False),
                        'Unavailable indoor anchor '+ref)
            key = p.get('asset','')
            z = p.get('z',0)
            require(not set(p)-{'room','on','at','asset','angle','z'} and type(z) is int and z>=0
                    and isinstance(key,str) and re.fullmatch(r'(?:world|room)/[a-zA-Z0-9_-]+',key),
                    'Invalid indoor detail '+ref)
            if key.startswith('world/'):
                require('room' in p and 'angle' not in p and not z, 'Invalid indoor pickup '+ref)
                continue
            spec = stock.get(key[5:])
            require(spec and z+spec['size'][2]<=30, 'Unknown or too high '+ref)
            if spec['mount'] in ('ground','floor'):
                require('room' in p and not z, 'Invalid floor placement '+ref)
        if 'rug' in plan:
            rug = plan['rug']
            require(isinstance(rug,dict) and set(rug)=={'style','at'} and type(rug['style']) is int and
                    rug['style'] in range(3) and xy(rug['at']) and all(i==int(i) for i in rug['at']), 'Invalid rug '+uid)


def check_arcade(site):
    """Validate occupancy *before* accepting an authored edit or a snapshot."""
    def number(value, low, high):
        return type(value) is int and low <= value <= high
    def grid(value):
        return xy(value) and all(type(i) is int for i in value)
    def turn(point, q):
        x,y = point
        return ((x,y),(-y,x),(-x,-y),(y,-x))[q%4]
    label = site['id']
    sections = site.get('sections')
    require(isinstance(sections,list) and 1<=len(sections)<=8 and
            number(site.get('seed'),0,2**31-1) and grid(site['pos']) and
            number(site.get('turn',0),0,3) and number(site.get('finish',0),0,2), 'Invalid arcade '+label)
    check_flats({'101':{'interior':{'decor':site.get('decor',{})}}},1,1)
    tags, footprints = set(), []
    origin = [0,0]
    for i,sec in enumerate(sections):
        tag = sec.get('unit')
        require(isinstance(tag,str) and tag.isdigit() and tag not in tags
                and number(sec.get('floors'),1,7) and number(sec.get('depth'),110,136)
                and number(sec.get('turn',0),0,3), 'Invalid section '+label)
        tags.add(tag)
        bays = sec.get('bays')
        require(isinstance(bays,list) and 1<=len(bays)<=3, 'Invalid bays '+label)
        for bay in bays:
            require(isinstance(bay,list) and (len(bay)==2 or len(bay)==3 and type(bay[2]) is bool)
                    and number(bay[0],1,3)
                    and number(bay[1],(104,132,172)[bay[0]-1],190), 'Invalid bedroom frontage '+label)
        w, d = sum(b[1] for b in bays), sec['depth']+24
        half = {'corner':35,'return':23}.get(sec.get('stair'))
        require(half and number(sec.get('core'),half,w-half),'Stair outside footprint '+label)
        q, core = sec.get('turn',0),sec['core']
        p = sec.get('at',origin)
        require(grid(p), 'Invalid section position '+label)
        for x,y,b,h in [(0,0,w,d),(core-half,d,2*half,70)]:
            a,c = turn((x,y),q),turn((x+b,y+h),q)
            rect = [p[k]+min(a[k],c[k]) for k in (0,1)] + [abs(a[k]-c[k]) for k in (0,1)]
            require(not any(overlap(rect,old) for old in footprints),'Overlapping sections '+label)
            footprints.append(rect)
        origin = [x+y for x,y in zip(p,turn((w,0),q))]
        flats = sec.get('flats',{})
        require(isinstance(flats,dict),'Invalid flats')
        for uid,flat in flats.items():
            require(re.fullmatch(r'[1-7]0[123]',uid) and int(uid[0])<=sec['floors']
                    and int(uid[-1])<=len(bays),'Unknown apartment '+uid)
            require(isinstance(flat,dict) and not set(flat)-{'supply','resident','state','style','details','decor','power'}
                    and number(flat.get('style',0),0,2) and number(flat.get('state',0),0,2)
                    and type(flat.get('power',False)) is bool and number(flat.get('resident',0),0,5),'Invalid household '+uid)
            check_flats({'101':{'interior':{k:flat[k] for k in ('details','decor') if k in flat}}},1,1)
            storage = {'vanity','cabinet','wardrobe','fridge'}
            if bays[int(uid[-1])-1][0]>1: storage.add('desk')
            supplies = flat.get('supply',{})
            require(isinstance(supplies,dict) and not set(supplies)-storage and
                    all(isinstance(v,list) for v in supplies.values()), 'Unavailable storage '+uid)


def validate(doc, locks=None):
    level = doc['level']
    require(level.get('format') == 1 and level['id'].isidentifier() and NAME.fullmatch(level['id']), 'Invalid level format / id')
    require(len(doc['regions']) == len(level['regions']) > 0, 'Duplicate or missing region')
    regions = []
    seen = set()
    def claim(k):
        require(isinstance(k,str) and NAME.fullmatch(k) and k not in seen, f'Duplicate or invalid ID {k}')
        seen.add(k)
    for slot in level['regions']:
        key = slot['id']
        region = doc['regions'][key]
        require(region['id'] == key and NAME.fullmatch(key), 'Mismatched region '+key)
        rect = slot['rect']
        require(len(rect)==4 and all(type(x)==int for x in rect) and min(rect[2:])>0,
                'Invalid bounds '+key)
        require(not any(overlap(rect, other) for other in regions), 'Overlapping region '+key)
        regions.append(rect)
        resolve(region)
        for category in SOURCES:
            for p in region.get(category,[]):
                claim(p['id'])
                pos = p.get('pos', p.get('corner'))
                require(xy(pos), 'Invalid point '+p['id'])
                if not p.get('parent'):
                    require(inside(pos,rect), 'Placement outside its owning region '+p['id'])
                if 'supply' in p:
                    require(isinstance(p['supply'],list), 'Invalid inventory '+p['id'])
                if category == 'homes':
                    require(p.get('sections',[{}]), 'Empty home')
                    require(p['form'] in ('walk','court','step','gate','gallery','arcade'), 'Unknown home '+p['id'])
                    if p['form']=='arcade': check_arcade(p)
                    for i, section in enumerate(p.get('sections',[{}])):
                        if 'sections' in p:
                            require(section.get('unit'), 'Section needs a name')
                        if i: claim(p['id']+'_'+str(section['unit']))
                        if p['form']=='arcade': continue
                        floors = section.get('floors',p.get('floors',4))
                        west = section.get('west',p.get('west',floors))
                        require(1 <= west <= floors <= 7, 'Invalid height '+p['id'])
                        check_flats(section.get('flats',p.get('flats',{})), west, floors)
                if category == 'shops':
                    w,h = p['size']
                    trade = ('books','flowers','hardware','corner','diner','chemist','fashion','grocery').index(p['trade'])
                    require([48,48,48,48,82,54,62,96][trade]<=w<=152 and
                            [80,80,80,80,103,80,86,103][trade]<=h<=176, 'Shop does not fit '+p['id'])
                    shape = p.get('shape','full')
                    require(shape in ('full','bay','elbow','bevel'), 'Invalid shop shape')
                    if shape in ('elbow','bevel'):
                        require(w>=76 and trade not in (4,7), 'Unsupported shop shape')
                if category=='objects':
                    require(not any('scale' in s for s in p), 'Unknown scale key')
                    require(not p.get('asset','').startswith('raw/'), 'Raw sheets cannot be placed '+p['id'])
        for barrier in region.get('barriers',[]):
            require(len(barrier)==4 and min(barrier[2:])>0,'Invalid barrier in '+key)
    for npc in level.get('residents',[]):
        claim(npc['id'])
        require(xy(npc['pos']) and any(inside(npc['pos'],r) for r in regions), 'Invalid resident')
    for k in ('rv','spawn'):
        require(xy(level[k]) and any(inside(level[k],r) for r in regions), 'Invalid spawn '+k)
    if 'east_court' in level:
        start = level['east_court']
        require(xy(start.get('spawn')) and any(inside(start['spawn'],r) for r in regions), 'Invalid east entry')
        require(len(start.get('view',[]))==3 and all(type(x) in (float,int) for x in start['view'])
                and start['view'][1]>0 and 0<=start['view'][2]<24, 'Invalid east view')
    for layer in doc.get('terrain',{}).get('layers',[]):
        if 'lanes' in layer:
            span = layer['rect'][2 if layer.get('axis')=='y' else 3]
            require(span>=57*layer['lanes'], 'Narrow road '+layer['id'])
    for key, fingerprint_ in (locks or {}).items():
        require(fingerprint(doc,key)==fingerprint_, 'Locked placement changed: '+key)
    return len(seen)


def source(base, rel):
    path = (base.parent / rel).resolve()
    require(path.is_relative_to(base.parent) and path.suffix == '.json' and path != base,
            'Expected a JSON source beneath '+str(base.parent))
    return path


def ground_receipt(path):
    """Check the authoring inputs and their output in a stdlib-only runtime."""
    level = read(path)
    tiled = [r for r in level['regions'] if 'art' in r]
    key = lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
    payload = {
        'ground':digest(read(source(path, level['terrain']))),
        'rects':{r['id']:r['rect'] for r in tiled},
        'tiles':{r['art']:key(path.parent / r['art']) for r in tiled},
        'palette':{p.name:key(p) for p in sorted((ROOT/'assets/sprites/terrain').glob('*.png'))},
        'source':key(ROOT/'assets/sprites/ground_district.png'),
        'painter':hashlib.sha256((ROOT/'tools/hand_ground.py').read_text(encoding='utf8').encode('utf8')).hexdigest(),
    }
    return payload


def check_paint(path):
    if 'terrain' not in read(path): return
    target = path.with_suffix('.ground.json')
    require(target.is_file() and read(target)==ground_receipt(path),
            'Terrain is stale. Rebuild with tools/hand_ground.py '+str(path))


def load(path):
    level = read(path)
    regions = {r['id']:read(source(path, r['file'])) if 'file' in r else {'id':r['id']}
               for r in level['regions']}
    doc = dict(level=level, regions=regions)
    if 'terrain' in level:
        doc['terrain'] = read(source(path, level['terrain']))
    return doc


def save_snapshot(folder, name, doc):
    require(NAME.fullmatch(name), 'Use English letters, numbers, hyphens or _')
    packet = dict(format=1, sha256=digest(doc), document=doc)
    folder.mkdir(parents=True, exist_ok=True)
    dest = folder / (name + '.json')
    # Snapshots are append-only. Never replace a previous one.
    with dest.open('x', encoding='utf8', newline='\n') as f:
        f.write(json.dumps(packet, indent=2, ensure_ascii=False) + '\n')
    print('snapshot', dest, packet['sha256'][:16])


def get_snapshot(folder, name, level_id):
    require(NAME.fullmatch(name), 'Invalid revision name')
    packet = read(folder / (name + '.json'))
    doc = packet['document']
    require(packet['format']==1 and packet['sha256']==digest(doc), 'Snapshot checksum failed')
    require(doc['level']['id']==level_id, 'This revision belongs to a different level')
    return doc


def restore(current, old, target):
    updated = copy.deepcopy(current)
    key, _, obj = target.partition('/')
    if key == '@terrain':
        require(not obj and 'terrain' in current and 'terrain' in old, 'Missing terrain')
        updated['terrain'] = old['terrain']
    elif key == '@entry':
        require(not obj and current['level']['regions']==old['level']['regions']
                and current['level'].get('terrain')==old['level'].get('terrain'),
                'Site boundaries or files changed. Resolve them in the level descriptor first.')
        updated['level'] = old['level']
    else:
        require(key in current['regions'] and key in old['regions'], 'Unknown region '+key)
        region = updated['regions'][key]
        past = old['regions'][key]
        if not obj:
            updated['regions'][key] = past
        else:
            require(NAME.fullmatch(obj), 'Invalid object ID')
            now, then = index(current).get(target), index(old).get(target)
            require(now or then, 'No such placement '+target)
            if now and then and now[0] == then[0]:
                rows = region[now[0]]
                rows[rows.index(now[1])] = then[1]
            else:
                if now:
                    region[now[0]].remove(now[1])
                if then:
                    group, value = then
                    rows = region.setdefault(group,[])
                    # Restore relative to the next surviving sibling, preserving
                    # edits to the rest of the list and its parent-before-child order.
                    siblings = past[group]
                    later = {n['id'] for n in siblings[siblings.index(value)+1:]}
                    at = next((i for i,n in enumerate(rows) if n['id'] in later),len(rows))
                    rows.insert(at,value)
    return updated


def cli():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--level', type=Path, default=ROOT/'levels/courtyard.json')
    parser.add_argument('--history', type=Path, default=Path.home()/'mini-diorama-backups'/'hand-history')
    cmds = parser.add_subparsers(dest='cmd', required=True)
    cmds.add_parser('check')
    cmds.add_parser('list')
    for name in ('lock','unlock'):
        cmds.add_parser(name).add_argument('target')
    for name in ('snapshot','diff','restore'):
        p = cmds.add_parser(name)
        p.add_argument('revision')
    p.add_argument('target', help='region, region/id, @entry or @terrain')
    p.add_argument('--apply', action='store_true', help='back up and write, default is preview only')
    args = parser.parse_args()
    path = args.level.resolve()
    current = load(path)
    guard = path.with_suffix('.locks.json')
    locks = read(guard) if guard.exists() else {}
    key = current['level']['id']
    require(NAME.fullmatch(key), 'Invalid level ID')
    folder = args.history / key
    if args.cmd == 'check':
        count = validate(current, locks)
        check_paint(path)
        print('PASS',key,count,'unique IDs,',len(locks),'locked,',digest(current)[:16])
    elif args.cmd == 'list':
        for name in index(current):
            print('*' if name in locks else ' ',name)
    elif args.cmd in ('lock','unlock'):
        target = args.target
        if args.cmd == 'unlock':
            require(target in locks, 'Lock not present')
            del locks[target]
        else:
            validate(current, locks)
            require(target not in locks, 'Lock already present')
            locks[target] = fingerprint(current,target)
        write(guard, locks)
        print(args.cmd, target)
    elif args.cmd == 'snapshot':
        validate(current,locks)
        save_snapshot(folder,args.revision,current)
    else:
        previous = get_snapshot(folder,args.revision,key)
        if args.cmd == 'diff':
            edits = changes(previous,current)
        else:
            result = restore(current,previous,args.target)
            edits = changes(current,result)
            validate(result,locks)
        for symbol, name in edits:
            print(symbol,name)
        if args.cmd == 'restore' and edits:
            if not args.apply:
                print('preview only, use --apply to write')
                return
            region = args.target.partition('/')[0]
            if region=='@entry':
                file, body = path, result['level']
            elif region=='@terrain':
                file, body = source(path,current['level']['terrain']), result['terrain']
            else:
                slot = next(v for v in current['level']['regions'] if v['id']==region)
                file, body = source(path,slot['file']), result['regions'][region]
            require(load(path)==current, 'Files changed during preview')
            save_snapshot(folder,'before_'+datetime.now(timezone.utc).strftime('%Y%m%d_%H%M%S_%f'),current)
            write(file,body,not region.startswith('@'))
            require(load(path)==result, 'Verify write failed')
            print('restored',file)
            if region=='@terrain':
                print('Rebake using tools/hand_ground.py, then import in Godot.')


if __name__ == '__main__':
    try:
        cli()
    except (OSError, ValueError, KeyError, TypeError, IndexError, AttributeError) as e:
        sys.exit('hand_level: '+str(e))
