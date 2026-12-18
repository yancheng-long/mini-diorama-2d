"""Generate original Qinghe arcade voxel strips, one pixel per world unit.
Run with Python + Pillow, then tools/hand_index.py. No external artwork.
X grows along the street, Y faces the courtyard, Z goes up the sheet.
"""
from pathlib import Path
from random import Random
from math import sin, cos, hypot
import json
from PIL import Image, ImageColor

ROOT = Path(__file__).resolve().parents[1]/'assets'
OUT = ROOT/'sprites'
index = {}
rng = Random(4719)


def tint(c, k=0, a=None):
    if isinstance(c, str):
        c = ImageColor.getrgb('#'+c)
    return tuple(min(255, max(0, round(v+k))) for v in c[:3])+(a if a is not None else (c[3] if len(c)==4 else 255),)


class Sheet:
    def __init__(self, key, w, h, z, n):
        self.key, self.w, self.h, self.z, self.n = key,w,h,z,n
        self.im = Image.new('RGBA',(w*z,h*n))
        self.row = 0

    def at(self, row):
        self.row = row
        return self

    def box(self,x,y,z,w,h,d,c):
        assert x>=0 and y>=0 and z>=0 and x+w<=self.w and y+h<=self.h and z+d<=self.z, (self.key,self.row,x,y,z,w,h,d)
        if not w or not h or not d: return
        y+=self.row*self.h
        col=tint(c)
        for j in range(z,z+d):
            u=x+j*self.w
            self.im.paste(col,(u,y,u+w,y+h))

    def dot(self,x,y,z,c):
        assert 0<=x<self.w and 0<=y<self.h and 0<=z<self.z
        self.im.putpixel((x+z*self.w,y+self.row*self.h),tint(c))

    def save(self):
        name='arc_'+self.key
        self.im.save(OUT/(name+'.png'),optimize=True)
        intervals=[]
        for j in range(self.n):
            bounds=self.im.crop((0,j*self.h,self.im.width,(j+1)*self.h)).getbbox()
            assert bounds, (name,j)
            intervals.append([bounds[0]//self.w,(bounds[2]-1)//self.w+1])
        index[name]=[self.z,self.n,intervals]
        print(name, self.im.size, self.z,self.n)


cream='e5dcc1'
sand='c3ac84'
ink='3b3835'
sage='6d8983'
teal='325660'
bone='efe6ce'
slate='495b61'
terra='ae5f43'
oxide='754334'
bronze='d5a659'
black='283238'


def floors():
    # Dark, intermittent hairlines and staggered board ends. Keep low contrast
    # across the room, use the largest value change at skirting and thresholds.
    w,h=208,160
    s=Sheet('surface',w,h,1,10)
    for i,wood in enumerate(['bb8860','c19972','a57452']):
        s.at(i)
        for y in range(0,h,5):
            x=-rng.randrange(18,36)
            while x<w:
                length=rng.randrange(21,46)
                shade=rng.randrange(-10,11)
                for j in range(5):
                    for t in range(max(0,x),min(x+length,w)):
                        v=shade+rng.randrange(-3,4)+2*sin((t-x)*.61+j)
                        if not j or t==x: v-=rng.randrange(9,21)
                        if j==1: v+=5
                        if j==3 and (t+shade)%17<8: v-=6
                        s.dot(t,y+j,0,tint(wood,v))
                x+=length
    for i,col,a in [(3,'a3b6ae',10),(4,'cabda6',13),(5,'9b9f91',16),(6,'849394',22),(7,'6e7470',16),(8,'4e514b',12),(9,'adb2ac',18)]:
        s.at(i)
        for y in range(0,h,a):
            for x in range(0,w,a):
                shade=rng.randrange(-4,5)
                for yy in range(y,min(h,y+a)):
                    for xx in range(x,min(w,x+a)):
                        v=shade+rng.randrange(-3,4)
                        if yy==y or xx==x: v-=21 if i!=8 else 5
                        elif yy==y+1 or xx==x+1: v+=7
                        if i in (5,6,7,9) and rng.random()<.18: v+=rng.randrange(-11,12)
                        if i==4 and abs(xx-x-6)+abs(yy-y-6)<2: v-=18
                        s.dot(xx,yy,0,tint(col,v))
    s.save()
    # Contact around furniture and the foot of a wall without baking weather.
    t=Sheet('contact',208,54,1,2)
    for j in range(2):
        t.at(j)
        for y in range(54):
            t.box(0,y,0,208,1,1,tint('33281f',0,[64,42,28,17,10,5][y] if y<6 and j else (58 if not j else 0)))
    t.save()


def walls():
    # Row 0,1 ceramic and russet exterior. 2..4 interior, 5 portal header,
    # 6 stair enclosure, 7 basement, 8..9 sill and parapet.
    s=Sheet('wall',196,3,32,11)
    for i in range(11):
        s.at(i)
        for z in range(32):
            if i==5 and z<24: continue
            if i==7 and z>=16: continue
            if i==8 and z>=8: continue
            if i==9 and z>=4: continue
            if i==10 and z>=3: continue
            for x in range(196):
                if i in (0,1,6):
                    red=(i==1 or (i==6 and z<24)) and 4<=z<=27
                    if red:
                        c=tint('ae624e',-12+((x+(z//2%2)*3)//6*23+z//2*7)%24)
                        if (x+z//2%2*3)%6==0: c=tint('c28967',-8)
                        if z%2: c=tint(c,-10)
                    else:
                        c=tint('d5c9a9',-5 if x%3==0 or z%3==0 else 3)
                    if z<2: c='6e7370'
                    if z==2: c='9f947c'
                    if z==3: c=cream
                    if z==27: c='776b5b'
                    if z in (28,29,31): c='cec2a4'
                    if z==30: c=bone
                elif i in (2,3,4,5):
                    c=[cream,'dbd1b8','e2e0cf',cream][i-2]
                    if i==4 and (z%6==0 or x%8==0): c='c3cec4'
                    if i==3 and z<12: c='91a594'
                    if i==3 and z==12: c='637d74'
                    if z<4: c='684d39'
                    if z==4: c='a07a55'
                    if z==28: c='c5b69b'
                    if z>=29: c=['e8e1ce','7c7161','b1a58b'][z-29]
                elif i==7:
                    c=['6e7574','737b79','888882','a4a290'][min(z//4,3)]
                    if x%24==0 or z%7==0: c=tint(c,-16)
                    if z>=14: c='c1b699' if z==15 else '5e544b'
                elif i==8: c='e5dfcb' if z==7 else ('ac9e83' if z>1 else '756b5e')
                elif i==9: c=['515e60','aeab95','e5d9bb','c2af8f'][z]
                else: c=['625544','ab9c80','e0cfac'][z]
                c=tint(c,rng.randrange(-5,6))
                s.box(x,0,z,1,3,1,c)
                if i in (0,1,6) and z>3 and z<28:
                    s.dot(x,0,z,tint('e0d7c2',rng.randrange(-4,5)))
    s.save()
    s=Sheet('rail',196,3,13,3)
    for i in range(3):
        s.at(i)
        s.box(0,0,0,196,3,2,'afa997')
        s.box(0,1,2,196,1,1,teal)
        for x in range(0,196,3):
            s.box(x,1,2,1,1,9,'4b625e')
            if x%12==0: s.box(x,0,2,1,2,10,'2f4241')
        if i==1: s.box(0,0,2,196,2,6,'c9b894')
        if i==2: s.box(0,0,2,196,2,8,'9e5a46')
        s.box(0,1,10,196,1,1,black)
        s.box(0,0,11,196,2,1,teal)
        s.box(0,0,12,196,2,1,'84a099')
    s.save()

def bays():
    # Dimensions agree with tenancy.gd. Backing, frames and glass use
    # separate layers so an occupied room has a real, unobstructed view.
    panels=[(22,10,26),(18,10,26),(10,17,26),(14,14,26),(20,2,26),(40,9,28),(32,7,26)]
    s=Sheet('casement',42,6,32,len(panels))
    # Two samples of depth prevent oblique rows breaking up at pixel zoom.
    g=Sheet('glass',42,2,32,len(panels))
    b=Sheet('curtain',42,2,32,len(panels)*9)
    for i,(w,low,high) in enumerate(panels):
        s.at(i)
        g.at(i)
        if i!=4:
            c=cream if i<5 else 'b8b395'
            s.box(0,1,0,w,3,low,c)
            if i==5:
                s.box(0,1,0,w,3,6,terra)
                for x in range(2,w,5): s.box(x,3,1,1,1,5,oxide)
            if low>2:
                s.box(0,0,low-2,w,6,1,'887963')
                s.box(0,0,low-1,w,6,1,bone)
        else:
            s.box(0,1,1,w,3,1,'947858')
        s.box(0,1,high,w,3,32-high,cream)
        s.box(0,0,high,w,5,1,'958467')
        s.box(0,0,high+1,w,5,1,bone)
        s.box(0,2,low,w,2,1,teal)
        s.box(0,2,high-1,w,2,1,teal)
        for x in [0,w-1]:
            s.box(x,1,low,1,3,high-low,slate)
            s.box(x,0,low,1,1,high-low,'aaad97')
        if i!=4:
            for x in range(w//(4 if w>=32 else 2),w-2,w//(4 if w>=32 else 2)):
                s.box(x,2,low,1,2,high-low,teal)
                s.box(x,2,low+1,1,1,high-low-2,'809696')
            s.box(0,2,high-5,w,2,1,teal)
            s.box(0,3,high-4,w,1,1,'adbcb3')
            for x in range(1,w-1):
                for z in range(low+1,high-1):
                    streak=(x+z*2)%39
                    col=tint('709eb1' if i!=2 else 'bed8dc',z-low+2,48 if i!=2 else 101)
                    if streak<4: col=tint('badee7',0,64 if i!=2 else 105)
                    g.box(x,0,z,1,2,1,col)
        for j in range(3):
            b.at(i*3+j)
            for x in range(w):
                for z in range(low,high):
                    drape=x<2+j or x>=w-1-j or (i in (0,1) and abs(x-w//2)<w//5 and j==2)
                    if drape: col=tint(['a59079','d5c9ab','b6c1ac'][j],(x%3)*12-25-(high-z)*.95)
                    else: col=tint(['273943','554534','3e4a4a'][j],(high-z)//2+5*(x%4==1))
                    if z<low+3 and (x+3)%9<5: col=tint(col,-26)
                    b.box(x,0,z,1,2,1,col)
                    # The coded dusk layer shares the same fabric folds. Only a few
                    # powered windows use it. Pulled curtains leave the opening clear.
                    b.at(i*3+j+21)
                    if drape:
                        b.box(x,0,z,1,2,1,tint(col,-14,192))
                    else:
                        warm=tint('b57a40',((x+2)%5)*2-(high-z)*2-34*(z<low+3))
                        b.box(x,0,z,1,2,1,tint(warm,0,160))
                    b.at(i*3+j+42)
                    tuck=abs(z-(low+6))
                    rim=1+min(2,tuck//4)
                    if x<rim or x>=w-rim:
                        cloth=['c9b588','b87756','83a5a1'][j]
                        b.box(x,0,z,1,2,1,tint(cloth,(x%2)*18-9-(high-z) if z!=low+6 else -37))
                    if z==high-1: b.box(x,0,z,1,2,1,'764b34')
                    b.at(i*3+j)
        if i==4:
            # Sliding doors stack against their jambs. The centre is always passable.
            for x in (1,w-2):
                s.box(x,2,low,1,2,high-low,teal)
                s.box(x,2,10,1,2,4,bronze)
            s.box(1,1,22,w-2,2,1,slate)
            s.box(w//2,1,23,1,1,3,teal)
            g.box(0,0,23,w,2,3,tint('97c7d6',0,64))
    for t in (s,b,g): t.save()
    # Pipe, fan housing, awning, entrance canopy, etched concrete and
    # laundry brackets are physical stacks, including their side silhouettes.
    s=Sheet('trim',48,20,32,19)
    s.box(1,1,0,2,2,32,'978978')
    s.box(2,2,0,1,1,32,'dbd0b8')
    for z in [0,5,24,30]: s.box(0,0,z,4,4,1,slate)
    s.at(1)
    for x in (1,12):
        s.box(x,0,0,1,7,1,ink)
        s.box(x,0,0,1,1,5,ink)
    s.box(0,1,1,14,5,8,'c3c1ad')
    s.box(0,1,8,14,5,1,cream)
    for j in range(7):
        for x in range(8):
            d=hypot(x-3.5,j-3)
            if d<3.6: s.dot(x+1,5,j+1,slate if d>2.3 or d<1 else '657777')
    for j in (2,4,6): s.box(10,5,j,3,1,1,'7f8c83')
    s.dot(12,5,7,terra)
    for i in (2,3):
        s.at(i)
        for y in range(10):
            for x in range(32):
                color=('af6240' if i==2 else '397371') if x%6<4 else 'e5cda0'
                s.dot(x,y,6-y//2,tint(color,-9*(x%3==0)))
                if y==9: s.box(x,9,0,1,1,2,tint(color,-20))
        for x in (0,31): s.box(x,0,0,1,10,1,slate)
    s.at(4)
    s.box(0,0,0,38,18,3,'959381')
    s.box(0,0,2,38,18,1,cream)
    for y in range(1,17,2): s.box(1,y,3,36,1,1,'b3b39d')
    s.box(0,16,0,38,2,1,teal)
    s.at(5)
    s.box(0,0,0,5,5,28,'c4b699')
    s.box(0,0,0,5,5,6,'756f62')
    s.box(0,4,7,5,1,1,'e9dcbb')
    s.at(6)
    s.box(0,0,0,16,3,24,'8c5640')
    s.box(1,2,2,14,1,18,'976349')
    for x in (1,8):
        s.box(x,2,11,6,1,10,'436064')
        s.box(x,2,17,6,1,1,'9e997d')
        s.box(x,2,3,6,1,1,'604036')
    s.box(13,2,8,2,1,2,bronze)
    s.at(7)
    for x in (1,12): s.box(x,0,0,2,1,6,slate)
    s.box(0,0,0,14,4,4,terra)
    for j in range(32):
        z=rng.randrange(4,12)
        s.box(rng.randrange(0,13),rng.randrange(0,3),4,2,2,z-3,rng.choice(['466045','79894b','365445','87995a']))
    s.at(8)
    s.box(0,0,0,8,2,10,'324e53')
    s.box(1,1,1,6,1,8,'436766')
    for i,line in enumerate(['00110','01110','11010','11010','11111','00010','00010']):
        for x,v in enumerate(line):
            if v=='1': s.dot(1+x,1,8-i,'ffe0a6')
    s.at(9)
    s.box(0,0,0,21,2,19,'6a7a78')
    for i in range(4):
        for j in range(3):
            s.box(1+i*5,1,1+j*6,4,1,5,tint('9daba0',rng.randrange(-23,14)))
            s.box(2+i*5,1,4+j*6,2,1,1,'474d49')
    # Wired porcelain wall lamp with projecting glass, and recessed jamb.
    s.at(10)
    s.box(0,0,1,8,1,5,'524837')
    s.box(2,0,3,4,3,2,'725839')
    s.box(1,1,0,6,2,4,'ffc177')
    s.box(2,2,0,4,1,3,'fff2c9')
    s.box(0,1,4,8,2,1,'625d52')
    s.at(11)
    for x in [0,15]:
        s.box(x,0,0,1,5,24,'6c503e')
        s.box(x,0,1,1,1,21,'a8845f')
    s.box(0,0,23,16,5,1,'704d34')
    s.box(0,0,24,16,5,1,'a17d59')
    s.box(1,0,0,14,5,1,'ad8d61')
    # Glazed masonry vent with a shadow-box reveal on the exposed gable.
    s.at(12)
    s.box(0,0,0,16,2,9,'968e7a')
    s.box(1,1,1,14,1,7,'3d4e4c')
    for z in range(1,8,2): s.box(1,1,z,14,2,1,'8b9b92')
    s.box(0,1,8,16,2,1,cream)
    s.at(13)
    # Mechanical penthouse vents, chimneys and the mast base.
    s.box(0,0,0,16,12,2,'5d6766')
    s.box(2,2,2,12,8,10,'959288')
    for i in (5,8,11): s.box(2,2,i,12,8,1,'586061')
    s.box(1,1,12,14,10,2,'bdb5a2')
    s.at(14)
    s.box(9,3,0,6,6,3,'62584a')
    s.box(11,5,3,2,2,23,slate)
    for z in (18,25):
        s.box(1,5,z,22,1,1,'536268')
        for x in [2,6,10,14,18,21]:
            s.box(x,2,z,1,7,1,'97a5a0')
    s.at(15)
    # Brick end pier with thin alternating tile straps, not loose clutter.
    for z in range(32):
        for x in range(10):
            c=tint('9e5747',-10*(z%2)+12*((x+z//2%2*2)%5==0))
            s.box(x,0,z,1,2,1,c if 4<=z<28 else ('988777' if z<3 else cream))
    # Wall-mounted fixtures share the tile grid. The floor under a shower
    # stays walkable; the extractor stands clear of the worktop.
    s.at(16)
    s.box(0,0,0,16,6,2,'6a736f')
    s.box(0,0,2,16,6,1,'a6a691')
    s.box(4,0,3,8,3,7,'978d78')
    s.box(4,1,9,8,2,1,'b59c74')
    for x in range(2,14,2): s.box(x,4,0,1,1,1,ink)
    s.dot(13,5,2,'b45939')
    s.at(17)
    s.box(6,0,3,1,1,18,'738989')
    s.box(6,0,20,1,5,1,'c1c7b6')
    s.box(4,3,19,5,3,1,'687a80')
    s.box(2,0,7,9,2,2,'89a29e')
    s.box(2,0,9,1,1,1,'ca6648')
    s.box(9,0,9,1,1,1,'56828a')
    s.at(18)
    for x in range(13):
        s.box(x,0,0,1,11,1,'869f9e' if x%4==0 else 'a2b8b0')
        for y in (0,5,10): s.dot(x,y,0,'80918c')
    s.box(4,3,0,4,4,1,'c3c9b5')
    for x in [5,6]: s.box(x,4,0,1,2,1,'475b5f')
    s.save()


def roof():
    s=Sheet('roof',40,28,29,4)
    # Raised galvanized water tank, moulded bands, access ladder and pipe.
    for x in (3,26):
        for y in (2,20):
            s.box(x,y,0,3,3,5,slate)
    s.box(0,0,5,32,25,2,'58636a')
    for z in range(7,27):
        for y in range(25):
            for x in range(28):
                d=hypot(x-13.5,y-12)
                r=11-min(2,max(z-23,0)) if z<26 else 3.5
                if d<r:
                    color='748e8f' if z in (8,15,22,26) else '60848b'
                    if z>=23: color='a3b1a9'
                    s.dot(x,y,z,tint(color,(-x+9)*1.2+rng.randrange(-5,6)))
    s.box(24,11,6,6,2,2,'a9aba2')
    s.box(29,11,1,2,2,7,slate)
    for x in (23,29): s.box(x,24,0,1,1,24,'344955')
    for z in range(2,23,3): s.box(23,24,z,7,1,1,slate)
    # Two linked plant room vents.
    s.at(1)
    s.box(0,0,0,36,20,2,'8a938d')
    for x in (1,19):
        s.box(x,1,2,16,18,8,'d2cdbc')
        for z in (3,5,7): s.box(x+1,18,z,14,1,1,'6a7778')
        for i in range(14):
            for j in range(14):
                d=hypot(i-6.5,j-6.5)
                if d<6.5: s.dot(x+i+1,3+j,10,'374957' if d<2 or d>5.7 else ('637477' if j%2 else '42565d'))
    s.at(2)
    for x in (0,23): s.box(x,4,0,2,2,18,'765c4c')
    s.box(0,4,17,25,1,1,'c1ad88')
    for i,color in enumerate(['dfd9bc','63869a','b6744d']):
        s.box(2+7*i,4,5+i*2,6,2,12-i*2,color)
        s.box(3+7*i,4,16,1,2,2,'786451')
    s.at(3)
    s.box(0,0,0,6,6,10,'887568')
    s.box(0,0,10,6,6,1,'c6bb9f')
    s.box(2,2,11,2,2,5,ink)
    s.box(0,0,16,6,6,1,'a05a49')
    s.save()

def furniture():
    # Asset order follows HomeFurnishing.ITEMS. Keep the same pivots,
    # top heights and three-pixel crop margin as the legacy kit.
    keys=['bed','nightstand','wardrobe','desk','cot','books','stool','vanity','wc','counter','fridge',
          'cabinet','sofa','tea','media','washer','plant','chair','prep','sideboard','bench']
    s=Sheet('home',36,36,32,len(keys)*3)
    for j in range(3):
        wood=['946142','916e50','77533d'][j]
        rim=['d6a16b','d7b884','b48867'][j]
        seam=['623d31','70533b','4e3831'][j]
        fabric=['598485','ab7457','818865'][j]
        linen=['d7c5a1','bacdcb','ded3bd'][j]
        def box(x,y,z,w,h,d,c):
            s.box(x+3,y+3,z+2,w,h,d,c)
        def dot(x,y,z,c):
            s.dot(x+3,y+3,z+2,c)
        def top(w,h,z,color):
            box(0,0,z,w,h,1,color)
            for y in range(h):
                for x in range(w):
                    dot(x,y,z,tint(color,rng.randint(-5,5)+sin(.4*x+y*17)*4-(10 if y%4==3 else 0)))
        def legs(w,h,z=4):
            for x in (1,w-2):
                for y in (1,h-2):
                    box(x,y,0,1,1,z,seam)
        def cushion(x,y,z,w,h,c):
            box(x+1,y,z,w-2,h,2,tint(c,-22))
            box(x,y+1,z,w,h-2,2,tint(c,-10))
            box(x+1,y+1,z+2,w-2,h-2,1,c)
            box(x+2,y+1,z+2,w-4,1,1,tint(c,21))
            for _ in range(w*h//5):
                dot(x+rng.randint(1,w-2),y+rng.randint(2,h-2),z+2,tint(c,rng.randint(-10,9)))
        def drawers(w,h,z,num):
            legs(w,h)
            box(0,0,1,w,h,z-2,wood)
            for i in range(num):
                x=1+i*(w-1)//num
                a=(i+1)*(w-1)//num-i*(w-1)//num-1
                box(x,h-1,2,a,1,z-4,tint(wood,13))
                box(x,h-1,z-4,a,1,1,seam)
                box(x+a//2,h-1,z-3,1,1,1,bronze)
            top(w,h,z-1,rim)
        for i,name in enumerate(keys):
            s.at(i+j*len(keys))
            if name in ('bed','cot'):
                w,h=(22,28) if name=='bed' else (15,27)
                legs(w,h)
                box(0,0,1,w,h,3,wood)
                box(0,0,4,w,2,5,seam)
                box(1,0,8,w-2,2,1,rim)
                box(1,1,4,w-2,h-2,2,tint(linen,-15))
                box(1,2,6,w-2,h-4,1,linen)
                if name=='bed':
                    cushion(2,2,7,9,6,bone)
                    cushion(11,2,7,9,6,tint(bone,-8))
                else:
                    cushion(3,2,7,9,6,bone)
                for x in range(w):
                    fold=int(sin(x*.37)*1.45)
                    for y in range(9+fold,h):
                        edge=y-(9+fold)
                        c=linen if edge<=2 else fabric
                        stripe=(y+int(sin(x*.35)+.55))%7
                        v=8*sin(x*.54+y*.24)+rng.randrange(-5,6)+(-24 if x==0 or x==w-1 else 0)
                        if edge>2 and stripe==0: v+=31
                        if edge>2 and (x+fold)%9==0: v-=9
                        box(x,y,5,1,1,3+int(edge<=1 or (x%7==2 and y>20)),tint(c,v))
            elif name=='nightstand': drawers(7,7,7,1)
            elif name=='cabinet': drawers(15,7,15,2)
            elif name=='sideboard': drawers(26,7,10,4)
            elif name=='wardrobe':
                box(0,0,0,25,9,23,seam)
                for x in [1,9,17]:
                    box(x,8,1,7,1,21,wood)
                    box(x+1,8,4,5,1,16,tint(wood,13))
                    for y in range(4,19): dot(x+1,8,y,tint(wood,rng.randrange(-12,12)))
                    box(x+5,8,10,1,1,3,bronze)
                    box(x,8,17,7,1,1,seam)
                top(25,9,23,rim)
            elif name=='sofa':
                box(1,1,0,10,24,3,seam)
                box(0,0,2,12,26,2,tint(fabric,-40))
                box(10,0,3,2,26,7,tint(fabric,-19))
                for y in [2,13]:
                    cushion(0,y,4,9,11,fabric)
                    box(8,y,6,3,10,5,tint(fabric,12))
                    box(9,y+1,11,2,8,1,tint(fabric,25))
                # Turned piping and a woven border on the upholstered seats.
                for y in range(2,24):
                    for x in range(1,8):
                        v=sin(x*.63+y*.3)*8+(x%3==1)*6-7*(y%2)
                        if y in (3,12,14,23) or x==1: v+=20
                        dot(x,y,6,tint(fabric,v))
                for y in range(3,10):
                    for x in range(5,9):
                        dot(x,y,7+(x>=7),tint(['d6a16c','b6c7b3','af6747'][j],11*(x+y)%23-14))
                for y in [0,24]:
                    box(0,y,4,12,2,4,tint(fabric,-8))
                    box(1,y,8,10,2,1,tint(fabric,20))
            elif name=='tea':
                legs(14,9)
                box(0,0,2,14,9,1,seam)
                top(14,9,5,rim)
                box(1,1,5,12,7,1,wood)
                top(14,9,5,tint(wood,20))
                box(1,1,5,12,1,1,tint(rim,-13))
                box(1,1,5,12,6,1,tint(seam,10))
                box(2,2,5,10,4,1,tint(wood,17))
                for x in range(5): dot(2+x,3+x//2,5,tint(rim,2))
            elif name=='media':
                drawers(7,17,6,2)
                box(2,6,6,3,5,1,slate)
                box(2,8,7,2,1,2,black)
                box(1,1,8,2,15,10,black)
                box(2,2,9,1,13,8,'354856')
                for y in range(8): box(2,2+y,15-y//2,1,2,1,'52616c')
            elif name=='desk':
                legs(18,9,9)
                box(0,0,1,6,9,8,wood)
                for z in (2,5,7): box(2,8,z,2,1,1,bronze)
                top(18,9,9,rim)
            elif name=='books':
                box(0,0,0,20,6,22,wood)
                for z in (2,9,16):
                    for x in range(1,19):
                        c=rng.choice(['6f4240','ab8662','9b9665','434e52','d9c698'])
                        box(x,5,z,1,1,rng.randrange(3,6),c)
                        if x%3==0: dot(x,5,z+1,bone)
                top(20,6,22,rim)
            elif name=='fridge':
                box(0,0,0,11,12,21,'c1c6ba')
                box(0,10,2,11,2,18,'e5e0c7')
                box(0,11,13,11,1,1,slate)
                box(1,11,8,1,1,4,slate)
                box(1,11,15,1,1,3,slate)
                box(6,11,17,3,1,2,'ab815e')
                box(1,1,20,9,10,1,'e0dbbf')
            elif name=='washer':
                box(0,0,0,11,11,11,'ced5cd')
                box(1,1,11,9,9,1,'68868a')
                box(2,1,12,7,1,1,slate)
                for x in range(9):
                    for y in range(9):
                        if hypot(x-4,y-4)<4: dot(x+1,10,y+1,slate if hypot(x-4,y-4)<3 else 'eeeeee')
            elif name=='counter':
                drawers(18,8,11,3)
                box(0,0,11,18,8,1,'b3b6a5')
                box(1,1,11,7,6,1,slate)
                box(2,2,11,5,4,1,'829096')
                box(3,0,12,1,1,3,cream)
                box(3,0,15,1,3,1,slate)
                box(10,1,12,7,6,1,black)
                for x in [11,14]:
                    box(x,2,13,2,3,1,'6f706d')
                    dot(x,3,13,ink)
            elif name=='vanity':
                drawers(13,8,8,2)
                box(0,0,8,13,8,1,bone)
                box(2,1,8,9,6,1,'9da9a8')
                box(3,2,8,7,4,1,'d0d9d0')
                box(6,0,9,1,1,2,slate)
                box(6,0,11,1,3,1,'8da1a0')
            elif name=='wc':
                box(0,0,0,7,3,9,'c4c9c0')
                box(0,0,9,7,3,1,bone)
                box(1,3,0,5,6,4,'b9c4ba')
                cushion(0,3,3,7,7,bone)
            elif name=='plant':
                box(1,1,0,5,5,5,terra)
                for _ in range(42):
                    x,y,z=rng.randrange(7),rng.randrange(8),rng.randrange(7,15)
                    box(x,y,5,1,1,z-4,rng.choice(['375444','456c42','7d9749','869a68']))
            else:
                w,h={'chair':(9,10),'bench':(26,10),'stool':(8,6),'prep':(14,7)}[name]
                legs(w,h,6)
                top(w,h,6,rim)
                if name=='chair': box(w-1,0,5,1,h,9,wood)
    s.save()


def table():
    # The stools form a single pushable set. No tiny goods are printed on it.
    s=Sheet('table',26,16,9,1)
    for x in (1,20):
        for dx in [0,4]:
            for y in (3,12): s.box(x+dx,y,0,1,1,5,'654733')
        s.box(x-1,3,4,7,10,1,'775033')
        s.box(x-1,3,5,7,10,1,'b78455')
        s.box(x,4,5,5,8,1,'9a6a4d')
    for x in (6,18):
        for y in (1,13):
            s.box(x,y,0,2,2,7,'6f4633')
            s.box(x,y,0,2,2,1,'52362b')
    s.box(5,0,6,16,16,2,'66402b')
    s.box(5,0,8,16,16,1,'bd8e59')
    for x in range(6,20):
        for y in range(1,15):
            v=sin(.4*x+.2*y)*7 - (12 if y%5==0 else 0) + ((5*x+9*y)%7)
            s.dot(x,y,8,tint('ac7550',v))
    s.save()


def stairs():
    s=Sheet('steps',18,32,27,2)
    for i in range(2):
        s.at(i)
        for j in range(8):
            z=j*2
            y=28-4*j
            s.box(0,y,z,18,4,3,'7d7569')
            s.box(0,y,z+2,18,4,1,'c8bdab')
            s.box(0,y+3,z+2,18,1,1,'e5d7bc')
            for x in range(2,16):
                s.dot(x,y+1,z+2,tint('b1ad95',rng.randrange(-10,9)))
            side=17 if not i else 0
            s.box(side,y,z+2,1,1,10,teal)
            s.box(side,y,z+11,1,4,2,'865039')
            s.box(side,y,z+10,1,4,1,slate)
    s.save()
    # Ceramic enamel address plates. One row per floor and entrance.
    s=Sheet('address',14,2,7,7*8+8)
    font=['75557','26227','71747','71717','55711','74717','74757','71111','75757','75717']
    for n in range(64):
        s.at(n)
        s.box(0,0,0,14,2,7,teal if n<56 else '803f2f')
        text=str(100*(1+n//8)+n%8+1) if n<56 else str(n-55)
        for i,num in enumerate(text):
            for y,row in enumerate(font[int(num)]):
                for x in range(3):
                    if int(row)&(4>>x): s.dot((1+i*4 if n<56 else 5)+x,1,5-y,cream)
        if n>=56:
            for x in (1,10): s.box(x,1,3,3,1,1,'daa670')
    s.save()


def main():
    floors()
    walls()
    bays()
    roof()
    stairs()
    furniture()
    table()
    (ROOT/'arcade_stock.json').write_text(json.dumps(index,indent=2)+'\n',encoding='utf8')


if __name__=='__main__':
    main()
