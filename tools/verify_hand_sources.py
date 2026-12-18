"""Source-only guard for named revisions and authored content, no Godot or art tools needed."""
from pathlib import Path
import contextlib
import copy
import io
import re
import sys
import tempfile
import hand_level as h


def check_entrypoints(root):
    project = (root / 'project.godot').read_text(encoding='utf8')
    assert 'run/main_scene="res://main.tscn"' in project, 'Default scene changed'
    for scene in ('main.tscn', 'levels/blank.tscn', 'levels/courtyard.tscn', 'levels/library.tscn'):
        assert (root / scene).is_file(), scene
    folder = root / 'tools' / 'visual'

    def links(name):
        page = (folder / name).read_text(encoding='utf8')
        return set(re.findall(r"""<a\s+[^>]*?href=["']([^"']+)["']""", page, re.I))

    pages = {p.name for p in folder.glob('*.html')} - {'index.html'}
    required = {'lane-plan.html', 'paving-to-meadow.html', 'street-level-assembly.html'}
    assert required <= pages, f'Missing tools: {required - pages}'
    listed = links('index.html')
    assert pages <= listed, f'Unlisted tools: {pages - listed}'
    for page in pages:
        assert 'index.html' in links(page), f'Missing return link in {page}'
    print('PASS scene entrypoints and offline tool navigation', len(pages))


def main():
    check_entrypoints(h.ROOT)
    root = h.ROOT / 'levels'
    for filename in ('blank.json','courtyard.json'):
        level = root / filename
        guards = level.with_suffix('.locks.json')
        doc = h.load(level)
        h.check_paint(level)
        n = h.validate(doc, h.read(guards) if guards.exists() else {})
        print('PASS', doc['level']['id'], n, 'unique placement, building or resident IDs')
    lot = doc['regions']['east']['homes'][0]
    for change, reason in [
        (lambda s:s[0].update(core=4),'Stair'),
        (lambda s:s[1].update(at=[100,18]),'Overlapping'),
        (lambda s:s[0].update(bays=[[3,170]]),'frontage'),
        (lambda s:s[1].update(flats={'403':{'style':3}}),'household'),
        (lambda s:s[1].update(flats={'401':{'supply':{'desk':[]}}}),'storage'),
        (lambda s:s[1].update(flats={'503':{}}),'apartment'),
        (lambda s:s[1].update(unit='1'),'section'),
    ]:
        case = copy.deepcopy(lot)
        change(case['sections'])
        try:
            h.check_arcade(case)
        except ValueError as e:
            assert reason in str(e), (reason,e)
        else:
            raise AssertionError(reason)
    print('PASS section boundaries, room count, 3-door floors and storage')
    # Bad overrides must fail before a snapshot can be taken or restored.
    examples = next(x for x in doc['regions']['compound']['homes'] if x['id']=='north')['flats']
    for change, message in [
        (lambda f: f.update({'601':{}}), 'Unknown apartment'),
        (lambda f: f['101']['interior']['decor'].update(density=1.1), 'Invalid decor settings'),
        (lambda f: f['101']['interior']['decor'].update(density=-.1), 'Invalid decor settings'),
        (lambda f: f['101']['interior']['decor'].update(max_count=-1), 'Invalid decor settings'),
        (lambda f: f['101']['interior']['decor'].update(max_count=0.5), 'Invalid decor settings'),
        (lambda f: f['101']['interior']['decor'].update(max_count=True), 'Invalid decor settings'),
        (lambda f: f['101']['interior']['decor'].update(variant='101'), 'Invalid decor settings'),
        (lambda f: f['101']['interior']['details']['meal'].update(room='living'), 'Expected one'),
        (lambda f: f['101']['interior']['details']['shirt'].update(angle=45), 'Invalid indoor pickup'),
        (lambda f: f['101']['interior']['details']['coat'].update(z=24), 'too high'),
        (lambda f: f['101']['interior']['furniture'].update(sofa={'remove':True}), 'Unavailable indoor anchor'),
        (lambda f: f['101']['interior']['furniture']['table'].update(angle=70), 'Invalid movable table'),
    ]:
        case = copy.deepcopy(examples)
        change(case)
        try:
            h.check_flats(case, 5, 6)
        except ValueError as e:
            assert message in str(e), (message, e)
        else:
            raise AssertionError(message)
    print('PASS indoor coordinates, supports, unit limits and pickup schema')
    with tempfile.TemporaryDirectory(prefix='hand_qa_') as temp:
        folder = Path(temp).resolve()
        path = folder / 'site.json'
        h.write(path, doc['level'])
        for tile in doc['level']['regions']:
            dest=folder/tile['art']
            dest.parent.mkdir(parents=True,exist_ok=True)
            dest.write_bytes((root/tile['art']).read_bytes())
        h.write(path.with_suffix('.ground.json'),h.ground_receipt(root/'courtyard.json'))
        h.write(folder/doc['level']['terrain'],doc['terrain'])
        files = {s['id']:folder/s['file'] for s in doc['level']['regions']}
        for name,file in files.items():
            h.write(file,doc['regions'][name],True)

        def run(*args, failure=None):
            prev = sys.argv
            sys.argv = ['hand_level','--level',str(path),'--history',str(folder/'history'),*args]
            try:
                with contextlib.redirect_stdout(io.StringIO()) as line:
                    h.cli()
                assert failure is None, args
                return line.getvalue()
            except (ValueError,OSError) as e:
                if failure is None: raise
                assert failure in str(e), (failure,str(e))
            finally:
                sys.argv = prev

        assert h.load(path) == doc
        run('snapshot','first')
        run('lock','compound/north_tag')
        region = copy.deepcopy(doc['regions']['compound'])
        home = next(p for p in region['homes'] if p['id']=='north')
        home['pos'][0]+=2
        h.write(files['compound'],region,True)
        run('check',failure='Locked placement changed')
        run('restore','first','compound/north','--apply')
        run('check')
        run('unlock','compound/north_tag')
        run('lock','compound/stove')
        region = h.read(files['compound'])
        flame = next(p for p in region['objects'] if p['id']=='stove')
        flame['pos'][0]+=11
        other = next(p for p in region['objects'] if p['id']=='gate_light')
        other['angle']=225
        h.write(files['compound'],region,True)
        run('check',failure='Locked placement changed')
        diff = run('diff','first')
        assert '~ compound/stove' in diff and '~ compound/gate_light' in diff
        old = files['compound'].read_bytes()
        assert 'preview only' in run('restore','first','compound/stove')
        assert files['compound'].read_bytes()==old
        run('restore','first','compound/stove','--apply')
        run('check')
        assert run('diff','first').strip()=='~ compound/gate_light'
        assert len(list((folder/'history'/'qinghe').glob('before_*.json')))==2
        run('restore','first','compound','--apply')
        assert h.load(path)==doc
        run('snapshot','../escape',failure='English letters')
        run('snapshot','first',failure='[Errno 17]')
        guard = folder/'history'/'qinghe'/'first.json'
        bad = h.read(guard)
        bad['document']['level']['spawn'][0]=998
        h.write(guard,bad)
        run('restore','first','compound','--apply',failure='checksum failed')
        assert h.load(path)==doc
        for kind, snippet in [('scale','scale'),('parent','parent')]:
            broken=copy.deepcopy(doc)
            broken['regions']['west']['objects'][0][kind]='oops'
            try: h.validate(broken)
            except ValueError as e: assert snippet in str(e)
            else: raise AssertionError('missing guard '+kind)
    print('PASS version checks, locks, inherited frames, local undo, automatic backups and tamper detection')


if __name__=='__main__':
    main()
