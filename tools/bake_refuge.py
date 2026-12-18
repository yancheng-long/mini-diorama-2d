"""Portable shelter kit, painted as model-local 1u sprite stacks.
No lot layouts, weather, residents, world coordinates or city seeds.
The original atlases remain immutable. Re-run to rebuild this extension.
"""
from math import hypot, pi, sin, cos
import json
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT=Path(__file__).resolve().parents[1]
OUT=ROOT/'assets/sprites/refuge'
META=ROOT/'assets/refuge_stock.json'
CAT={}
BRASS='d2994f'
IRON='3d4645'
EDGE='252e2e'
DARK='312c27'
OAK='79502f'
WOOD='b07b49'
SUN='d5a665'
RUST='8b4027'
RED='b14029'
TAN='bca178'
CREAM='ecdbac'
STRING='a99c79'
ALLOY='88918a'
TEAL='246961'
LEAF='516437'


def ink(c,k=0,tag=255):
    if isinstance(c,str): c=bytes.fromhex(c)
    return tuple(max(1,min(255,int(t)+int(k))) for t in c[:3])+(tag,)


def h(i,j=0,t=0):
    u=(int(i)*73856093)^(int(j)*19349663)^(int(t)*83492791)
    return ((u^(u>>9))*2654435761&65535)/65535


class Model:
    def __init__(self,w,d,z):
        self.w=w
        self.d=d
        self.z=z
        self.a=np.zeros((z,d,w,4),np.uint8)

    def put(self,x,y,z,c,k=0,tag=255):
        x,y,z=round(x),round(y),round(z)
        if 0<=x<self.w and 0<=y<self.d and 0<=z<self.z:
            self.a[z,y,x]=ink(c,k,tag)

    def box(self,x,y,z,w,d,n,c,trim=False,tag=255):
        assert x>=0 and y>=0 and z>=0 and x+w<=self.w and y+d<=self.d and z+n<=self.z,(x,y,z,w,d,n,self.a.shape)
        self.a[z:z+n,y:y+d,x:x+w]=ink(c,0,tag)
        if trim:
            self.a[z:z+n,y:y+d,x]=ink(c,-16,tag)
            self.a[z:z+n,y:y+d,x+w-1]=ink(c,-24,tag)
            self.a[z+n-1,y:y+d,x:x+w]=ink(c,19,tag)
            self.a[z+n-1,y+d-1,x:x+w]=ink(c,5,tag)

    def rod(self,a,b,color,k=0,tag=255):
        n=max(1,max(abs(round(u-v)) for u,v in zip(a,b))*2)
        for j in range(n+1):
            self.put(*(u+(v-u)*j/n for u,v in zip(a,b)),color,k,tag)

    def drum(self,x,y,z,r,n,c,cap=False):
        for i in range(-r,r+1):
            for j in range(-r,r+1):
                q=hypot(i,j)
                if q<=r+.32 and (cap or q>r-1.1):
                    k=-9+4*i+(9 if j<0 else 1)
                    self.box(x+i,y+j,z,1,1,n,ink(c,k))

    def letters(self,text,x,y,top,c,size=12,tag=255):
        font=ImageFont.truetype(str(ROOT/'assets/fonts/fusion_pixel_12.ttf'),size)
        mask=Image.new("L",(self.w,size+8))
        d=ImageDraw.Draw(mask)
        bounds=d.textbbox((0,0),text,font=font)
        d.text((0,-bounds[1]),text,font=font,fill=255)
        for j,i in zip(*np.where(np.array(mask)>87)):
            self.put(x+i,y,top-j,c,tag=tag)

    def save(self,key,name,group,role,body=None,mount='ground',**meta):
        assert key not in CAT and self.a.max()>0
        frame=self.a.transpose(1,0,2,3).reshape(self.d,self.z*self.w,4)
        Image.fromarray(frame).save(OUT/(key+'.png'))
        CAT[key]={'name':name,'group':group,'role':role,'mount':mount,
                  'size':[self.w,self.d,self.z],'body':body or [0,0],
                  'parts':[[key+'.png',self.z,0,0,0]],**meta}


def tents():
    v=Model(55,43,28)
    v.box(4,3,0,47,37,2,'58543c',True)
    v.box(9,7,2,37,29,2,'898059',True)
    v.box(12,21,4,18,13,2,'90693e',True)
    v.box(11,23,6,6,9,2,'c9b686',True)
    for y in [4,36]:
        v.rod((6,y,1),(27,y,26),WOOD)
        v.rod((27,y,26),(48,y,1),WOOD)
        v.box(27,y,0,1,1,27,OAK)
    for i in range(49):
        x=i+3
        top=26-abs(i-24)
        for y in range(3,41):
            fold=abs(i-24)//7
            r=(y-3)/37
            sag=round(sin(pi*r)*(1+abs(sin(i*.36))))
            z=top-sag
            color=['487e73','356862','3a7366','3a6557'][fold]
            if x>=27: color=['32605b','254e50','255249','2f554d'][fold]
            k=4*sin(y*.38)+3*sin(i*.93+y*.23)+h(i,y)*5
            if y in [3,4,14,28,39,40] or i in [0,24,48]:color='b39b68' if y in [3,40] else '6c8974'
            if i in [9,10,37,38]:color='d7b362'
            v.rod((x,y,z),(x,y,z-1),color,k)
        for z in range(2,top):
            v.put(x,4,z,'254944',h(i,z)*5)
            if i<13 or i>36 or z>16:
                k=7*cos(i*1.35)+3*sin(z*.8)
                v.put(x,38,z,'446859',k)
                if i in [12,37] or z==17:v.put(x,39,z,STRING)
        if top>14:v.put(x,38,top-1,'567e69')
    for y in [4,38]:
        for x,tx in [(0,13),(54,41)]:
            v.rod((x,y,0),(tx,y,14),TAN)
            v.box(x,y,0,1,1,3,BRASS)
    v.box(25,40,14,5,2,4,'ffa638',True,160)
    v.box(24,40,18,7,2,1,EDGE)
    v.box(25,40,13,5,2,1,EDGE)
    v.save('pup_tent','帆布行军帐','街具','camp',[47,36],material="织物",tags="露营 帐篷 住处 应急")

    v=Model(56,35,35)
    for x in [3,52]:
        for y in [3,31]:
            v.box(x-1,y-1,0,3,3,3,'76604b',True)
            v.box(x,y,2,1,1,26,IRON)
            v.box(x,y,11,1,1,4,'c89a4f')
            v.rod((x,y,21),(x+(-7 if x>30 else 7),y,28),ALLOY)
    for x in range(56):
        for y in range(35):
            r=abs(y-15)
            z=33-round(r*.29+1.3*sin(pi*x/55))
            k=6*sin(x*.7+y*.22)-r*.9+int(h(x,y)*7)
            if x%14==1:k+=12
            if x%14==0:k-=21
            c='316d68' if y<16 else '42847c'
            if y in [1,2,32,33] or x in [1,2,53,54]: c='ccd29b'
            if y==15:c='77a48c'
            v.rod((x,y,z),(x,y,z-1),c,k)
        v.box(x,34,24,1,1,3,'275049')
        if x%9!=8:v.put(x,34,23,'39746c')
    for x in [11,27,43]:
        v.rod((x,33,25),(x,33,20),DARK)
        v.box(x-1,32,17,3,2,4,'ffba47',True,128)
        v.box(x-2,32,21,5,2,1,IRON)
    v.save('flysheet','折叠防雨棚','街具','camp',tags="棚布 营地 摆摊",material="织物",
           cover=[56,35], feet=[[-24.5,-14,3,3],[-24.5,14,3,3],[24.5,-14,3,3],[24.5,14,3,3]])

    v=Model(46,13,33)
    for x in [3,41]:
        v.box(x,4,0,2,2,32,'6a5041',True)
        v.box(x-1,3,0,4,4,3,IRON,True)
        v.rod((x,5,10),(x,10,1),OAK)
    v.box(0,6,15,46,2,17,'614736',True)
    v.box(1,8,16,44,1,15,'204e48',True)
    v.box(2,9,17,13,1,13,'a73c2c')
    v.box(7,10,18,3,1,11,CREAM)
    v.box(3,10,22,11,1,3,CREAM)
    v.letters('补给',18,9,29,'f4db9b')
    for x in [1,44]:
        for z in [16,30]:v.put(x,9,z,ALLOY)
    v.save('waystation','手漆补给牌','街具','camp',[42,4],tags="据点 指路牌 医疗 营地",material="木作")

    v=Model(39,6,18)
    v.box(0,0,0,39,4,18,'594639',True)
    for z in [1,6,11,16]:v.box(1,4,z,37,1,1,'805f41')
    v.letters("青禾里",2,5,14,'e9d4a5')
    v.save('qinghe','青禾里木匾','街具','sign',[38,4],tags="小区 门牌",material="木作")
    for i in range(3):
        v=Model(12,3,14)
        v.box(0,0,0,12,2,14,'314957',True)
        v.box(1,1,1,10,1,12,'23576a')
        v.letters(str(i+1),3,2,10,'f4e7bd')
        v.save('plate'+str(i+1),str(i+1)+' 号楼牌','街具','sign',mount='wall',tags="小区 单元 数字 门牌")


def depot():
    v=Model(18,12,12)
    v.box(0,0,0,18,12,10,'394b3b',True)
    v.box(0,0,9,18,12,3,'596942',True)
    for x in [2,14]:
        v.box(x,0,1,2,12,11,'404949',True)
        v.box(x,11,6,2,1,4,'a88f58',True)
    v.box(5,4,11,8,3,1,CREAM)
    v.box(8,2,11,2,7,1,CREAM)
    v.box(5,11,3,8,1,4,'ad3725')
    v.box(6,11,4,6,1,1,CREAM)
    v.box(8,11,3,2,1,4,CREAM)
    v.save('case','野外急救箱','街具','camp',[18,12],tags="补给 救援 药品 搜索")
    v=Model(23,17,15)
    v.box(1,1,1,21,15,13,'80542e',True)
    for x in range(1,22):
        for y in range(1,16):
            v.put(x,y,13,OAK if y%4==0 else WOOD,15*h(x//4,y))
    for z in [0,6,12]:v.box(0,0,z,23,17,2,WOOD,True)
    for x in [0,20]:
        v.box(x,0,0,3,17,15,'93603a',True)
        for y in [1,14]:v.put(x+1,y,14,IRON)
    for k in range(2):
        v.rod((2,16,2+k),(20,16,11+k),TAN)
        v.rod((20,16,2+k),(2,16,11+k),WOOD)
    v.box(8,0,14,2,17,1,IRON)
    v.box(14,0,14,2,17,1,IRON)
    v.save('crate','捆扎木箱','街具','camp',[22,16],tags="木箱 仓库 运输 物资",material='木作')
    for i in range(2):
        v=Model(13,13,16)
        for z in range(16):
            c=IRON if z in [0,5,10,15] else 'a44728' if not i else '366574'
            if z==14:c='474740'
            v.drum(6,6,z,6,1,c,z in [0,14])
        if i:
            v.drum(5,5,15,4,1,'317583',True)
            v.put(7,3,15,'9cbbc0')
        else:
            for x in range(2,11):
                for y in range(2,11):
                    if hypot(x-6,y-6)<5:v.put(x,y,15,'e04b11' if h(x,y)<.67 else 'ffac24',tag=160)
            for k in range(3):
                v.rod((3,3+k*2,15),(9,8-k,15),'4f271c')
        v.save('cistern' if i else 'stove','雨水桶' if i else '铁桶火炉','街具','camp',[12,12],tags="水 储水" if i else "取暖 火堆 火盆 营火")
    v=Model(36,10,13)
    for tier in range(3):
        for n in range(3):
            c=['948360','817957','a18c67'][(n+tier)%3]
            x=n*11+tier%2
            for i in range(11):
                for j in range(9):
                    r=((i-5)/6.6)**4+((j-4)/4.55)**4
                    if r<1:
                        k=8*h(i,j,tier)+8*sin(i*.7)-15*r
                        v.box(x+i,j,tier*4,1,1,5 if r<.7 else 4,ink(c,k-18),True)
                        if j==4 and tier==2:v.put(x+i,j,12,c,k-5)
    v.save('bags','堆叠沙包','街具','camp',[34,9],tags="防御 路障 沙袋",material='织物')

    v=Model(22,14,19)
    v.box(2,1,1,18,12,16,'56624f',True)
    v.box(2,1,14,18,12,3,'996e34',True)
    for x in [0,20]:
        v.box(x,0,0,2,14,19,EDGE,True)
    for y in [0,12]:
        v.box(0,y,17,22,2,2,IRON,True)
        v.box(0,y,0,22,2,2,IRON,True)
    for i in range(4):v.box(4+i*2,13,4,1,1,7,EDGE)
    v.box(12,13,4,6,1,7,ALLOY,True)
    v.box(13,13,9,2,1,1,'c1e995',tag=128)
    v.drum(13,5,17,2,1,RUST,True)
    v.save('power','便携发电机','街具','camp',[21,13],tags="电力 维修 机械 应急")

    v=Model(70,8,35)
    for x in [1,67]:
        v.box(x,3,0,2,2,34,OAK,True)
        v.box(x-1,2,0,4,4,4,IRON,True)
    for x in range(2,69):
        k=int(6*sin(pi*(x-2)/66))
        v.put(x,4,33-k,STRING)
        if x%9==7:
            v.box(x,3,30-k,1,2,3,EDGE)
            v.box(x-1,3,28-k,3,2,2,'ffd177',True,160)
    v.save('festoon','暖光灯串','街具','camp',tags="夜间 灯光 营地 电线")
    v=Model(61,10,27)
    for x in [1,58]:v.box(x,5,0,2,2,27,ALLOY,True)
    for x in range(1,60):
        z=24-int(3*sin(pi*x/59))
        v.put(x,5,z,STRING)
        if 6<=x<18 or 21<=x<30 or 36<=x<53:
            c='c89b60' if x<20 else '688688' if x<33 else 'd4cdb6'
            for j in range(2,11 if x<33 else 14):
                v.put(x,5+round(sin(x*.62)*1.1+j*.14),z-j+1,c,10*cos(x*1.33)-j)
            v.put(x,5,z-1,c)
            if x in [7,17,22,29,37,52]:v.put(x,5,z+1,WOOD)
    v.save('linen','晾衣绳','街具','home',tags="生活 住宅 小区 晾晒",material='织物')

def reclaim():
    # These models are independent attachments. All surrounding texels have
    # zero coverage, including the holes between the leaves and planks.
    for style in range(4):
        w,d,z=[(31,17,12),(19,14,10),(27,19,15),(22,12,8)][style]
        v=Model(w,d,z)
        pal=[['425332','758344','9e974c','bcb762'],
             ['365030','5a7741','6e934b','b1b96b'],
             ['6c692f','998347','b59854','dcc079'],
             ['48572e','74823c','98a654','b5b968']][style]
        for t in range(12 if style!=1 else 7):
            x=3+int(h(t,20,style)*(w-6))
            y=3+int(h(t,21,style)*(d-6))
            height=(.47+h(t,22,style)*.53)*(z-1)
            for i in range(12):
                a=h(t,i,style)*pi*2
                k=max(3,int(height*(.49+h(t,i+17,style)*.49)))
                spread=1+h(t,i+31,style)*4
                for j in range(k):
                    f=j/k
                    px=x+cos(a)*spread*f*f
                    py=y+sin(a)*spread*f*f
                    v.put(px,py,j,pal[0 if j<2 else 1 if f<.45 else 2 if f<.86 else 3],h(t,i)*16-11)
                if i in [2,8] and style in [0,2]:
                    v.rod((px,py,k-1),(px,py,k+2),'e5b45e' if style==2 else 'ada65f')
                if style==1 and i%5==0:
                    v.put(px,py,k,'f5e5ae')
                    v.put(px+1,py,k,'e2bd62')
        v.save('meadow'+str(style),['野燕麦','白花地被','枯芒草','沿阶草'][style],'绿植','plant',
               tags="杂草 荒草 斑驳 郊野 荒地 废弃小区",material="叶片",sway=.31)
    v=Model(35,17,2)
    for i in range(38):
        x=int(h(i,324)*34)
        y=int(h(i,325)*16)
        v.put(x,y,0,'937242')
        v.put(x+1,y,0,'b39855')
        if i%5==0:v.put(x+1,y-1,0,'c4a761')
    v.save('litter','散落梧桐叶','绿植','plant',tags='落叶 枯叶 路边 地面',material='叶片')
    v=Model(28,3,17)
    for y,(a,b) in enumerate([(3,11),(12,1),(6,6)]):
        for j in range(4):
            v.rod((0,y,a+j),(27,y,b+j),[WOOD,OAK,'a37041'][y],-32 if j==0 else 13 if j==3 else -5)
        for x in [2,24]:v.put(x,y,round(a+(b-a)*x/27)+1,EDGE)
    v.save('boards','交叉封窗板','建筑','shell',mount="wall",tags="封板 封窗 防护 废弃小区",material="木作")
    v=Model(43,7,48)
    for i in range(16):
        x=3+int(h(i,22)*38)
        reach=round(13+h(i,33)**2*34)
        for j in range(reach):
            bx=x+round(2.8*sin(i+j*.16))
            v.put(bx,2,47-j,'666036')
            for l in range(3):
                if h(i,j,l)<j/reach*.33:continue
                px=bx+int(h(i,j,l)*10)-5
                py=round(h(j,l,i)*3)+2
                z=47-j
                color=['344b30','57713a','476334','6c873c','8c994b'][int(h(i+10,j,l)*5)%5]
                v.put(px,py,z,color)
                v.put(px+1,py,z,color,3)
                v.put(px,py,z-1,color,-9)
    v.save('cascade','垂挂地锦','绿植','plant',mount="wall",tags="爬藤 墙角 废弃小区",material='叶片')

    v=Model(43,9,24)
    for k in range(7):
        for i in range(-1,6):
            x=8*i+4*(k%2)
            if x<0 or x+8>43: continue
            if k>1+int(abs(x-24)*.24+h(k,i)*2): continue
            v.box(x,1,k*3,8,7,3,'7f7461',True)
            v.box(x+1,0,k*3,7,9,2,ink('9d5139',h(k,i)*35-15),True)
    for x in [0,38]:
        v.box(x,0,0,5,9,22,'6c665d',True)
        v.box(x,0,21,5,9,3,'918a73',True)
    v.save('partition','砖墙断面','街具','guard',[43,8],tags='小区 围墙 缺口',material='砖石')
    v=Model(29,15,7)
    for j in range(26):
        x=int(h(j,57)*23)
        y=int(h(j,58)*11)
        w=3+j%3
        tile='8d5036' if j%3 else '867660'
        v.box(x,y,0,w,2,2,tile,True)
        if j%3==0:v.box(x+1,y,2,2,4,3,tile,True)
    v.save('rubble','散砖碎石','街具','works',tags='小区 墙脚 残砖 道路废墟',material='砖石')

    v=Model(53,27,35)
    for x in [3,48]:
        for y in [2,24]:
            for j in range(2):
                v.rod((x+j,y,0),(x+j,13,32),TEAL)
            v.box(x-1,y-1,0,4,4,3,IRON,True)
        v.box(x,6,11,2,15,2,BRASS,True)
    v.box(1,12,31,51,3,3,TEAL,True)
    for x in [10,30]:
        v.box(x,10,8,13,7,2,RED if x==10 else 'c99338',True)
        for dx in [1,11]:
            v.rod((x+dx,12,9),(x+dx,12,31),ALLOY)
            v.rod((x+dx,15,9),(x+dx,12,20),IRON)
            v.box(x+dx,11,30,1,4,4,BRASS)
    v.save('swing','双人秋千','街具','play',[49,18],tags='儿童 游乐场 小区 娱乐')

    v=Model(54,17,33)
    for y in [2,14]:
        v.box(12,y,0,2,1,31,TEAL)
        v.rod((0,y,0),(12,y,23),TEAL)
        v.rod((12,y,31),(22,y,31),TEAL)
        v.box(22,y,0,2,1,32,'9c482d')
    for i in range(6):v.box(i*2,2,i*4,3,12,1,BRASS)
    v.box(12,2,22,11,13,2,'bb5731',True)
    for x in range(22,54):
        z=round(22-(x-22)*.62)
        v.box(x,2,z,1,13,2,'c78d45',True)
        for y in [1,15]:v.box(x,y,z,1,1,6,'bd4d28',True)
    v.save('slide','铁皮滑梯','街具','play',[48,13],tags='小区 儿童 游乐场 娱乐')



def flames():
    frames=[]
    for j in range(8):
        v=Model(11,11,12)
        for k in range(6):
            a=k*pi/3
            r=2.3 if k else 0
            high=round(5+2.3*sin(a*3+j*pi*.25)+2*sin(a+j*pi*.5)+(2 if not k else 0))
            for n in range(high):
                y=round(5+r*cos(a))
                x=round(5+r*sin(a)+sin(j*pi*.5+n*.35)*n*.16)
                c='fffda3' if n<2 else 'ffb348' if n<high*.69 else 'f86527'
                v.put(x,y,n,c,tag=160)
                if n<high-2:v.put(x+1,y-1,n,c,tag=160)
                if n<high*.46:v.put(x-1,y,n,c,tag=128)
            v.put(7+2*sin(a+j),5,7+(k+j)%5,'ffae4f',tag=128)
        frames.append(v.a.transpose(1,0,2,3).reshape(v.d,v.z*v.w,4))
    v.save('fire','炉火','街具','camp',mount='fixture',tags="取暖 营地 火焰",rows=len(frames),fps=10)
    Image.fromarray(np.concatenate(frames)).save(OUT/'fire.png')


def run():
    OUT.mkdir(exist_ok=True,parents=True)
    tents()
    depot()
    reclaim()
    flames()
    META.write_text(json.dumps(CAT,ensure_ascii=False,indent=1)+'\n',encoding='utf8',newline='\n')
    print('PASS shelter kit',len(CAT),'models')


if __name__=='__main__':
    run()
