"""Bake local sprite strips from the standalone art library. No runtime map inputs.
Usage: python tools/bake_street_stock.py PATH_TO_ART
"""
import argparse
import json
from pathlib import Path
import sys

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / 'assets/sprites/street'
# Frame masks at the foot, in world units. Tall arms and canopies are not solid.
SIZES = {
    'lamp': (7, 7), 'city_lamp': (5, 5), 'city_walklamp': (6, 6),
    'city_signal': (6, 6), 'junction': (7, 7), 'wayfinding': (7, 7),
    'city_buspost': (7, 7), 'cablepost': (7, 7), 'city_bollard': (5, 5),
    'city_bin': (20, 9), 'city_cone': (6, 6), 'city_bench': (26, 10),
    'city_fence': (30, 4), 'city_railing': (41, 5), 'cycle': (24, 8),
    'city_hedge': (27, 14), 'city_planter': (28, 14), 'city_azalea': (28, 14),
    'shelter': (80, 12), 'eaststop': (80, 12), 'pot': (12, 12),
    'herb0': (19, 10), 'herb1': (19, 10), 'menu': (12, 9),
    'packet': (25, 14), 'market': (34, 23), 'city_coffee': (59, 38),
    'city_bus': (138, 30), 'city_fountain': (99, 99), 'city_jets': (99, 99),
    'clock': (46, 46), 'sign_quay': (7, 7), 'sign_pier': (7, 7),
}
GROUPS = {
    'tree': 'tree0 tree1 tree2 tree3 tree4 tree5 tree6 tree_plane tree_camphor tree_laurel tree_ginkgo tree_blossom tree_elm',
    'plant': 'bush0 bush1 bush2 bush3 herb0 herb1 city_planter city_hedge city_azalea pot',
    'seat': 'bench city_bench', 'cycle': 'cycle cycle_gold cycle_blue',
    'works': 'barrier bollard city_bollard city_cone', 'utility': 'city_bin city_box cablepost',
    'guard': 'city_fence city_railing', 'junction': 'city_signal junction wayfinding sign_quay sign_pier',
    'lamp': 'lamp city_lamp city_walklamp', 'stop': 'city_buspost shelter eaststop',
    'stall': 'kiosk city_coffee market', 'trade': 'menu letterbox packet',
    'car': 'city_red city_indigo city_pearl city_taxi city_minivan', 'bus': 'city_bus',
    'square': 'city_fountain city_jets clock sign_port sign_wharf',
}
# These are family separation distances, not radii.
SPACING = dict(tree=68, plant=16, seat=65, cycle=23, works=18, utility=60,
               guard=32, junction=35, lamp=140, stop=80, stall=84,
               trade=30, car=30, bus=170, square=200)
NAMES = {'浦东': '公交', '浦东公交': '城市公交', '东泰路世纪大道': '环城快线',
         '鹭津桥': '商业街', '渡口路': '中心路', '鹭 津 邮 局': '城 市 邮 局',
         '滨河路': '社区路', '码头路': '商业街', '鹭津渡口': '社区公园', '滨河码头': '街心花园'}
TITLES = {'sign_quay':'社区路牌', 'sign_pier':'商业街路牌', 'sign_port':'社区公园石牌',
          'sign_wharf':'街心花园石牌', 'city_jets':'广场高喷泉'}


def coord(x):
    return str(round(float(x), 3)).removesuffix('.0')


def vec(*values):
    return 'Vector' + str(len(values)) + '(' + ','.join(map(coord, values)) + ')'


def bounds(mask):
    z, y, x = np.where(mask)
    return np.array([x.min(), y.min(), z.min()]), np.array([x.max()+1, y.max()+1, z.max()+1])


def strip(name, family, volume, entry):
    cells = volume.v
    if name == 'lamp':
        # The standard arm points towards the carriageway along local +X.
        cells = np.rot90(cells, 1, axes=(1, 2))
    occupied = cells[..., 3] != 0
    lo, hi = bounds(occupied)
    x, y = lo[:2]
    u, v, n = hi
    pivot = (lo + hi) / 2
    if family in ('tree', 'lamp', 'junction') or name in ('city_buspost', 'cablepost'):
        base = bounds(occupied[:5])
        pivot = (base[0] + base[1]) / 2
    if name in ('shelter', 'eaststop'):
        # Back, seat and posts fit the curb. Only the high canopy projects
        # above the walk, beginning at layer 27 (over the 24-layer actor).
        base = bounds(occupied[:27])
        assert base[1][1] - base[0][1] <= 12
        pivot = (base[0] + base[1]) / 2
    offset = ((lo + hi) / 2 - pivot)[:2]
    crop = cells[:n, y:v, x:u]
    # Tall landmarks use consecutive atlas rows at the same foot anchor.
    tiers = (n*(u-x)+8191)//8192
    assert n % tiers == 0
    n //= tiers
    atlas = crop.reshape(tiers, n, v-y, u-x, 4).transpose(0, 2, 1, 3, 4)
    Image.fromarray(atlas.reshape(tiers*(v-y), n*(u-x), 4)).save(OUT/(name+'.png'), compress_level=7)
    size = SIZES.get(name, entry['footprint_hint'])
    if family == 'tree':
        size = (8, 8)
    elif family == 'car':
        size = (61, 25)
    elif name.startswith('bush'):
        size = (u-x, v-y)
    assert size and min(size) > 0, name
    fields = [f'"name":"{TITLES.get(name, entry["title_zh"])}"', f'"role":"{family}"',
              f'"tex":preload("res://assets/sprites/street/{name}.png")',
              f'"slices":{n}', f'"col_size":{vec(*size)}']
    if tiers > 1:
        fields.append(f'"tiers":{tiers}')
    if offset.any():
        fields.append(f'"offset":{vec(*offset)}')
    if family in ('junction', 'stop', 'lamp'):
        # First projecting slice of a sign, lamp arm or canopy. Occupancy
        # and sight lines require two different rectangles for these.
        for level, mask in enumerate(occupied):
            yy, xx = np.where(mask)
            if len(xx) and (np.ptp(xx)+1 > size[0]+2 or np.ptp(yy)+1 > size[1]+2):
                fields.append(f'"canopy_from":{level}')
                break
    if family == 'lamp':
        z, by, bx = np.where(cells[..., 3] == 160)
        bulb = vec(bx.mean()+.5-pivot[0], by.mean()+.5-pivot[1], z.mean())
        fields.append(f'"bulb":{bulb}')
    if family == 'tree':
        fields.append(f'"crown":{coord(max(u-x,v-y)*.44)}')
    return '\t"'+name+'": {'+', '.join(fields)+'},'


# Build to the existing locked buildings' envelopes. Enterable buildings only
# consume individual fittings and finishes, never a second set of walls.
STYLES = {'villa': 'blue terrace ware lane red', 'shophouse': 'post cafe records studio closed'}
TRADES = ['旧书店', '花店', '五金店', '便利店', '餐厅', '药店', '服装店', '超市']


def sheet(name, cells):
    n, h, w, _ = cells.shape
    assert w*n <= 8192 and (cells[..., 3] != 0).any()
    Image.fromarray(cells.transpose(1, 0, 2, 3).reshape(h, w*n, 4)).save(OUT/(name+'.png'), compress_level=7)
    return f'"res://assets/sprites/street/{name}.png"'


def frontage(kit, kind, style):
    import houses
    from dataclasses import replace
    w, h, layers = (106, 86, 28) if kind == 'villa' else (112, 82, 26)
    p = kit.plan(72, 'street', style, w, h)
    # Retain the original locked door. A single bay puts the second mullion
    # at local x=-1. Use the left return for a recessed display window.
    def single_shop(b, x, y, width, c, title, stripe, closed):
        left = b.w//2-30
        assert x < left and left+76 <= x+width
        houses.shop(b, left, y, 76, c, title, stripe, closed)
        houses.window(b, b.v, x+4, y, 9, left-x-8, 14, False, houses.LIME)
        if not closed:
            # The transom, stile and handles survive direct sun and the
            # warm window light. Keep the single original threshold.
            door = left+21
            b.box(door,y+6,4,door+15,y+6,6,c)
            b.box(door,y+6,17,door+15,y+6,17,c)
            b.box(door+7,y+6,5,door+8,y+6,21,houses.IRON)
            for handle in (door+6,door+9):
                b.box(handle,y+7,9,handle,y+7,14,houses.LIME)

    class Fitted(kit.Plan):
        def component(self, name):
            return single_shop if name == 'shop' else super().component(name)

    p = replace(Fitted(**vars(p)), floors=3, pitch=30, door=1, balcony=p.balcony % 3,
                slope=18, roof=houses.SPECS[style][5], shops=p.shops[:1])
    cells = p.volume().v
    if style == 'closed':
        unlit = np.isin(cells[...,3], [128,160,192])
        cells[unlit,:3] = cells[unlit,:3]*.66
        cells[unlit,3] = 255
    # Side-by-side blocks have narrow party walls. Keep the front depth,
    # but do not let the neighbours' balconies project through one another.
    cells[:, :, :10] = 0
    cells[:, :, -10:] = 0
    floor = np.delete(cells[:38], [6, 8], axis=0)
    mid = np.delete(cells[38:76], [2, 4, 7, 12, 15, 31], axis=0)
    upper = np.delete(cells[76:114], [2, 4, 7, 12, 15, 31], axis=0)
    top = cells[114:]
    height = bounds(top[..., 3] != 0)[1][2]
    if height > layers:
        # Keep both complete ridge caps and chimney pots at their native width.
        top = top[np.rint(np.linspace(0, height-1, layers)).astype(int)]
    else:
        top = top[:layers]
    # The original tile material takes optical alpha, unlike wall fittings.
    a = top[..., 3]
    a[:] = np.where(a == 224, 159, np.where(a == 0, 0, 255))
    parts = [('base',floor),('mid',mid),('upper',upper),('roof',top)]
    fields = [f'"{k}":'+sheet(style+'_'+k, v) for k,v in parts]
    if kind == 'shophouse' and style != 'closed':
        z, y, x = np.where(floor[...,3] == 160)
        lamps = []
        for side in (x < floor.shape[2]/2, x >= floor.shape[2]/2):
            assert side.any()
            lamps.append(vec(x[side].mean()+1.5-floor.shape[2]/2,
                             y[side].mean()+.5-floor.shape[1]/2-36, z[side].mean()))
        fields.append('"lights":['+', '.join(lamps)+']')
    return '{"style":"'+style+'", "flat":'+str(not p.roof).lower()+', '+', '.join(fields)+'}'


def lettering():
    from pixels import letters
    # This atlas is only read at shop creation. Avoid a font dependency in
    # the per-world content pipeline. Match the trade, even on a narrow bay.
    atlas = Image.new('RGBA', (36, len(TRADES)*9))
    widths = []
    for i, word in enumerate(TRADES):
        glyph = letters(word, 36, title=False)
        width = min(36, round(glyph.width*9/glyph.height))
        widths.append(width)
        mask = glyph.resize((width, 9), Image.Resampling.LANCZOS).point(lambda p: 255 if p >= 65 else 0)
        atlas.paste((255,255,255,255), (0, i*9, width, (i+1)*9), mask)
    atlas.save(OUT/'lettering.png')
    return widths


def fittings(kit):
    import houses
    from pixels import Volume
    unit = Volume(10, 4, 9)
    houses.condensor(unit.v, 0, -1, 3)
    yield 'cooler', unit.v
    for i, seed in enumerate([1, 2]):
        porch = Volume(24, 9, 15, seed)
        houses.balcony(porch, porch.v, 1, -1, 2, 22)
        yield 'porch'+str(i), porch.v
    vine = kit.art('vine').v
    lo, hi = bounds(vine[...,3] != 0)
    # One spill over a sill without hanging into the unit downstairs.
    yield 'ivy', vine[hi[2]-19:hi[2],lo[1]:hi[1],lo[0]:hi[0]]


def architecture(kit, catalog):
    gd = ['# Generated by tools/bake_street_stock.py. Geometry belongs to BuildingCatalog and SlabPlan.',
          'extends RefCounted', '', 'const FRONTS := {']
    for kind, styles in STYLES.items():
        gd.append(f'\t"{kind}": [')
        gd.extend('\t\t'+frontage(kit, kind, s)+',' for s in styles.split())
        gd.append('\t],')
    gd.extend(['}', '', 'const FITTINGS := {'])
    for name,cells in fittings(kit):
        n, h, w, _ = cells.shape
        gd.append(f'\t"{name}": {{"tex":preload({sheet(name,cells)}), "size":{vec(w,h,n)}}},')
    gd.extend(['}', '', 'const LETTER_WIDTHS := '+str(lettering()), 'const FINISHES := {'])
    # Preserve the usable attributes of the standalone exterior designs. A
    # storefront/wing can sample these without inheriting any street or lot.
    for style in sorted({e['recipe'] for e in catalog.values() if 'plan' in e}):
        gd.append(f'\t"{style}": [')
        for e in catalog.values():
            if e.get('recipe') != style or 'plan' not in e:
                continue
            p = e['plan']
            tone = bytes(p['color'][:3]).hex()
            trim = p['roof'] or '758085'
            gd.append(f'\t\t[Color("{tone}"),Color("{trim}"),{p["pitch"]},{p["balcony"]}], # {e["id"]}')
        gd.append('\t],')
    gd.extend(['}', ''])
    (ROOT/'scripts/street_finishes.gd').write_text('\n'.join(gd), encoding='utf8', newline='\n')


def bake(art):
    sys.dont_write_bytecode = True
    sys.path.insert(0, str(art / 'tools/river_art'))
    import kit
    import street_stock  # registers the expansion recipes
    from pixels import Volume
    source = json.loads((art/'catalog.json').read_text(encoding='utf8'))
    catalog = {e['id']: e for e in source['stacks']}
    assert source['units_per_metre'] == 12 and source['slice_step'] == .85
    sign = Volume.sign
    def local_sign(self, word, *args, **kwargs):
        return sign(self, NAMES.get(word, word), *args, **kwargs)
    Volume.sign = local_sign
    OUT.mkdir(exist_ok=True, parents=True)
    architecture(kit, catalog)
    gd = ['# Generated by tools/bake_street_stock.py. Offsets are relative to the foot, not the PNG centre.',
          'extends RefCounted', '', 'const SPACING := '+json.dumps(SPACING), 'const MODELS := {']
    for family, keys in GROUPS.items():
        for key in keys.split():
            volume = kit.art(key)
            if key == 'city_jets':
                # Jets are an attachment in the art library. Seat them in a
                # basin and limit the rise over a small neighbourhood plaza.
                water = volume.v
                volume = Volume(100,100,60)
                volume.v[:10] = kit.art('city_fountain').v[:10]
                for z, layer in enumerate(water[:118]):
                    mask = layer[...,3] > 0
                    volume.v[z//2+1][mask] = layer[mask]
            gd.append(strip(key, family, volume, catalog[key]))
    gd.extend(['}', ''])
    (ROOT/'scripts/street_stock.gd').write_text('\n'.join(gd), encoding='utf8', newline='\n')
    print('Baked', len(gd)-7, 'street props')


if __name__ == '__main__':
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument('art', type=Path)
    bake(args.parse_args().art.resolve())
