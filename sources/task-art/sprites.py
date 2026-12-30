import math,random,re
PAL=dict(
 bark='#6a4526',barkd='#4a2e18',barkl='#87592f',wood='#c99a5c',woodd='#a87a42',woodl='#e2ba7e',ring='#b5854a',
 gold='#e8bc48',goldd='#c0902c',goldl='#f8dc7c',green='#6fa83e',greend='#4c7f2a',greenl='#98cc58',straw='#d8b860',
 steel='#c4ccd4',steeld='#8a939c',steell='#eef2f6',iron='#4c535b',irond='#2e3338',ironl='#6e7680',
 rock='#8d959b',rockd='#6a7278',rockl='#b0b7bc',soil='#5a3d22',soild='#432c17',soill='#75522f',
 sack='#cdb184',sackd='#a88a5c',sackl='#e4cfa6',flour='#fbf6ea',cream='#f2e2bc',creamd='#d8c190',
 brick='#a8583c',brickd='#7f3e2a',brickl='#c67050',coal='#1c1e24',coall='#3a3e48',
 fire='#ff8a2c',firel='#ffd95e',fired='#d8401c',water='#4f86a8',waterl='#8fc4dc',waterd='#356580',
 red='#c8283a',redd='#8e1c2a',redl='#ec5a66',crust='#d98a32',crustd='#a85f1c',crustl='#f0b45c',burnt='#3a2416',
 leaf='#c8e87a',leafl='#e2f8a4',white='#ffffff',date='#5a3018',datel='#8a5030',fish='#9fc4d8',fishd='#6a94ac',black='#14161a',pink='#e8a090')
class S:
    def __init__(s): s.p=[]
    def box(s,x0,y0,x1,y1,c,z=0): return s.poly([(x0,y0),(x1,y0),(x1,y1),(x0,y1)],c,z)
    def poly(s,pts,c,z=0,smooth=False): s.p.append(('poly',[tuple(map(float,q)) for q in pts],c,z,smooth)); return s
    def ell(s,x,y,w,h,c,z=0,a=0):
        n=20; pts=[]
        for i in range(n):
            t=2*math.pi*i/n; u,v=w/2*math.cos(t),h/2*math.sin(t); r=math.radians(a)
            pts.append((x+u*math.cos(r)-v*math.sin(r),y+u*math.sin(r)+v*math.cos(r)))
        return s.poly(pts,c,z)
    def line(s,pts,r,c,z=0): s.p.append(('line',[tuple(map(float,q)) for q in pts],c,z,r)); return s
    def add(s,o,dx=0,dy=0,dz=0,k=1):
        for t,pts,c,z,x in o.p: s.p.append((t,[(a*k+dx,b*k+dy) for a,b in pts],c,z+dz,x*k if t=='line' else x))
        return s
    def rot(s,deg,ox=0,oy=0):
        o=S(); r=math.radians(deg); C,N=math.cos(r),math.sin(r)
        for t,pts,c,z,x in s.p: o.p.append((t,[(ox+(a-ox)*C-(b-oy)*N,oy+(a-ox)*N+(b-oy)*C) for a,b in pts],c,z,x))
        return o
    def tint(s,m):
        o=S(); o.p=[(t,pts,m.get(c,c),z,x) for t,pts,c,z,x in s.p]; return o
    def bbox(s):
        xs=[];ys=[]
        for t,pts,c,z,x in s.p:
            r=x if t=='line' else 0
            for a,b in pts: xs+=[a-r,a+r]; ys+=[b-r,b+r]
        return min(xs),min(ys),max(xs),max(ys)
    def clay(s,name,note):
        x0,y0,x1,y1=s.bbox(); used=[]
        for q in s.p:
            if q[2] not in used: used.append(q[2])
        L=[f'model {name} "{note}"','style painted round=0 shade=0 light=0 edges=0 grain=0 patina=0 warm=0']+[f'color {c} {PAL[c]}' for c in used]
        f=lambda v:('%.3f'%v).rstrip('0').rstrip('.')
        for t,pts,c,z,x in s.p:
            z=0.02*z
            if t=='poly': L.append('plate '+' '.join(f'{f(a)},{f(b-y0)}' for a,b in pts)+f' plane=side thick=0.03 at=0,0,{f(z)} color={c}')
            else: L.append('tube '+' '.join(f'{f(a)},{f(b-y0)},{f(z)}' for a,b in pts)+f' r={f(x)}x0.015 wide=side color={c}' if False else 'tube '+' '.join(f'{f(a)},{f(b-y0)},{f(z)}' for a,b in pts)+f' r={f(x)} color={c}')
        return '\n'.join(L)+'\n'
P={}
def sp(n,note):
    def d(fn): P[n]=(fn(),note); return fn
    return d
R=random.Random(4)
# ---------- farm
def wheat(seed,ripe=True):
    r=random.Random(seed); s=S()
    for i in range(5):
        x=-.24+i*.12+r.uniform(-.03,.03); h=2.0+r.uniform(-.25,.35); lean=(x)*.7+r.uniform(-.05,.05)
        top=(x+lean,h)
        s.line([(x*.55,0),(x*.8+lean*.2,h*.5),top],.018,'straw',i%2)
        s.line([(x*.55+.01,0.02),(x*.8+lean*.2+.012,h*.5)],.008,'goldd',i%2+1)
        # the ear: grains in two rows, whiskers over them
        a=math.degrees(math.atan2(lean*.8,h*.5)); e=S()
        for k in range(7):
            w=.115 if 0<k<6 else .085
            for sd in(-1,1): e.ell(sd*.042,.06+k*.078,.075,w,('gold' if (k+sd)%2 else 'goldd') if sd<0 else ('goldl' if k%2 else 'gold'),3,-sd*25)
        for k in range(5): e.line([(0,.3+k*.06),(.13*(k-2)/2,.66+.1*(2-abs(k-2)))],.006,'goldl',2)
        s.add(e.rot(-a),top[0],top[1]-.03,i%2)
    for sd,y in((-1,.55),(1,.8),(-1,1.05)):
        s.poly([(0.02*sd,y-.25),(sd*.2,y+.1),(sd*.42,y-.12),(sd*.2,y+.02)],'goldd' ,2)
    return s if ripe else s.tint(dict(gold='green',goldd='greend',goldl='greenl',straw='green'))
for n,seed in(('a',1),('b',5)):
    P['kt_wheat_'+n]=(wheat(seed),'ripe wheat'); P['kt_green_'+n]=(wheat(seed+9,False),'wheat that is still green')
for i,a in enumerate((28,58,86)): P[f'kt_wheat_f{i+1}']=(wheat(1).rot(a),'ripe wheat falling')
@sp('kt_stubble','what stands after the scythe')
def f():
    s=S()
    for i in range(6): x=-.2+i*.08; s.line([(x*.8,0),(x,.2+.06*(i%3))],.02,'straw' if i%2 else 'goldd',i%2)
    return s
def scythe():
    s=S(); s.line([(1.55,2.5),(1.2,1.7),(1.05,.9),(.72,.12)],.045,'woodd',1).line([(1.53,2.5),(1.18,1.7),(1.03,.9)],.016,'woodl',3)
    s.line([(1.2,1.75),(.92,1.85)],.035,'bark',2).line([(1.06,1.1),(.8,1.22)],.035,'bark',2)
    s.poly([(.82,.2),(.4,.26),(-.1,.22),(-.55,.1),(-.95,-.12),(-.5,-.0),(-.05,.06),(.35,.06),(.8,.03)],'steel',2)
    s.poly([(.8,.09),(.35,.12),(-.05,.12),(-.5,.05),(-.95,-.12),(-.5,-.0),(-.05,.06),(.35,.06),(.8,.03)],'steell',3)
    s.line([(.82,.2),(.4,.26),(-.1,.22),(-.55,.1)],.018,'steeld',3).box(.66,.0,.86,.26,'irond',3)
    return s
for i,a in enumerate((-22,0,20)): P[f'kt_scythe_{i+1}']=(scythe().rot(a,1.2,1.7),'a scythe')
@sp('kt_sheaf','a sheaf of wheat, bound')
def f():
    s=S()
    for i in range(13):
        x=(i-6)/6; s.line([(x*.62,0),(x*.2,1.05),(x*.85,2.0)],.035,'straw' if i%2 else 'goldd',i%2)
        e=S()
        for k in range(5):
            for sd in(-1,1): e.ell(sd*.045,k*.085,.085,.12,'goldl' if sd>0 and k%2 else 'gold',3,-sd*25)
        s.add(e.rot(-x*30),x*.85,2.0-.25*abs(x),1)
    s.box(-.3,.95,.3,1.17,'bark',4).box(-.3,1.03,.3,1.08,'barkl',5).poly([(.1,1.06),(.32,.62),(.2,.6),(.02,1.0)],'bark',5)
    return s
@sp('kt_loose','cut wheat lying loose')
def f():
    s=S()
    for i in range(11):
        y=.05+.045*(i%5); x=-1.1+.08*i; s.line([(x,y),(x+1.5,y+.04)],.022,'straw' if i%2 else 'goldd',i%3)
        for k in range(4): s.ell(x+1.5+k*.08,y+.05,.11,.08,'gold' if k%2 else 'goldl',i%3+1)
    return s
@sp('kt_ground','ploughed earth')
def f():
    s=S().box(-5,0,5,.62,'soil').box(-5,.54,5,.64,'soill',1); r=random.Random(3)
    for i in range(17): x=-4.8+i*.6; s.ell(x,.62,.5,.16,'soill' if i%2 else 'soil',1)
    for i in range(26): s.ell(r.uniform(-4.8,4.8),r.uniform(.06,.45),r.uniform(.12,.3),.07,'soild',2)
    return s
# ---------- wood
def rings(s,x,y,w,h,z=3):
    s.ell(x,y,w,h,'woodl',z).ell(x,y,w*.78,h*.78,'wood',z+1).ell(x,y,w*.68,h*.68,'woodl',z+2).ell(x,y,w*.45,h*.45,'wood',z+3).ell(x,y,w*.36,h*.36,'woodl',z+4).ell(x,y,w*.13,h*.13,'ring',z+5); return s
def bark(s,x0,y0,x1,y1,seed,z=0):
    r=random.Random(seed); s.box(x0,y0,x1,y1,'bark',z); n=int((x1-x0)/.13)
    for i in range(n):
        x=x0+.06+i*.13; y=y0+r.uniform(0,.2)
        while y<y1-.12:
            h=min(r.uniform(.25,.7),y1-y-.03); s.line([(x+r.uniform(-.02,.02),y),(x+r.uniform(-.03,.03),y+h)],.022,'barkd' if i%2 else 'barkl',z+1); y+=h+r.uniform(.06,.16)
    s.box(x0,y0,x0+.07,y1,'barkd',z+1).box(x1-.1,y0,x1,y1,'barkd',z+1); return s
@sp('kt_block','a chopping block')
def f():
    s=S(); s.ell(0,.12,3.0,.4,'barkd'); bark(s,-1.45,.1,1.45,1.0,2); rings(s,0,1.02,2.9,.5)
    s.line([(-.6,1.08),(-.1,.98)],.02,'ring',9).line([(.3,1.1),(.75,1.0)],.02,'ring',9); return s
@sp('kt_log','a log to split')
def f():
    s=S(); s.ell(0,.1,1.7,.3,'barkd'); bark(s,-.85,.1,.85,2.2,7); return rings(s,0,2.2,1.7,.42)
def half(sd):
    s=S(); s.poly([(0,0),(.62*sd,.05),(.72*sd,2.0),(.05*sd,2.2)],'bark')
    for i in range(3): s.line([(sd*(.42+i*.09),.15),(sd*(.46+i*.09),1.95)],.022,'barkd' if i%2 else 'barkl',1)
    s.poly([(0,0),(.36*sd,.02),(.38*sd,2.1),(.04*sd,2.2)],'woodl',2)
    for i in range(4): s.line([(sd*(.07+i*.075),.12),(sd*(.1+i*.07),2.05)],.012,'wood',3)
    return s
P['kt_half_l']=(half(-1).rot(16),'half a log'); P['kt_half_r']=(half(1).rot(-16),'half a log')
@sp('kt_split','split wood in a pile')
def f():
    s=S()
    for row,n in((0,5),(1,4),(2,3)):
        for i in range(n):
            x=(i-(n-1)/2)*.5; y=row*.4
            s.poly([(x-.24,y+.02),(x+.24,y+.02),(x+.16,y+.36),(x-.05,y+.41),(x-.2,y+.3)],'bark',row).poly([(x-.19,y+.06),(x+.19,y+.06),(x+.12,y+.31),(x-.04,y+.35),(x-.15,y+.27)],'woodl' if (i+row)%2 else 'wood',row+1).line([(x-.1,y+.12),(x+.1,y+.14)],.012,'ring',row+2)
    return s
def axe():
    s=S(); s.line([(0,0),(.05,.6),(0,1.2),(.02,2.05)],.075,'woodd',1).line([(-.02,.05),(.03,.6),(-.02,1.2),(0,2.0)],.022,'woodl',4)
    s.poly([(-.16,2.02),(-.2,1.62),(.12,1.62),(.3,1.55),(.55,1.32),(.7,1.3),(.78,1.65),(.74,2.02),(.62,2.3),(.5,2.28),(.3,2.02),(.12,1.98)],'iron',3)
    s.poly([(.55,1.32),(.7,1.3),(.78,1.65),(.74,2.02),(.62,2.3),(.5,2.28),(.6,2.0),(.63,1.65)],'steell',4)
    s.poly([(-.1,1.94),(-.13,1.8),(.4,1.8),(.42,1.92)],'ironl',4); s.ell(0,.03,.24,.18,'bark',3); return s
for i,a in enumerate((25,-20,-78)): P[f'kt_axe_{i+1}']=(axe().rot(a),'an axe')
# ---------- saw
@sp('kt_bench','a saw bench')
def f():
    s=S()
    for x in(-3.1,3.1):
        for d in(-1,1): s.poly([(x+d*.12,1.0),(x+d*.32,1.0),(x+d*.75,0),(x+d*.5,0)],'woodd').line([(x+d*.16,.95),(x+d*.55,.05)],.018,'woodl',1)
        s.box(x-.42,.32,x+.42,.46,'bark',2)
    s.box(-4,.95,4,1.25,'woodd',3).box(-4,1.17,4,1.27,'woodl',4)
    for x in(-3.4,-1.9,.3,2.2): s.line([(x,1.05),(x+1.1,1.07)],.014,'ring',4)
    return s
@sp('kt_logs','a long log')
def f():
    s=S().box(-3.4,0,3.4,1.3,'bark'); r=random.Random(8)
    for j in range(8):
        x=-3.3; y=.1+j*.155
        while x<3.0:
            w=r.uniform(.4,1.3); s.line([(x,y),(min(3.3,x+w),y+r.uniform(-.03,.03))],.024,'barkd' if j%2 else 'barkl',1); x+=w+r.uniform(.1,.3)
    s.box(-3.4,0,3.4,.12,'barkd',1).ell(1.4,.75,.42,.3,'barkd',2).ell(1.4,.75,.24,.16,'barkl',3)
    return rings(s,-3.4,.65,.62,1.3)
@sp('kt_saw','a saw for two')
def f():
    s=S(); top=[(-3.3,.42),(-1.5,.5),(0,.52),(1.5,.5),(3.3,.42)]; s.poly(top[::-1]+[(-3.3,.12),(-1.6,.02),(0,-.02),(1.6,.02),(3.3,.12)],'steel',1)
    s.line(top,.03,'steeld',2).line([(-3.2,.3),(0,.36),(3.2,.3)],.02,'steell',2)
    for i in range(27): x=-3.1+i*.238; y=.02+.1*(abs(x)/3.3)**2; s.poly([(x-.11,y+.04),(x+.11,y+.04),(x,y-.14)],'steeld',1)
    return s
def handle():
    s=S().line([(0,0),(0,1.0)],.13,'woodd',1).line([(-.05,.08),(-.05,.92)],.03,'woodl',6).ell(0,.02,.32,.16,'bark',5).ell(0,1.0,.32,.16,'bark',5); return s
P['kt_grip']=(handle(),'the grip of a saw')
@sp('kt_plank','a sawn plank')
def f():
    s=S().box(-1.1,0,1.1,.42,'wood').box(-1.1,.34,1.1,.42,'woodl',1).box(-1.1,0,1.1,.06,'woodd',1)
    for a,b,y in((-1,.2,.14),(-.4,.9,.24),(.1,1.0,.12)): s.line([(a,y),(b,y+.02)],.012,'ring',1)
    s.ell(-.5,.2,.2,.12,'ring',2); return s
# ---------- stone
@sp('kt_slab','a block of stone')
def f():
    s=S().poly([(-4.5,0),(4.5,0),(4.55,1.5),(4.4,3.0),(-4.4,3.05),(-4.55,1.4)],'rock').poly([(-4.4,2.75),(4.4,2.72),(4.4,3.0),(-4.4,3.05)],'rockl',1).poly([(-4.5,0),(4.5,0),(4.53,.3),(-4.52,.25)],'rockd',1); r=random.Random(2)
    for i in range(16): x,y=r.uniform(-4,3.6),r.uniform(.5,2.5); s.poly([(x,y),(x+r.uniform(.3,.7),y+.05),(x+.5,y+.22),(x+.1,y+.2)],'rockl' if i%2 else 'rockd',2)
    return s
SLAB=(-4.25,-2.12,0,2.12,4.25) # where the block breaks: at the three wedges
def slabpart(k): # one of the four pieces of a block, its left edge at 0
    w=SLAB[k+1]-SLAB[k]; e=[(.02,.8),(.2,1.5),(0,2.3),(.12,3.02)]; l=[(0,0)]+(e if k>0 else [(-.05,1.5),(.1,3.0)]); g=[(w,0)]+([(w+x-.04,y) for x,y in e] if k<3 else [(w+.05,1.5),(w-.1,3.0)])
    s=S().poly(l+g[::-1],'rock').poly([(.12,2.75),(w-.06,2.72),(g[-1][0],g[-1][1]),(l[-1][0],l[-1][1])],'rockl',1); r=random.Random(5+k)
    if k>0: s.poly(l+[(l[-1][0]+.2,3.02),(.2,2.3),(.42,1.5),(.24,.8),(.2,0)],'rockl',2)
    if k<3: s.poly(g+[(g[-1][0]-.22,3.02),(w-.24,2.3),(w-.04,1.5),(w-.24,.8),(w-.26,0)],'rockd',2)
    for i in range(4): x,y=r.uniform(.45,w-.95),r.uniform(.3,2.3); s.poly([(x,y),(x+.5,y+.05),(x+.45,y+.22),(x+.1,y+.2)],'rockl' if i%2 else 'rockd',3)
    return s
for k in range(4): P[f'kt_slab_{k+1}']=(slabpart(k),'a quarter of a block')
@sp('kt_wedge','an iron wedge')
def f(): return S().poly([(-.26,1.3),(.26,1.3),(.07,0),(-.07,0)],'steel').poly([(.05,1.3),(.26,1.3),(.07,0),(0,0)],'steeld',1).box(-.33,1.22,.33,1.42,'ironl',2).box(-.33,1.36,.33,1.42,'steell',3)
def sledge():
    s=S().line([(0,0),(0,2.1)],.07,'woodd',1).line([(-.03,.05),(-.03,2.0)],.02,'woodl',4).poly([(-.55,1.75),(.55,1.75),(.6,1.85),(.6,2.2),(.55,2.3),(-.55,2.3),(-.6,2.2),(-.6,1.85)],'iron',3).box(-.6,2.12,.6,2.24,'ironl',4).box(-.6,1.83,-.46,2.22,'steel',4).box(.46,1.83,.6,2.22,'steel',4).ell(0,.03,.2,.16,'bark',3); return s
for i,a in enumerate((8,-40,-88)): P[f'kt_sledge_{i+1}']=(sledge().rot(a),'a sledgehammer')
def pebble(seed,c,cd,cl):
    r=random.Random(seed); pts=[(math.cos(t)*(.3+r.uniform(-.05,.05)),.24+math.sin(t)*(.23+r.uniform(-.04,.04))) for t in [k*math.pi/4+.2 for k in range(8)]]
    s=S().poly(pts,cd); s.poly([(x*.86-.02,.24+(y-.24)*.82+.03) for x,y in pts],c,1); s.poly([(x*.45-.07,.24+(y-.24)*.4+.09) for x,y in pts],cl,2); return s
P['kt_peb_1']=(pebble(1,'rock','rockd','rockl'),'gravel'); P['kt_peb_2']=(pebble(4,'soill','soil','sackd'),'gravel'); P['kt_peb_3']=(pebble(7,'rockd','iron','rock'),'gravel')
P['kt_nug_1']=(pebble(2,'gold','goldd','goldl').ell(.12,.36,.07,.07,'white',4),'a nugget of gold'); P['kt_nug_2']=(pebble(9,'goldl','goldd','white'),'a nugget of gold')
P['kt_coal_1']=(pebble(3,'coal','black','coall'),'coal'); P['kt_coal_2']=(pebble(6,'coal','black','ironl'),'coal')
P['kt_ore_1']=(pebble(5,'rock','rockd','rockl').ell(.1,.3,.2,.13,'brickl',4).ell(-.12,.16,.16,.1,'brick',4),'iron ore'); P['kt_ore_2']=(pebble(1,'rockd','iron','rock').ell(-.08,.3,.22,.12,'brickl',4).ell(.13,.17,.14,.11,'brick',4),'iron ore')
P['kt_stone_1']=(pebble(5,'rock','rockd','rockl'),'a stone'); 
def tray(ground,gd,gl,seed):
    s=S().box(-4.5,0,4.5,4.4,'bark').box(-4.5,4.22,4.5,4.4,'barkl',1).box(-4.5,0,4.5,.1,'barkd',1)
    for x in(-4.35,4.35): s.box(x-.15,0,x+.15,4.4,'barkd',1)
    s.box(-4.2,.22,4.2,4.15,ground,2); r=random.Random(seed)
    for i in range(34):
        x,y=r.uniform(-3.9,3.6),r.uniform(.4,3.9); s.line([(x,y),(x+r.uniform(.2,.5),y+r.uniform(-.04,.04))],.02,gl if i%2 else gd,3)
    s.box(-4.2,4.0,4.2,4.15,gd,3)
    for x in(-4.36,4.36):
        for y in(.3,2.2,4.1): s.ell(x,y,.12,.12,'ironl',5)
    return s
P['kt_pan']=(tray('water','waterd','waterl',1),'a trough of water'); P['kt_cart']=(tray('soill','soil','sackd',2),'a cart'); P['kt_bed_leaf']=(tray('greend','green','green',3),'leaves')
P['kt_bed_sand']=(tray('sack','sackd','sackl',4),'a mat')
# ---------- sacks, mill
def sack(fill,open_=True):
    s=S().poly([(-.75,0),(.75,0),(.88,.5),(.8,1.3),(.6,1.75),(-.6,1.75),(-.8,1.3),(-.88,.5)],'sack').poly([(.35,0),(.75,0),(.88,.5),(.8,1.3),(.6,1.75),(.42,1.75),(.6,1.2),(.62,.5)],'sackd',1)
    for x in(-.5,-.15,.2): s.line([(x,.15),(x*1.15,.8),(x*.9,1.5)],.014,'sackd',1)
    if open_:
        s.ell(0,1.78,1.36,.42,'sackd',2).ell(0,1.84,1.2,.36,fill[0],3)
        for i in range(12): r=random.Random(i); s.ell(r.uniform(-.45,.45),1.88+r.uniform(-.05,.18),.16,.1,fill[1+i%2],4)
        s.line([(-.68,1.76),(-.3,1.62),(.3,1.62),(.68,1.76)],.05,'sackl',5)
    else:
        s.poly([(-.6,1.7),(.6,1.7),(.2,2.0),(-.2,2.0)],'sack',2).poly([(-.2,2.04),(.2,2.04),(.42,2.42),(.1,2.3),(-.12,2.44),(-.4,2.36)],'sackl',2)
    return s
P['kt_sack_wheat']=(sack(('gold','goldl','goldd')),'a sack of wheat'); P['kt_sack_flour']=(sack(('flour','white','cream')),'a sack of flour'); P['kt_sack_tied']=(sack(None,False).box(-.24,1.95,.24,2.1,'bark',6).line([(.2,2.0),(.45,1.75)],.03,'bark',6),'a tied sack')
P['kt_sack_loose']=(sack(None,False),'a sack to tie')
def millwheel(a):
    s=S().ell(0,0,3.3,3.3,'rockd').ell(0,0,3.1,3.1,'rock',1)
    for k in range(8):
        t=math.radians(a+k*45); s.line([(.62*math.cos(t),.62*math.sin(t)),(1.42*math.cos(t+.25),1.42*math.sin(t+.25))],.035,'rockd',2)
    for k in range(4):
        t=math.radians(a+k*45); d=(math.cos(t),math.sin(t)); s.line([(-1.9*d[0],-1.9*d[1]),(1.9*d[0],1.9*d[1])],.09,'woodd',4)
        s.line([(-1.8*d[0]-.02,-1.8*d[1]+.03),(1.8*d[0]-.02,1.8*d[1]+.03)],.022,'woodl',9)
    return s.ell(0,0,1.0,1.0,'bark',8).ell(0,0,.8,.8,'barkl',9).ell(0,0,.3,.3,'iron',10)
P['kt_wheel_1']=(millwheel(0),'a mill wheel'); P['kt_wheel_2']=(millwheel(22.5),'a mill wheel')
def knob(c,cd,cl): return S().ell(0,0,.74,.74,cd).ell(-.02,.03,.6,.6,c,1).ell(-.12,.13,.22,.18,cl,2)
P['kt_knob']=(knob('woodd','bark','woodl'),'a handle'); P['kt_knob_on']=(knob('firel','fire','white'),'the next handle')
# ---------- bakery
@sp('kt_jug','a jug of water')
def f(): return S().poly([(-.5,0),(.5,0),(.68,.5),(.6,1.1),(.38,1.45),(.42,1.8),(-.42,1.8),(-.38,1.45),(-.6,1.1),(-.68,.5)],'brick').poly([(.2,0),(.5,0),(.68,.5),(.6,1.1),(.38,1.45),(.42,1.8),(.22,1.8),(.2,1.4),(.36,1.0),(.4,.5)],'brickd',1).box(-.63,.62,.63,.78,'cream',2).ell(0,1.8,.84,.24,'brickd',2).ell(0,1.81,.7,.18,'waterl',3).line([(.4,1.55),(.85,1.4),(.82,.95),(.6,.75)],.06,'brickd',1)
@sp('kt_trough','a kneading trough')
def f():
    s=S().poly([(-3.3,0),(3.3,0),(3.6,1.5),(-3.6,1.5)],'woodd').box(-3.7,1.36,3.7,1.56,'woodl',2).box(-3.3,0,3.3,.1,'bark',1)
    for y in(.4,.75,1.1): s.line([(-3.3,y),(3.3,y+.02)],.014,'ring',1)
    for x in(-2.6,2.6): s.box(x-.12,0,x+.12,1.4,'bark',1)
    return s
@sp('kt_dough','dough')
def f(): return S().poly([(-2.6,0),(2.6,0),(2.75,.5),(2.2,1.0),(1.2,1.2),(0,1.28),(-1.3,1.18),(-2.3,.95),(-2.75,.45)],'cream',0,True).ell(-.9,.85,1.7,.4,'flour',1).ell(1.4,.6,1.0,.25,'flour',1).line([(-2.2,.3),(-.6,.2),(1.2,.28)],.025,'creamd',1)
P['kt_bulge']=(S().ell(0,.42,1.35,.9,'creamd').ell(0,.46,1.2,.78,'cream',1).ell(-.18,.62,.6,.3,'white',2),'dough that rises')
P['kt_lump']=(S().ell(0,.5,1.9,1.0,'creamd').ell(0,.54,1.8,.9,'cream',1).ell(-.3,.75,.8,.3,'flour',2),'a lump of dough')
@sp('kt_oven','a brick oven')
def f():
    s=S().box(-2.8,0,2.8,4.2,'brickd'); 
    for r in range(12):
        for i in range(7):
            x=-2.76+i*.84-(r%2)*.42; x0,x1=max(-2.76,x),min(2.76,x+.78)
            if x1-x0>.1: s.box(x0,.04+r*.35,x1,.33+r*.35,'brick' if (r*3+i)%4 else 'brickl',1)
    arch=[(-1.8,.55),(1.8,.55),(1.8,1.9)]+[(1.8*math.cos(t),1.9+1.15*math.sin(t)) for t in [k*math.pi/10 for k in range(1,10)]]+[(-1.8,1.9)]
    big=[(x*1.16,.3+(y-.3)*1.1) for x,y in arch]; s.poly(big,'rockd',2).poly(arch,'black',3); s.box(-1.8,.55,1.8,.72,'fired',4)
    for i in range(11): x=-1.6+i*.32; s.poly([(x-.2,.68),(x+.2,.68),(x+.03,1.0+.22*(i%3))],'fire' if i%2 else 'fired',5).poly([(x-.1,.68),(x+.1,.68),(x+.02,.85+.1*(i%3))],'firel',6)
    return s.box(-3.0,4.05,3.0,4.3,'rockd',4)
def loaf(c,cd,cl):
    s=S().ell(0,.48,2.1,.98,cd).ell(0,.53,2.0,.86,c,1)
    for x in(-.55,0,.55): s.poly([(x-.16,.45),(x-.04,.42),(x+.24,.82),(x+.1,.84)],cl,2)
    return s
P['kt_loaf_1']=(loaf('cream','creamd','flour'),'pale bread'); P['kt_loaf_2']=(loaf('crust','crustd','crustl'),'golden bread'); P['kt_loaf_3']=(loaf('burnt','black','bark'),'burnt bread')
# ---------- smithy
@sp('kt_forge','a forge')
def f():
    s=S().box(-2.6,0,2.6,2.0,'brickd')
    for r in range(6):
        for i in range(7):
            x=-2.56+i*.8-(r%2)*.4; x0,x1=max(-2.56,x),min(2.56,x+.74)
            if x1-x0>.1: s.box(x0,.03+r*.33,x1,.31+r*.33,'brick' if (r*5+i)%4 else 'brickl',1)
    s.box(-2.8,1.95,2.8,2.2,'rockd',3).box(-2.8,2.12,2.8,2.22,'rock',4)
    for i in range(16): x=-2.2+i*.29; s.ell(x,2.3+.08*(i%2),.42,.3,'coal' if i%3 else 'fired',4).ell(x+.05,2.34+.08*(i%2),.2,.13,'fire' if i%2 else 'coall',5)
    return s
def flames(k):
    s=S()
    for i in range(9): x=-1.6+i*.4; h=.6+.35*((i*2+k)%3); s.poly([(x-.28,0),(x+.28,0),(x+.18,h*.5),(x+.05*(1 if (i+k)%2 else -1),h),(x-.16,h*.45)],'fire' if (i+k)%2 else 'fired').poly([(x-.14,0),(x+.14,0),(x+.02,h*.6)],'firel',1)
    return s
P['kt_fire_1']=(flames(0),'fire'); P['kt_fire_2']=(flames(1),'fire')
def bellows(h):
    s=S(); t=h; s.poly([(-1.1,0),(.95,.0),(1.1,.12),(.95,.24),(-1.1,.2)],'woodd',2); s.poly([(-1.1,t),(.9,.3),(1.0,.42),(-1.1,t+.22)],'woodd',2).line([(-1.05,t+.18),(.9,.42)],.02,'woodl',4)
    for i in range(4): a=.18+(t-.18)*i/4; b=.18+(t-.18)*(i+1)/4; s.poly([(-1.02,a),(.92,.2+i*.03),(.92,.23+i*.03),(-1.02,b)],'redd' if i%2 else 'red',1)
    return s.poly([(.92,.08),(1.75,.16),(1.75,.3),(.92,.4)],'iron',3).line([(-1.05,t+.1),(-1.6,t+.2)],.07,'bark',3)
P['kt_bellows_1']=(bellows(1.35),'bellows, full'); P['kt_bellows_2']=(bellows(.5),'bellows, pressed')
@sp('kt_anvil','an anvil on its block')
def f():
    s=S(); bark(s,-1.2,0,1.2,1.4,4); s.box(-1.25,1.0,1.25,1.12,'iron',3)
    s.poly([(-1.0,1.4),(1.0,1.4),(.7,1.7),(.6,2.0),(1.4,2.3),(1.4,2.62),(-1.5,2.62),(-2.6,2.5),(-1.6,2.2),(-.6,2.0),(-.7,1.7)],'iron',4).poly([(-2.6,2.5),(-1.5,2.5),(1.4,2.5),(1.4,2.62),(-1.5,2.62)],'steel',5).poly([(.45,1.45),(.95,1.4),(.7,1.7),(.6,2.0),(1.35,2.3),(.3,2.1)],'irond',5); return s
def hammer():
    return S().line([(0,0),(0,1.5)],.07,'woodd',1).line([(-.03,.05),(-.03,1.4)],.02,'woodl',4).poly([(-.42,1.3),(.36,1.3),(.4,1.72),(-.42,1.72)],'iron',3).box(-.5,1.27,-.36,1.75,'steel',4).poly([(.36,1.32),(.75,1.46),(.75,1.56),(.38,1.7)],'ironl',3).box(-.42,1.6,.36,1.72,'ironl',4)
for i,a in enumerate((70,30,-10)): P[f'kt_hammer_{i+1}']=(hammer().rot(a),'a hammer')
def bar(c,cl): return S().poly([(-1.8,0),(1.5,0),(2.1,.22),(1.5,.42),(-1.8,.42)],c).poly([(-1.8,.26),(1.45,.26),(1.75,.34),(1.5,.42),(-1.8,.42)],cl,1)
for i,(c,cl) in enumerate((('iron','ironl'),('fired','fire'),('fire','firel'),('firel','white'))): P[f'kt_bar_{i+1}']=(bar(c,cl),'an iron bar')
@sp('kt_tub','a tub of water')
def f():
    s=S().poly([(-2.3,0),(2.3,0),(2.6,1.8),(-2.6,1.8)],'woodd')
    for i in range(9): x=-2.2+i*.55; s.line([(x*.98,.05),(x*1.1,1.75)],.02,'bark',1)
    return s.box(-2.45,.35,2.45,.52,'iron',2).box(-2.58,1.25,2.58,1.42,'iron',2).ell(0,1.82,5.2,.62,'woodl',3).ell(0,1.83,4.85,.5,'water',4).line([(-1.4,1.9),(-.3,1.93)],.025,'waterl',6).line([(.4,1.75),(1.6,1.78)],.025,'waterl',6)
# ---------- kitchen
@sp('kt_pot','a pot of jam')
def f(): return S().poly([(-1.3,0),(1.3,0),(1.75,.6),(1.8,1.3),(1.6,1.9),(-1.6,1.9),(-1.8,1.3),(-1.75,.6)],'iron').poly([(.7,0),(1.3,0),(1.75,.6),(1.8,1.3),(1.6,1.9),(1.2,1.9),(1.35,1.2),(1.2,.5)],'irond',1).line([(-1.4,.6),(-1.45,1.4)],.05,'ironl',2).ell(0,1.92,3.4,.62,'irond',2).ell(0,1.93,3.05,.48,'red',3).ell(-.6,1.98,.7,.16,'redl',4).ell(.6,1.88,.4,.12,'redl',4).ell(.1,2.0,.25,.1,'redl',4)
@sp('kt_potface','jam in a pot from above')
def f():
    s=S().ell(0,0,4.6,4.6,'irond').ell(0,0,4.3,4.3,'iron',1).ell(0,0,4.0,4.0,'redd',2)
    for k in range(9): t=k*.7; r=.35+k*.17; s.ell(r*math.cos(t),r*math.sin(t),.5,.26,'red' if k%2 else 'redl',3,math.degrees(t)+90)
    return s
def jar(c,cd,cl,bits):
    s=S().poly([(-.7,0),(.7,0),(.78,.15),(.78,1.1),(.55,1.38),(-.55,1.38),(-.78,1.1),(-.78,.15)],'waterl').poly([(-.66,.06),(.66,.06),(.7,.18),(.7,1.02),(-.7,1.02),(-.7,.18)],c,1)
    r=random.Random(3)
    for i in range(bits): s.ell(r.uniform(-.5,.5),r.uniform(.2,.95),.26,.25,cd if i%2 else cl,2)
    return s.box(-.62,.7,-.52,1.15,'white',4).box(-.6,1.34,.6,1.6,'woodd',3).box(-.6,1.5,.6,1.6,'woodl',4)
P['kt_jar_1']=(jar('red','redd','redl',14),'berries'); P['kt_jar_2']=(jar('flour','cream','white',6),'sugar'); P['kt_jar_3']=(jar('crust','crustd','crustl',4),'honey'); P['kt_jar_4']=(jar('green','greend','greenl',10),'apples')
# ---------- gardens
P['kt_cherry_1']=(S().line([(0,.5),(.1,.85)],.03,'greend').ell(0,.28,.6,.58,'redd').ell(-.02,.3,.52,.5,'red',1).ell(-.1,.4,.16,.13,'redl',2),'a ripe coffee cherry')
P['kt_cherry_2']=(P['kt_cherry_1'][0].tint(dict(redd='greend',red='green',redl='greenl')),'a green coffee cherry')
def tealeaf(c,cd,cl):
    o=[(0,0),(.2,.3),(.26,.62),(.14,.95),(0,1.2),(-.14,.95),(-.26,.62),(-.2,.3)]
    s=S().poly(o,c).poly([(0,0),(.2,.3),(.26,.62),(.14,.95),(0,1.2)],cd,1).line([(0,-.15),(0,1.05)],.02,cl,2)
    for y in(.3,.52,.74): s.line([(0,y),(.17,y+.14)],.01,cl,2).line([(0,y),(-.17,y+.14)],.01,cd,2)
    return s
P['kt_tea_1']=(tealeaf('leaf','greenl','leafl').rot(35),'a young tea leaf'); P['kt_tea_2']=(tealeaf('leaf','greenl','leafl').rot(-50),'a young tea leaf'); P['kt_tea_3']=(tealeaf('greend','soild','green').tint(dict(soild='greend')).rot(20),'an old tea leaf'); P['kt_tea_4']=(tealeaf('green','greend','greend').rot(-65),'an old tea leaf')
P['kt_date_1']=(S().ell(0,.42,.52,.84,'burnt').ell(-.02,.44,.44,.74,'date',1).ell(-.1,.56,.1,.36,'datel',2).ell(0,.82,.2,.1,'sackd',2),'a ripe date'); P['kt_date_2']=(P['kt_date_1'][0].tint(dict(burnt='goldd',date='gold',datel='goldl')),'a date that is not ripe')
# ---------- smokehouse
def fish():
    s=S().poly([(-.75,.3),(-.45,.52),(0,.6),(.4,.5),(.72,.3),(.4,.12),(0,.02),(-.45,.1)],'fish').poly([(.62,.3),(1.0,.58),(.93,.3),(1.0,.04)],'fishd',0).poly([(-.6,.38),(-.3,.55),(0,.6),(.4,.5),(.6,.38),(0,.44)],'fishd',1).poly([(-.1,.58),(.2,.78),(.3,.54)],'fishd',0)
    for x in(-.15,.08,.31): s.line([(x,.18),(x+.06,.3),(x,.42)],.012,'steell',2)
    return s.ell(-.52,.36,.11,.11,'white',3).ell(-.53,.36,.055,.055,'black',4).line([(-.32,.16),(-.27,.32),(-.33,.46)],.015,'fishd',2)
P['kt_fish']=(fish(),'a fish'); P['kt_fish_up']=(fish().rot(90).line([(-.3,.98),(-.3,1.35)],.02,'sackd',0),'a fish on a string')
@sp('kt_pole','a pole to hang things on')
def f():
    s=S().line([(-4.4,.12),(4.4,.12)],.11,'bark').line([(-4.3,.17),(4.3,.17)],.025,'barkl',5)
    return s
# ---------- firework workshop
def rocket(c,cd,cl):
    return (S().line([(0,-.1),(0,.7)],.035,'bark').poly([(-.17,.35),(.17,.35),(.17,1.05),(-.17,1.05)],c,1).poly([(.05,.35),(.17,.35),(.17,1.05),(.05,1.05)],cd,2)
        .line([(-.1,.42),(-.1,.98)],.025,cl,2).poly([(-.24,1.05),(.24,1.05),(0,1.4)],'gold',2).poly([(.04,1.05),(.24,1.05),(0,1.4)],'goldd',3).box(-.19,.62,.19,.74,'gold',3))
P['kt_rocket_1']=(rocket('red','redd','redl'),'a red rocket'); P['kt_rocket_2']=(rocket('crustl','crust','goldl'),'a golden rocket')
P['kt_rocket_3']=(rocket('green','greend','greenl'),'a green rocket'); P['kt_rocket_4']=(rocket('water','waterd','waterl'),'a blue rocket')
@sp('kt_firewood','firewood')
def f():
    s=S()
    for i,(x,y) in enumerate(((-.3,.15),(.3,.15),(0,.42))): s.ell(x,y,.52,.32,'bark',i).ell(x,y,.42,.25,'woodl',i+1).ell(x,y,.24,.13,'wood',i+2)
    return s
@sp('kt_cloud','a cloud')
def f(): return S().ell(-.8,.35,1.3,.6,'white').ell(.8,.32,1.4,.55,'white').ell(0,.55,1.4,.9,'white').ell(0,.25,2.8,.42,'steell',1)
@sp('kt_tree','a far tree')
def f(): return S().box(-.12,0,.12,.7,'bark').poly([(-.9,.6),(.9,.6),(0,1.7)],'greend',1).poly([(-.72,1.1),(.72,1.1),(0,2.1)],'green',2).poly([(-.5,1.6),(.5,1.6),(0,2.5)],'green',3)
