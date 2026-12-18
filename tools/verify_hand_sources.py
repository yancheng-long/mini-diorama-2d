"""Source-only guard for named revisions and authored content, no Godot or art tools needed."""
from pathlib import Path
import contextlib
import copy
import io
import sys
import tempfile
import hand_level as h


def main():
    root = h.ROOT / 'levels'
    for filename in ('blank.json','courtyard.json'):
        level = root / filename
        guards = level.with_suffix('.locks.json')
        doc = h.load(level)
        h.check_paint(level)
        n = h.validate(doc, h.read(guards) if guards.exists() else {})
        print('PASS', doc['level']['id'], n, 'unique placement, building or resident IDs')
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
