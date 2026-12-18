"""Authoring checks for full-texel replacement and identical tile borders.

Requires the offline art dependencies used by hand_ground.py.
"""
import numpy as np
from PIL import Image
from hand_ground import ROOT, Paint, bake, load, materials, sample, PLAIN


def main():
    source=ROOT/'levels/courtyard.json'
    bake(source,True)
    chips=materials()
    ops=[dict(mat='brick',rect=[-128,-96,256,192]),
         dict(mat='soil',circle=[-14,24,82],edge=48,amount=.68),
         dict(mat='grass',brush=[[-120,28],[12,-41],[113,54]],width=50,edge=30,amount=.82)]
    whole=Paint([-128,-96,256,192],chips)
    whole.layers(ops)
    y,x=np.mgrid[-96:96,-128:128]
    colors=np.stack([sample(chips,m,x,y) for m in ['brick','grass','soil']])
    match=(colors==whole.im[None,...,:3]).all(-1)
    assert match.any(0).all() and match.sum((1,2)).min()>2000
    assert np.all(whole.im[...,3]==PLAIN)
    for rect in [[-105,-81,104,171],[-11,-81,121,171]]:
        piece=Paint(rect,chips)
        piece.layers(ops)
        x0,y0,w,h=rect
        assert np.array_equal(piece.im,whole.im[y0+96:y0+96+h,x0+128:x0+128+w])
    worn=Paint([-128,-96,256,192],chips)
    worn.layers([dict(ops[0],reclaim=.82)])
    threshold=worn.im[...,3]
    assert np.array_equal(worn.im[...,:3],colors[0])
    assert np.all((threshold>=1)&((threshold<=200)|(threshold==PLAIN)))
    counts=[int((threshold<=age*200).sum()) for age in [0,.25,.5,.75,1]]
    assert counts[0]==0 and all(a<b for a,b in zip(counts,counts[1:]))
    regions=sorted(load(source)['regions'],key=lambda x:x['rect'][0])
    for left,right in zip(regions,regions[1:]):
        a,b=[np.asarray(Image.open(source.parent/k['art'])) for k in (left,right)]
        assert np.array_equal(a[:,-4:],b[:,:4]), (left['id'],right['id'])
    print('PASS opaque material stamps, negative coordinates, four-pixel seams and thresholds',counts)


if __name__=='__main__':
    main()
