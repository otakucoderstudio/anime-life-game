import math, random, os
from PIL import Image, ImageDraw, ImageFont, ImageFilter
K=2; W,H=540,1170
def set_size(w,h):
    # screens are not all 540x1170: layouts follow the real screen aspect (see gen_phones.screens)
    global W,H; W,H=w,h
def hx(c):
    c=c.lstrip('#'); return tuple(int(c[i:i+2],16) for i in (0,2,4))
def lum(c): return 0.3*c[0]+0.59*c[1]+0.11*c[2]
def mix(a,b,t): return tuple(int(a[i]*(1-t)+b[i]*t) for i in range(3))
_F={}
def font(sz):
    sz=int(sz*K)
    if sz not in _F:
        _F[sz]=ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",sz)
    return _F[sz]
class C:
    def __init__(s,bg1,bg2):
        s.im=Image.new('RGBA',(W*K,H*K)); d=ImageDraw.Draw(s.im)
        for y in range(H*K):
            t=y/(H*K); d.line([(0,y),(W*K,y)],fill=mix(bg1,bg2,t)+(255,))
    def _lay(s,box,pad=0):
        x0,y0,x1,y1=[int(v*K) for v in box]; x0=max(0,x0-pad);y0=max(0,y0-pad);x1=min(W*K,x1+pad);y1=min(H*K,y1+pad)
        return x0,y0,x1,y1
    def draw(s,box,fn,blur=0,pad=0):
        # fn(ImageDraw, ox, oy) draws in layer px coords offset
        p=int(blur*K*3)+pad; x0,y0,x1,y1=s._lay(box,p)
        L=Image.new('RGBA',(x1-x0,y1-y0)); d=ImageDraw.Draw(L)
        fn(d,x0,y0)
        if blur: L=L.filter(ImageFilter.GaussianBlur(blur*K))
        s.im.alpha_composite(L,(x0,y0))
    def shape(s,box,kind,fill=None,outline=None,w=1,r=8,blur=0,corners=None):
        bx=box if kind=='poly' else [box[0],box[1],box[2],box[3]]
        def fn(d,ox,oy):
            b=None if kind=='poly' else [bx[0]*K-ox,bx[1]*K-oy,bx[2]*K-ox,bx[3]*K-oy]
            kw=dict(fill=fill,outline=outline,width=int(w*K) if outline else 0)
            if kind=='rr': d.rounded_rectangle(b,r*K,corners=corners,**kw)
            elif kind=='el': d.ellipse(b,**kw)
            elif kind=='poly':
                d.polygon([((x*K)-ox,(y*K)-oy) for x,y in box],fill=fill)
                if outline: d.line([((x*K)-ox,(y*K)-oy) for x,y in list(box)+[box[0]]],fill=outline,width=int(w*K),joint='curve')
        if kind=='poly':
            xs=[p[0] for p in box]; ys=[p[1] for p in box]; area=(min(xs),min(ys),max(xs),max(ys))
        else: area=bx
        s.draw(area,fn,blur,pad=int(w*K)+2)
    def line(s,pts,col,w=2,blur=0):
        xs=[p[0] for p in pts]; ys=[p[1] for p in pts]
        def fn(d,ox,oy): d.line([(x*K-ox,y*K-oy) for x,y in pts],fill=col,width=max(1,int(w*K)),joint='curve')
        s.draw((min(xs)-w,min(ys)-w,max(xs)+w,max(ys)+w),fn,blur,pad=4)
    def text(s,xy,t,sz,col,anchor='la',blur=0):
        f=font(sz)
        def fn(d,ox,oy): d.text((xy[0]*K-ox,xy[1]*K-oy),t,font=f,fill=col,anchor=anchor)
        wd=len(t)*sz*0.8+20
        s.draw((xy[0]-wd,xy[1]-sz*1.5,xy[0]+wd,xy[1]+sz*1.5),fn,blur)
    def save(s,p): s.im.convert('RGB').resize((W,H),Image.LANCZOS).save(p)

# ---- glyphs, unit box (x,y,s) ----
def glyph(c,name,x,y,s,col,lw=None):
    lw=lw or max(2,s*0.07); P=lambda u,v:(x+u*s,y+v*s)
    def rr(a,b,cc,dd,r=0.1,fill=None,out=True): c.shape((x+a*s,y+b*s,x+cc*s,y+dd*s),'rr',fill=fill,outline=col if out else None,w=lw,r=r*s)
    def el(a,b,cc,dd,fill=None,out=True): c.shape((x+a*s,y+b*s,x+cc*s,y+dd*s),'el',fill=fill,outline=col if out else None,w=lw)
    L=lambda pts:c.line([P(*p) for p in pts],col,lw)
    if name=='Phone': rr(.3,.12,.7,.88,.1); el(.46,.76,.54,.84,fill=col,out=False); L([(.42,.2),(.58,.2)])
    elif name=='Msgs': rr(.12,.18,.88,.7,.14); c.shape([P(.3,.7),P(.3,.9),P(.5,.7)],'poly',fill=col)
    elif name=='Mail': rr(.1,.22,.9,.78,.08); L([(.1,.26),(.5,.56),(.9,.26)])
    elif name=='Maps': el(.28,.1,.72,.54); c.shape([P(.3,.45),P(.7,.45),P(.5,.9)],'poly',fill=col); el(.42,.24,.58,.4,fill=col,out=False)
    elif name=='Music': el(.18,.62,.44,.86,fill=col,out=False); L([(.42,.74),(.42,.14),(.82,.24),(.82,.5)]); el(.58,.5,.82,.72,fill=col,out=False)
    elif name=='Photos': rr(.1,.2,.9,.8,.1); c.shape([P(.15,.76),P(.4,.45),P(.58,.65),P(.7,.52),P(.86,.76)],'poly',fill=col); el(.64,.28,.78,.42,fill=col,out=False)
    elif name=='Shop': rr(.18,.34,.82,.88,.08); L([(.35,.34),(.35,.24),(.5,.12),(.65,.24),(.65,.34)])
    elif name=='Bank': c.shape([P(.5,.1),P(.9,.34),P(.1,.34)],'poly',fill=col); [rr(.18+i*.24,.42,.28+i*.24,.74,.02,fill=col,out=False) for i in range(3)]; rr(.1,.8,.9,.88,.02,fill=col,out=False)
    elif name=='Jobs': rr(.1,.3,.9,.8,.1); L([(.36,.3),(.36,.2),(.64,.2),(.64,.3)]); L([(.1,.52),(.9,.52)])
    elif name=='Notes': rr(.2,.1,.8,.9,.08); [L([(.32,.3+i*.18),(.68,.3+i*.18)]) for i in range(3)]
    elif name=='Clock': el(.12,.12,.88,.88); L([(.5,.28),(.5,.5),(.66,.58)])
    elif name=='Food': c.shape([P(.1,.5),P(.9,.5),P(.78,.78),P(.5,.9),P(.22,.78)],'poly',fill=col); L([(.55,.4),(.78,.1)]); L([(.68,.42),(.9,.14)]); L([(.3,.42),(.38,.3),(.46,.42)])
    elif name=='Train': rr(.24,.12,.76,.74,.14); rr(.32,.22,.68,.44,.04,fill=col,out=False); el(.32,.58,.4,.66,fill=col,out=False); el(.6,.58,.68,.66,fill=col,out=False); L([(.3,.74),(.2,.9)]); L([(.7,.74),(.8,.9)])
    elif name=='News': rr(.12,.14,.88,.86,.06); rr(.22,.24,.5,.5,.02,fill=col,out=False); [L([(.6,.28+i*.1),(.8,.28+i*.1)]) for i in range(3)]; L([(.22,.66),(.8,.66)]); L([(.22,.76),(.8,.76)])
    elif name=='Game': rr(.08,.3,.92,.72,.2); L([(.28,.4),(.28,.62)]); L([(.18,.51),(.38,.51)]); el(.62,.4,.7,.48,fill=col,out=False); el(.74,.5,.82,.58,fill=col,out=False)
    elif name=='Settings':
        el(.28,.28,.72,.72)
        for i in range(8):
            a=math.radians(45*i); L([(.5+.24*math.cos(a),.5+.24*math.sin(a)),(.5+.4*math.cos(a),.5+.4*math.sin(a))])
        el(.42,.42,.58,.58,fill=col,out=False)
    elif name=='Flash': c.shape([P(.55,.1),P(.3,.55),P(.5,.55),P(.42,.9),P(.72,.4),P(.52,.4)],'poly',fill=col)
    elif name=='Camera': rr(.1,.28,.9,.8,.1); el(.34,.36,.66,.7); L([(.3,.28),(.36,.18),(.64,.18),(.7,.28)])
    elif name=='Chevron': L([(.2,.65),(.5,.4),(.8,.65)])
NAMES=["Phone","Msgs","Mail","Maps","Music","Photos","Shop","Bank","Jobs","Notes","Clock","Food","Train","News","Game","Settings"]

# ---- tile shapes ----
def tile(c,x,y,s,style,T,name,glow=True,shadow=True):
    fill,bord,acc=T['tile'],T['border'],T['accent']; box=(x,y,x+s,y+s)
    def shp(f=None,o=None,w=1,blur=0,off=(0,0),sc=1.0):
        a=s*(1-sc)/2; b=(x+a+off[0],y+a+off[1],x+s-a+off[0],y+s-a+off[1])
        if style in('circle','bubble'): c.shape(b,'el',fill=f,outline=o,w=w,blur=blur)
        elif style=='hex':
            cx,cy=(b[0]+b[2])/2,(b[1]+b[3])/2; r=(b[2]-b[0])/2
            c.shape([(cx+r*math.cos(math.radians(60*i+30)),cy+r*math.sin(math.radians(60*i+30))) for i in range(6)],'poly',fill=f,outline=o,w=w,blur=blur)
        elif style=='pixel':
            q=(b[2]-b[0])*0.16; x0,y0,x1,y1=b
            c.shape([(x0+q,y0),(x1-q,y0),(x1-q,y0+q),(x1,y0+q),(x1,y1-q),(x1-q,y1-q),(x1-q,y1),(x0+q,y1),(x0+q,y1-q),(x0,y1-q),(x0,y0+q),(x0+q,y0+q)],'poly',fill=f,outline=o,w=w,blur=blur)
        elif style=='fold':
            x0,y0,x1,y1=b; q=(x1-x0)*0.3
            c.shape([(x0,y0),(x1-q,y0),(x1,y0+q),(x1,y1),(x0,y1)],'poly',fill=f,outline=o,w=w,blur=blur)
        elif style=='leaf': c.shape(b,'rr',fill=f,outline=o,w=w,r=s*0.46,blur=blur,corners=(True,False,True,False))
        elif style=='square': c.shape(b,'rr',fill=f,outline=o,w=w,r=s*0.06,blur=blur)
        elif style=='outline': c.shape(b,'rr',fill=f,outline=o,w=w,r=s*0.28,blur=blur)
        else: c.shape(b,'rr',fill=f,outline=o,w=w,r=s*0.3,blur=blur)
    if shadow: shp(f=(0,0,0,110),blur=s*0.07,off=(0,s*0.07))
    if glow and T.get('glow'): shp(f=acc+(120,),blur=s*0.11,sc=1.05)
    if style=='outline': shp(f=fill+(255,) if len(fill)==3 else fill,o=bord,w=max(1.5,s*0.04))
    else:
        shp(f=fill+(255,),o=bord,w=max(1.2,s*0.028))
    shp(o=(255,255,255,70),w=1,sc=0.88)   # inner highlight
    g=T['glyph']; glyph(c,name,x+s*0.2,y+s*0.2,s*0.6,g,lw=max(2,s*0.05))

def deco(c,T,seed=1):
    r=random.Random(seed); kind=T['deco']; a=T['accent']; w2=T['text']
    if kind=='stars':
        for _ in range(26):
            x,y=r.randint(10,W-10),r.randint(40,H-40); sz=r.choice([3,4,6,9])
            c.shape([(x,y-sz),(x+sz*.25,y-sz*.25),(x+sz,y),(x+sz*.25,y+sz*.25),(x,y+sz),(x-sz*.25,y+sz*.25),(x-sz,y),(x-sz*.25,y-sz*.25)],'poly',fill=a+(r.randint(70,190),))
    elif kind=='bokeh':
        for _ in range(12):
            x,y,rd=r.randint(0,W),r.randint(60,H-60),r.randint(20,70); c.shape((x-rd,y-rd,x+rd,y+rd),'el',fill=a+(40,),blur=2)
    elif kind=='petals':
        for _ in range(16):
            x,y=r.randint(0,W),r.randint(60,H-60); c.shape((x,y,x+r.randint(14,24),y+r.randint(8,12)),'el',fill=a+(110,))
    elif kind=='grid':
        for i in range(0,W,45): c.line([(i,0),(i,H)],a+(40,),1)
        for j in range(0,H,45): c.line([(0,j),(W,j)],a+(40,),1)
    elif kind=='stripes':
        for i in range(-H,W,60): c.line([(i,H),(i+H,0)],a+(30,),10)
    elif kind=='pixels':
        for _ in range(30):
            x,y=r.randint(0,W//12)*12,r.randint(5,H//12-2)*12; c.shape((x,y,x+12,y+12),'rr',fill=a+(40,),r=0)
    elif kind=='waves':
        for k in range(5):
            pts=[(x,H*0.72+k*40+math.sin(x/60+k)*18) for x in range(0,W+20,20)]; c.line(pts,a+(70,),2)
def frame(c,T):
    # thin gold border around screen, corner ornaments
    b=T['border']; c.shape((6,6,W-6,H-6),'rr',outline=b+(200,),w=1.4,r=26)
    for (x,y,sx,sy) in((14,14,1,1),(W-14,14,-1,1),(14,H-14,1,-1),(W-14,H-14,-1,-1)):
        c.line([(x,y+sx*0+sy*22),(x,y),(x+sx*22,y)],b+(230,),2)
def status(c,T,carrier):
    tx=T['text']; c.text((26,16),"9:41",19,tx+(255,))
    c.text((95,19),carrier,14,tx+(200,))
    x=W-120
    for i in range(4): c.shape((x+i*7,32-i*4-4,x+i*7+4,32),'rr',fill=tx+(255,) if i<3 else tx+(90,),r=1)
    for i,rad in enumerate((12,8,4)): c.line([(x+44-rad*0.7+0,26-rad*0.6),(x+44,22-rad)],tx+(0,),1) if False else None
    c.shape((x+38,26,x+42,30),'el',fill=tx+(255,)); c.line([(x+34,24),(x+40,19),(x+46,24)],tx+(255,),1.6); c.line([(x+30,20),(x+40,12),(x+50,20)],tx+(200,),1.6)
    c.shape((x+58,14,x+86,30),'rr',outline=tx+(230,),w=1.6,r=4); c.shape((x+60,16,x+60+18,28),'rr',fill=tx+(255,),r=2); c.shape((x+87,19,x+90,25),'rr',fill=tx+(230,),r=1)
def dock(c,T,names):
    y0=H-132; c.shape((22,y0+8,W-22,y0+112),'rr',fill=(0,0,0,90),r=34,blur=8)
    c.shape((22,y0,W-22,y0+104),'rr',fill=T['bar']+(190,),outline=T['border']+(230,),w=1.4,r=34)
    ox=(W-540)/2
    for i,n in enumerate(names): tile(c,51+ox+i*122,y0+16,72,T['icon'],T,n,glow=False)
    c.shape((W/2-40,H-18,W/2+40,H-14),'rr',fill=T['text']+(180,),r=2)
def softkeys(c,T,l,r):
    y0=H-90; c.shape((0,y0,W,H),'rr',fill=T['bar']+(255,),r=0); c.line([(0,y0),(W,y0)],T['border']+(255,),2)
    c.text((30,y0+26),l,26,T['text']+(255,)); c.text((W-30,y0+26),r,26,T['text']+(255,),anchor='ra')
    c.shape((W/2-18,y0+28,W/2+18,y0+64),'el',outline=T['text']+(255,),w=3)
def clockblock(c,T,y=62,big=84):
    tx=T['text']; c.text((30,y+4),"9:41",big,tx+(255,),blur=0)
    c.text((34,y+big*1.32),"Tue, Dec 1",20,tx+(220,)); 
    c.shape((W-150,y+30,W-28,y+68),'rr',fill=T['bar']+(170,),outline=T['border']+(220,),w=1.2,r=19); c.shape((W-142,y+38,W-124,y+60),'el',fill=T['accent']+(255,)); c.text((W-116,y+40),"22°C",17,tx+(255,))
def home(p,T,path):
    c=C(T['bg1'],T['bg2']); deco(c,T); L=T['layout']; tx=T['text']; ac=T['accent']; st=T['icon']
    status(c,T,T['carrier'])
    kp=T.get('soft')
    clockblock(c,T,58,70 if L!='widgets' else 56)
    top=250; bottom=H-150 if not kp else H-100; ex=max(H-1170,-60)
    if L in('grid','dock'):
        for i in range(16):
            x=45+(i%4)*124; y=top+24+(i//4)*(150+ex/4.5); tile(c,x,y,78,st,T,NAMES[i]); c.text((x+39,y+84),NAMES[i],14,tx+(235,),anchor='ma')
        # search pill
        c.shape((30,H-198,W-30,H-160),'rr',fill=T['bar']+(190,),outline=T['border']+(200,),w=1.2,r=19); c.shape((46,H-188,62,H-172),'el',outline=tx+(230,),w=2); c.text((74,H-189),"Search",16,tx+(180,))
        for i in range(3): c.shape((W/2-18+i*14,H-216,W/2-12+i*14,H-210),'el',fill=tx+(255,) if i==0 else tx+(110,))
    elif L=='list':
        n=max(3,int((H-top-(200 if not kp else 160))/86))
        for i in range(n):
            y=top+i*86
            c.shape((26,y,W-26,y+76),'rr',fill=T['bar']+(150,),outline=T['border']+(150,),w=1,r=14 if st not in('square','pixel') else 3)
            tile(c,38,y+8,60,st,T,NAMES[i],glow=False,shadow=False); c.text((116,y+18),NAMES[i],24,tx+(255,)); c.text((116,y+46),["Call a friend","3 new","12 unread","Home > Shop","Now playing","Gallery","Sale today","Balance","Job board","My notes"][i%10],14,tx+(170,))
            glyph(c,'Chevron',W-70,y+20,30,tx+(200,),lw=2.5) if False else c.line([(W-52,y+30),(W-44,y+38),(W-52,y+46)],tx+(210,),2.5)
    elif L=='cards':
        for i in range(3):
            y=top+i*(184+ex/3)
            c.shape((30,y+8,W-30,y+170),'rr',fill=(0,0,0,70),r=30,blur=8)
            c.shape((30,y,W-30,y+162),'rr',fill=(255,255,255,235),outline=T['border']+(255,),w=1.6,r=30)
            tile(c,50,y+26,100,st,T,NAMES[i*2]); c.text((176,y+36),NAMES[i*2],26,T['bg1'] if False else (60,30,50,255))
            c.shape((176,y+80,420,y+88),'rr',fill=ac+(120,),r=4); c.shape((176,y+104,360,y+112),'rr',fill=ac+(70,),r=4)
            tile(c,W-130,y+110,40,st,T,NAMES[i*2+1],shadow=False,glow=False)
    elif L=='split':
        c.shape((0,top-10,150,H-150),'rr',fill=(0,0,0,140),r=0)
        for i in range(7): tile(c,36,top+8+i*(86+ex/8),76,st,T,NAMES[i])
        for i in range(3):
            y=top+i*188; c.shape((172,y,W-28,y+170),'rr',fill=T['bar']+(200,),outline=T['border']+(220,),w=1.4,r=22)
            glyph(c,NAMES[i+3],190,y+22,70,ac+(255,),lw=4); c.text((280,y+36),NAMES[i+3]+" panel",22,tx+(255,)); c.shape((190,y+110,W-50,y+118),'rr',fill=ac+(150,),r=4); c.shape((190,y+132,W-140,y+138),'rr',fill=tx+(90,),r=3)
    elif L=='bigbuttons':
        for i in range(T.get('n',6)):
            x=26+(i%2)*258; y=top+(i//2)*(196+ex/3.2); sty=st
            c.shape((x,y+8,x+232,y+184),'rr',fill=(0,0,0,100),r=18,blur=7)
            c.shape((x,y,x+232,y+176),'rr',fill=T['tile']+(255,),outline=T['border']+(255,),w=2.2,r=16 if st!='hex' else 40)
            if T.get('glow'): c.shape((x+6,y+6,x+226,y+170),'rr',outline=ac+(140,),w=2,r=14,blur=3)
            glyph(c,NAMES[i],x+84,y+28,64,T['glyph'],lw=4); c.text((x+116,y+124),NAMES[i].upper(),24,T['glyph']+(255,),anchor='ma')
    elif L=='widgets':
        y=top-6; c.shape((26,y+8,W-26,y+232),'rr',fill=(0,0,0,100),r=34,blur=8)
        c.shape((26,y,W-26,y+224),'rr',fill=mix(T['accent'],T['bg2'],0.35)+(255,),outline=T['border']+(255,),w=1.6,r=34)
        c.text((50,y+24),"Tokyo",20,T['glyph']+(230,)); c.text((50,y+56),"22°",76,T['glyph']+(255,)); c.text((50,y+156),"Clear, wind 3m/s",17,T['glyph']+(220,))
        c.shape((W-170,y+44,W-80,y+134),'el',fill=(255,220,120,255),blur=1.5)
        for i,(a_,b_) in enumerate(((0,1),(1,0))):
            x=26+i*258; yy=y+244; c.shape((x,yy+6,x+232,yy+196),'rr',fill=(0,0,0,90),r=28,blur=7); c.shape((x,yy,x+232,yy+190),'rr',fill=T['bar']+(215,),outline=T['border']+(230,),w=1.4,r=28)
            glyph(c,['Music','Clock'][i],x+20,yy+18,56,ac+(255,),lw=4); c.text((x+20,yy+96),["Now playing","Alarm 7:30"][i],17,tx+(255,)); c.shape((x+20,yy+140,x+212,yy+146),'rr',fill=tx+(80,),r=3); c.shape((x+20,yy+140,x+110 if i==0 else x+70,yy+146),'rr',fill=ac+(255,),r=3)
        for i in range(4): tile(c,34+i*118,y+462,78,st,T,NAMES[i+6])
    elif L=='tiles':
        for i in range(T.get('n',6)):
            x=26+(i%2)*258; y=top+(i//2)*(196+ex/3.2); q=50
            c.shape((x,y+8,x+232,y+186),'poly' if False else 'rr',fill=(0,0,0,0),r=1)
            poly=[(x,y),(x+232-q,y),(x+232,y+q),(x+232,y+176),(x,y+176)]
            c.shape([(a+0,b+8) for a,b in poly],'poly',fill=(0,0,0,100),blur=6)
            c.shape(poly,'poly',fill=T['tile']+(255,) if i%3==0 else T['bar']+(235,),outline=T['border']+(255,),w=1.8)
            glyph(c,NAMES[i],x+20,y+30,70,T['glyph'] if i%3==0 else tx,lw=4); c.text((x+20,y+130),NAMES[i],22,T['glyph'] if i%3==0 else tx+(255,))
    if kp: softkeys(c,T,"Menu","Back")
    else: dock(c,T,["Phone","Msgs","Maps","Camera"] if False else ["Phone","Msgs","Photos","Settings"])
    if T.get('frame'): frame(c,T)
    c.save(path)
def lock(p,T,path):
    c=C(T['bg1'],T['bg2']); deco(c,T,7); tx=T['text']; ac=T['accent']
    status(c,T,T['carrier'])
    c.text((W/2,92),"9:41",132,tx+(255,),anchor='ma',blur=0)
    c.text((W/2,258),"Tuesday, December 1",22,tx+(230,),anchor='ma')
    c.shape((W/2-60,300,W/2+60,306),'rr',fill=T['border']+(255,),r=3)
    items=[("Msgs","Akari","See you at the shop at 6!"),("Bank","Balance alert","Your account was credited"),("Train","Line 4","On time, platform 2")]
    for i,(g,t,m) in enumerate(items[:T.get('nn',3)]):
        y=350+i*100
        c.shape((28,y+6,W-28,y+88),'rr',fill=(0,0,0,80),r=22,blur=6)
        c.shape((28,y,W-28,y+84),'rr',fill=T['bar']+(215,),outline=T['border']+(200,),w=1.2,r=22 if T['icon'] not in('square','pixel') else 4)
        tile(c,42,y+14,56,T['icon'],T,g,glow=False,shadow=False); c.text((116,y+16),t,19,tx+(255,)); c.text((116,y+46),m,15,tx+(190,))
    cy=H-190
    if T.get('soft'):
        c.text((W/2,H-210),"Press any key to unlock",18,tx+(230,),anchor='ma'); softkeys(c,T,"Unlock","SOS")
    else:
        for x,g in((70,'Flash'),(W-70-64,'Camera')):
            c.shape((x,cy,x+64,cy+64),'el',fill=T['bar']+(220,),outline=T['border']+(230,),w=1.4); glyph(c,g,x+14,cy+14,36,tx+(255,),lw=3)
        c.shape((W/2-34,cy-6,W/2+34,cy+62),'el',outline=ac+(255,),w=2.2); c.shape((W/2-34,cy-6,W/2+34,cy+62),'el',outline=ac+(140,),w=3,blur=4)
        c.shape((W/2-14,cy+14,W/2+14,cy+42),'el',outline=ac+(255,),w=2)
        glyph(c,'Chevron',W/2-18,H-96,36,tx+(220,),lw=3); c.text((W/2,H-64),"Swipe up to unlock",15,tx+(200,),anchor='ma'); c.shape((W/2-40,H-18,W/2+40,H-14),'rr',fill=tx+(180,),r=2)
    if T.get('frame'): frame(c,T)
    c.save(path)

def T_(bg1,bg2,acc,txt,layout,icon,tile_,glyph_,border,bar,deco_,carrier,glow=True,frame_=True,soft=False):
    return dict(bg1=hx(bg1),bg2=hx(bg2),accent=hx(acc),text=hx(txt),layout=layout,icon=icon,tile=hx(tile_),glyph=hx(glyph_),border=hx(border),bar=hx(bar),deco=deco_,carrier=carrier,glow=glow,frame=frame_,soft=soft)
GOLD="#E6C36A"
THEMES={
 "glass_aurora":T_("#1B2A6B","#7B3FA8","#7DF9FF","#FFFFFF","grid","squircle","#2B3C8F","#FFFFFF",GOLD,"#1B2455","stars","KIRIN 5G"),
 "pastel_pop":T_("#FFD6E8","#C6E6FF","#FF6FA5","#3A2A4A","grid","circle","#FF8FBB","#FFFFFF","#FFFFFF","#FFFFFF","bokeh","POP NET",glow=False,frame_=False),
 "sakura_cards":T_("#FFE3EE","#FFF8FB","#E8618C","#4A2236","cards","squircle","#E8618C","#FFFFFF",GOLD,"#FFFFFF","petals","SAKURA"),
 "simple_list":T_("#F4F6F8","#E4E9EE","#3D7BD8","#1F2933","list","square","#3D7BD8","#FFFFFF","#B8C4D0","#FFFFFF","none","SAKURA",glow=False,frame_=False),
 "tanuki_leaf":T_("#E9F5E1","#C9E6B5","#4F9A3F","#25421C","grid","leaf","#4F9A3F","#F6FFEA","#8C6B2E","#F3FBEA","waves","TANUKI",glow=False),
 "split_pane":T_("#10131C","#232A3C","#6EA8FF","#EAF0FF","split","squircle","#2B3A5C","#CFE0FF",GOLD,"#1A2033","grid","YAMA"),
 "retro_pixel":T_("#2B1B4D","#4B2E83","#FFD84A","#FFFFFF","grid","pixel","#6A3FB5","#FFD84A","#FFD84A","#35216A","pixels","YAMA",glow=False),
 "hazard_big":T_("#222222","#3A3A3A","#FFC400","#FFFFFF","bigbuttons","square","#FFC400","#222222","#FFC400","#2B2B2B","stripes","KUMO",glow=False,frame_=False),
 "neon_grid":T_("#0B0420","#2A0A4A","#FF2D6F","#E8FFFB","bigbuttons","hex","#1C0B3A","#FF2D6F","#FF2D6F","#160830","grid","RAIDEN"),
 "mono_minimal":T_("#000000","#0A0A0A","#FFFFFF","#EDEDED","list","outline","#0A0A0A","#FFFFFF","#6A6A6A","#101010","none","NOIR",glow=False,frame_=False),
 "lcd_green":T_("#9BBC0F","#8BAC0F","#0F380F","#0F380F","list","pixel","#8BAC0F","#0F380F","#0F380F","#9BBC0F","pixels","MOSHI",glow=False,frame_=False,soft=True),
 "retro_blue":T_("#1E4F8F","#2E6FC0","#FFD54F","#FFFFFF","list","square","#FFD54F","#1E3A6F","#FFD54F","#173F73","none","MOSHI",glow=False,frame_=False,soft=True),
 "camera_dark":T_("#141416","#26262B","#FF5A36","#F2F2F2","grid","circle","#2C2C32","#FF5A36","#8A8A92","#1B1B1F","none","LUMEN",glow=True,frame_=False),
 "widgets_big":T_("#0F2B5B","#2D5BA8","#8FD3FF","#FFFFFF","widgets","squircle","#2D5BA8","#FFFFFF",GOLD,"#17376E","stars","KIRIN 5G"),
 "kids_bubbles":T_("#FFF0A8","#A8E6FF","#FF7043","#4A2C00","grid","bubble","#FF7043","#FFFFFF","#FFFFFF","#FFFFFF","bokeh","POCHI",glow=False),
 "corporate_blue":T_("#F2F6FA","#DCE6F0","#0A66C2","#10253A","list","square","#0A66C2","#FFFFFF","#A9BBD0","#FFFFFF","none","TSUKUE",glow=False,frame_=False),
 "origami_tiles":T_("#2B3548","#4A5A78","#FF5252","#FFFFFF","tiles","fold","#FF5252","#FFFFFF","#FFFFFF","#3A465E","stripes","YAMA",glow=False),
 "eink_paper":T_("#EFEBDD","#E4DFCE","#222222","#222222","list","outline","#EFEBDD","#222222","#222222","#EFEBDD","none","INK&CO",glow=False,frame_=False),
 "candy_pink":T_("#FF9ECF","#FFE0F0","#7A2E8E","#4A1A44","grid","circle","#C04FD0","#FFFFFF",GOLD,"#FFF0F8","stars","SAKURA"),
 "cyber_teal":T_("#04161F","#08323F","#00E5FF","#D8FBFF","bigbuttons","hex","#08323F","#00E5FF","#00E5FF","#07222B","waves","RAIDEN"),
}
