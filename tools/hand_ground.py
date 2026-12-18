"""Bake one pixel per world unit. The brief supplies every footprint and path.
Only the small-scale stone/grain pattern is a function of the world coordinate.
Run from anywhere with python tools/hand_ground.py levels/courtyard.json.
"""
import argparse
from pathlib import Path
import json
import math
import numpy as np
from PIL import Image, ImageDraw
from hand_level import ground_receipt, check_paint, write as write_json

ROOT = Path(__file__).resolve().parents[1]
SWATCHES = ROOT / 'assets/sprites/terrain'
WATER = 251
PLAIN = 255


def salt(x,y):
    """Integer cell hash. The same point on either side of a seam always agrees."""
    a = np.asarray(x,dtype=np.int64)*1597334677 ^ np.asarray(y,dtype=np.int64)*3812015801
    a = (a ^ (a>>16)) * 2246822519 & 0xffffffff
    return ((a ^ (a>>13)) & 65535).astype(np.float32)/65535


def field(x,y,span):
    u,v=x//span,y//span
    a,b=(x%span/span).astype(np.float32),(y%span/span).astype(np.float32)
    a,b=a*a*(3-2*a),b*b*(3-2*b)
    return (salt(u,v)*(1-a)+salt(u+1,v)*a)*(1-b)+(salt(u,v+1)*(1-a)+salt(u+1,v+1)*a)*b


def pattern(x,y):
    return field(x,y,23)*.46+field(x+143,y-71,8)*.26+field(x,y,3)*.14+salt(x,y)*.14


def rgb(v):
    return np.clip(v,0,255).astype(np.uint8)


def materials():
    # Keep the project's original swatches and scale. No scaling or resampling.
    src=np.asarray(Image.open(ROOT/'assets/sprites/ground_district.png').convert('RGB'))
    chips={'concrete':src[:240,:240], 'slab':src[396:420,:192],
           'asphalt':np.concatenate([src[433:473,24+i*91:264+i*91] for i in range(4)])}
    y,x=np.indices((192,192))
    grain=salt(x,y)
    clump=field(x,y,8)
    hue=field(x+198,y,24)
    def tint(base,lum):
        return rgb(np.array(base)+lum[...,None])
    moss=clump*27+hue*30+grain*22-39
    grass=tint((89,115,58),moss)
    grass[grain>.966]=(146,151,77)
    grass[(salt(x,y+1)>.966)&(grain<.75)]=(119,142,64)
    grass[(grain<.024)&(hue>.65)]=(203,175,91)
    chips['grass']=grass
    dirt=tint((133,103,73),clump*18+hue*28+grain*21-34)
    dirt[grain>.962]=(162,136,100)
    dirt[grain<.044]=(94,79,60)
    chips['soil']=dirt
    gravel=tint((133,128,111),clump*20+grain*40-30)
    gravel[grain>.90]=(172,165,146)
    gravel[grain<.11]=(96,94,85)
    chips['gravel']=gravel
    for name,bx,by,color in [('brick',12,6,(153,105,81)), ('granite',16,12,(161,150,131)),
                              ('flag',24,16,(144,141,128)), ('pier',6,48,(133,91,55))]:
        tx=x+(y//by%2)*(bx//2) if name!='pier' else x
        ty=y if name!='pier' else y+(x//bx%3)*16
        face=salt(tx//bx,ty//by)
        lum=grain*11+face*23+hue*9-22
        lum[(tx%bx==0)|(ty%by==0)]-=30
        lum[(tx%bx==1)|(ty%by==1)]+=11
        if name=='pier':
            lum-=11*salt(tx,ty//8)
            lum[(tx%bx==2)&(ty%by==3)]-=43
        chips[name]=tint(color,lum)
    water=tint((36,100,113),grain*5+clump*7+hue*12-12)
    chips['water']=water
    chips['sand']=tint((184,158,115),grain*22+clump*18-20)
    return chips


def sample(chips,name,x,y):
    c=chips[name]
    return c[y%c.shape[0],x%c.shape[1]]


def patch_mask(x,y,distance,fade=0,coverage=1):
    if fade<=0 and coverage==1: return distance>=0
    noise=pattern(x,y)
    reach=distance/float(max(1,fade))+.5 if fade else (distance>=0).astype(np.float32)
    return (noise < np.minimum(np.clip(reach,0,1),coverage)) & (reach>0)


def sdf(x,y,layer):
    if 'rect' in layer:
        l,t,w,h=layer['rect']
        return np.minimum(np.minimum(x-l+.5,l+w-x-.5),np.minimum(y-t+.5,t+h-y-.5))
    if 'circle' in layer:
        cx,cy,r=layer['circle']
        return r-np.hypot(x-cx,y-cy)
    line=layer.get('brush')
    points=line or layer['polygon']
    inside=np.zeros(y.shape,bool)
    dist=np.full(x.shape,np.inf,np.float32)
    for (a,b),(c,d) in zip(points,points[1:]+([] if line else [points[0]])):
        dx,dy=c-a,d-b
        along=np.clip(((x-a)*dx+(y-b)*dy)/max(dx*dx+dy*dy,1),0,1)
        dist=np.minimum(dist,np.hypot(x-a-dx*along,y-b-dy*along))
        if dy: inside^=((b>y)!=(d>y))&(x<(y-b)*dx/dy+a)
    return float(layer.get('width',10))*.5-dist if line else np.where(inside,dist,-dist)


def limits(layer):
    if 'rect' in layer: return layer['rect']
    if 'circle' in layer:
        x,y,r=layer['circle']
        return [x-r,y-r,r*2+1,r*2+1]
    pts=layer.get('brush') or layer['polygon']
    x,y=zip(*pts)
    pad=math.ceil(layer.get('width',0)/2)
    return [min(x)-pad,min(y)-pad,max(x)-min(x)+2*pad+1,max(y)-min(y)+2*pad+1]


class Paint:
    def __init__(self,rect,chips):
        self.x,self.y,self.w,self.h=rect
        self.chips=chips
        self.im=np.zeros((self.h,self.w,4),np.uint8)

    def coords(self,rect,pad=0):
        x,y,w,h=rect
        x0=max(self.x,math.floor(x-pad));x1=min(self.x+self.w,math.ceil(x+w+pad))
        y0=max(self.y,math.floor(y-pad));y1=min(self.y+self.h,math.ceil(y+h+pad))
        if x0>=x1 or y0>=y1: return None,None,None
        py,px=np.mgrid[y0:y1,x0:x1]
        return self.im[y0-self.y:y1-self.y,x0-self.x:x1-self.x],px.astype(np.int32),py.astype(np.int32)

    def cover(self,op):
        fade=op.get('edge',0)
        target,x,y=self.coords(limits(op),fade)
        if target is None: return
        dist=sdf(x,y,op)
        mask=patch_mask(x,y,dist,fade,op.get('amount',1))
        mat=op['mat']
        a=sample(self.chips,mat,x,y)
        if mat=='water':
            # Water occupies the full selected pixels. A dark toe, irregular
            # reeds and wider colour falloff give the bank a real depth cue.
            d=np.clip(dist/45,0,1)
            falloff=np.sin(d*np.pi)*.16-np.maximum(0,1-4*d)*.43
            wave=field(x,y*4,37)*.13 + field(x,y*2,87)*.24
            tone=(wave+falloff-.17)[...,None]
            a=rgb(a*(1+tone)+np.stack([d*0,d*-4,d*7],axis=2))
            edge=(dist<12)&(pattern(x,y)>.61)
            a[edge]=sample(self.chips,'grass',x,y)[edge]*.69
        target[mask,:3]=a[mask]
        target[mask,3]=WATER if mat=='water' else PLAIN
        if op.get('reclaim',0):
            # 1..200 is a per-texel time of replacement. Zero years = original.
            k=pattern(x,y)/max(.001,op['reclaim'])
            cuts=rgb(np.minimum(200,k*199)+1)
            target[mask,3]=np.where(k[mask]<1,cuts[mask],PLAIN)

    def road(self,r):
        x,y,w,h=r['rect']
        vert=r.get('axis','x')=='y'
        length,span=(h,w) if vert else (w,h)
        lanes=r.get('lanes',2)
        assert span>=57*lanes, (r['id'],"vehicle corridor narrower than RV + 12u")
        gutter=span//2
        target,u,v=self.coords(r['rect'])
        if target is None:return
        land=sample(self.chips,'asphalt',u,v)
        a,b=(v-y,u-x) if vert else (u-x,v-y)
        grain=salt(u,v)
        p=field(u,v,17)*.11+field(u,v,67)*.18
        lane=span/lanes
        track=np.abs((b%lane)-lane*.5)
        worn=np.exp(-((track-15)/5)**2)*.13
        dist=np.minimum(b,span-b-1)
        strength=1.09+p-.15-worn-.19*np.exp(-dist/5)
        target[...,:3]=rgb(land*strength[...,None])
        target[...,3]=PLAIN
        white=(209,207,191)
        show=np.ones(u.shape,bool)
        for lo,hi in r.get('gaps',[]): show&=~((a>=lo)&(a<=hi))
        def strip(mask,col,scrape=.055):
            m=mask&(grain>scrape)&show
            target[m,:3]=rgb((.79+grain[m,None]*.21)*np.array(col))
        strip((dist>=3)&(dist<5),white)
        strip(dist<2,(37,40,43),0)
        if lanes>1:
            stripe=(np.abs(b-gutter-2)<1)|(np.abs(b-gutter+2)<1)
            strip(stripe,(208,166,69),.023)
            if lanes==4:strip(((b==gutter//2)|(b==gutter+gutter//2))&(a%42<21),white)
        if r.get('drains',True):
            strip((a%112<13)&(dist<5),(29,32,34),0)
            strip((a%112<13)&(a%2==0)&(dist<5),(92,89,82),0)
        if r.get('curb',True):
            for j in [0,span-1]:
                def rect(local,width):
                    return [x+local,y,width,h] if vert else [x,y+local,w,width]
                self.curb(rect(-4 if j==0 else span,4),vert,r.get('tactile',True),r['rect'])

    def curb(self,rect,vert,tactile,road):
        for k in range(2 if tactile else 1):
            r=rect.copy()
            if k:
                axis=0 if vert else 1
                r[axis]+=16 if rect[axis]>road[axis] else -16
                r[2+axis]=4
            target,x,y=self.coords(r)
            if target is None:continue
            along,cross=(y,x) if vert else (x,y)
            g=salt(x,y)
            if k:
                l=np.where((along%4==0)|(cross%2>0),-24,9)+g*15
                color=(192,155,69)
            else:
                l=np.where(along%19==0,-35,0)+np.where(cross%4==0,29,-8)+g*12
                color=(159,150,135)
            target[...,:3]=rgb(np.array(color)+l[...,None])
            target[...,3]=PLAIN

    def ink(self,op):
        # Transparent stamp is a selection, never a blend. Shape positions
        # are supplied by the brief. Wear is stable in world coordinates.
        x,y=op['at']
        kind=op['stamp']
        turns=op.get('turns',0)
        s=op.get('span',128)
        color=op.get('color','#d9d4bc')
        size={'crossing':(s+2,36),'arrow':(22,42),'cover':(24,24),'treewell':(26,26),
              'stall':(119,54),'grate':(26,16),'step':(s,20),'bed':(s,26)}[kind]
        im=Image.new('RGBA',size)
        pen=ImageDraw.Draw(im)
        if kind=='crossing':
            for i in range(4,s-5,10): pen.rectangle((i,2,i+5,22),fill=color)
            pen.rectangle((3,28,s//2-3,30),fill=color)
        elif kind=='arrow':
            pen.polygon([(10,1),(19,18),(12,14),(12,40),(8,40),(8,14),(1,18)],fill=color)
        elif kind=='cover':
            pen.ellipse((2,2,21,21),fill='#4a4946',outline='#8d8371',width=2)
            pen.ellipse((5,5,18,18),outline='#222932')
            for i in range(8,17,3):
                pen.line((8,i,15,i),fill='#6c6b5f')
                pen.point((i,10),fill='#252b2f')
        elif kind=='treewell':
            pen.rectangle((1,1,24,24),fill='#694f37',outline='#514d40')
            pen.rectangle((2,2,23,23),outline='#b8ac91',width=2)
            pen.rectangle((4,4,21,21),fill='#393e30',outline='#7b7959')
            for i in range(6,22,3):
                pen.line((4,i,21,i), fill='#696950')
                pen.line((i,4,i,21), fill='#565a43')
            pen.ellipse((7,7,18,18),fill='#4d402b')
        elif kind=='stall':
            pen.line([(0,53),(0,0),(118,0),(118,53)],width=2,fill=color)
            for i in range(0,118,11):pen.line((i,53,i+4,53),fill=color)
            pen.rectangle((7,8,10,20),fill='#d89d4d')
            pen.rectangle((7,33,10,45),fill='#d89d4d')
        elif kind=='grate':
            pen.rectangle((0,2,25,13),fill='#363b39',outline='#191f21')
            for i in range(2,25,3):pen.line((i,3,i,12),fill='#777469')
        elif kind=='step':
            for j in range(0,20,4):
                pen.rectangle((0,j,s,j+3),fill='#a1937a')
                pen.line((0,j,s,j),fill='#caba99')
                pen.line((0,j+3,s,j+3),fill='#585341')
        elif kind=='bed':
            pen.rectangle((0,0,s-1,25),fill='#564e34',outline='#92846a',width=2)
            pen.line((0,0,s,0),fill='#cebd9e')
        if turns: im=im.rotate(turns*90,expand=True)
        rect=[x-im.width//2,y-im.height//2,im.width,im.height]
        target,px,py=self.coords(rect)
        if target is None: return
        v=np.asarray(im)[py-rect[1],px-rect[0]]
        mark=salt(px,py)
        show=(v[...,3]>0)&(mark>op.get('chips',.09 if kind in ('crossing','arrow','stall') else 0))
        target[show,:3]=rgb(v[show,:3]*(.81+mark[show,None]*.22))
        target[show,3]=PLAIN

    def layers(self,ops):
        for op in ops:
            if 'mat' in op:
                self.cover(op)
            elif 'lanes' in op:
                self.road(op)
            elif 'stamp' in op:
                for pt in op.get('points',[op.get('at')]):
                    self.ink(dict(op,at=pt))
            else:
                raise ValueError(op)
        if not (self.im[...,3]>0).all(): raise ValueError("missing ground under a district")


def load(path):
    return json.loads(path.read_text(encoding='utf8'))


def bake(path,check=False):
    level=load(path)
    settings=load(path.parent/level['terrain'])
    chips=materials()
    written=[]
    def write(file,pixels):
        if check:
            if not file.exists() or not np.array_equal(np.asarray(Image.open(file)),pixels):
                raise ValueError(f"Stale or missing ground tile {file}")
        else:
            file.parent.mkdir(exist_ok=True,parents=True)
            Image.fromarray(pixels).save(file,compress_level=3)
        written.append(file)
    for name,chip in chips.items():
        write(SWATCHES/(name+'.png'),chip)
    for region in level['regions']:
        x,y,w,h=region['rect']
        if not region.get('art'):continue
        # Two pixels of neighbouring paint for the renderer's bevel taps.
        brush=Paint([x-2,y-2,w+4,h+4],chips)
        brush.layers([dict(mat=settings['base'],rect=[x-2,y-2,w+4,h+4])]+settings['layers'])
        write(path.parent/region['art'],brush.im)
        print(region['id'],w,h)
    path=path.resolve()
    if check: check_paint(path)
    else: write_json(path.with_suffix('.ground.json'),ground_receipt(path))
    print('PASS terrain',len(written),'images')


if __name__=='__main__':
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument("level",type=Path)
    ap.add_argument("--check",action="store_true")
    a=ap.parse_args()
    bake(a.level,a.check)
