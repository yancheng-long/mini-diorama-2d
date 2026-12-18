"""Bring archived *sprites* into the library without any old city scene or map generator.

Usage: python tools/import_field_stock.py PATH_TO_ART
Original stock already available in the game is linked through its current ID.
Textures are copied verbatim. A tall sprite can be stored in multiple strips.
"""
import argparse
import hashlib
import json
from pathlib import Path
import ast
import shutil

ROOT = Path(__file__).resolve().parents[1]
TARGET = ROOT/'assets/sprites/field'


def import_stock(art):
    tree = ast.parse((ROOT/'tools/bake_street_stock.py').read_text(encoding='utf8'))
    recipe = {node.targets[0].id: ast.literal_eval(node.value) for node in tree.body
              if isinstance(node,ast.Assign) and isinstance(node.targets[0],ast.Name)
              and node.targets[0].id in ('GROUPS','STYLES')}
    existing = {key for group in recipe['GROUPS'].values() for key in group.split()}
    skins = {key for group in recipe['STYLES'].values() for key in group.split()}
    source = json.loads((art/'catalog.json').read_text(encoding='utf8'))
    assert source['units_per_metre'] == 12 and source['slice_step'] == .85
    stocks = {}
    TARGET.mkdir(parents=True, exist_ok=True)
    for s in source['stacks']:
        key = s['id']
        if s['origin']=='legacy' or key in existing:
            continue
        # Archive only the complete sprite strips, never a map position or layout seed.
        entry = dict(name=s['title_zh'], group=s['group'], role=s['role'], mount=s['mount'],
                     size=s['volume'], body=s['footprint_hint'] or [0,0], parts=[])
        # Strip offsets use the canvas pivot, placement uses the foundation centre.
        pivot = s['footprint_center_to_pivot']
        if any(pivot):
            entry['pivot'] = pivot
        if key in skins:
            entry['finish'] = key
        if s.get('plan'):
            entry['finish'] = s['plan']['style']
            entry['floors'] = s['plan']['floors']
        for strip in s['strips']:
            raw = art/strip['file']
            assert raw.resolve().is_relative_to(art.resolve()) and raw.suffix=='.png'
            assert hashlib.sha256(raw.read_bytes()).hexdigest() == strip['sha256']
            out = TARGET/raw.name
            if out.exists() and out.read_bytes() != raw.read_bytes():
                raise ValueError(f'Conflicting local sprite {out.name}')
            if not out.exists():
                shutil.copyfile(raw,out)
            entry['parts'].append([raw.name,strip['slice_count'],*strip['offset'],strip['z']])
        stocks[key] = entry
    index = ROOT/'assets/field_stock.json'
    index.write_text(json.dumps(stocks,ensure_ascii=False,indent=1)+'\n',encoding='utf8',newline='\n')
    print(len(stocks),'stock entries,',sum(len(s['parts']) for s in stocks.values()),'PNG strips')


if __name__ == '__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('art',type=Path)
    import_stock(parser.parse_args().art)
