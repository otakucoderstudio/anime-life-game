import json, math, struct, os, sys
from PIL import Image, ImageDraw, ImageFont
OUT = sys.argv[1]
def hx(c): c=c.lstrip('#'); return tuple(int(c[i:i+2],16)/255 for i in (0,2,4))
def sub(a,b): return (a[0]-b[0],a[1]-b[1],a[2]-b[2])
def cross(a,b): return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def norm(v):
    l=math.sqrt(sum(x*x for x in v)) or 1; return tuple(x/l for x in v)
class M:
    def __init__(s): s.t=[]
    def tri(s,a,b,c,col): s.t.append((a,b,c,col))
    def quad(s,a,b,c,d,col): s.tri(a,b,c,col); s.tri(a,c,d,col)
    def box(s,cx,cy,cz,w,h,d,col,hide=None):
        x0,x1,y0,y1,z0,z1=cx-w/2,cx+w/2,cy-h/2,cy+h/2,cz-d/2,cz+d/2
        P=lambda x,y,z:(x,y,z)
        if hide!='z1': s.quad(P(x0,y0,z1),P(x1,y0,z1),P(x1,y1,z1),P(x0,y1,z1),col)
        if hide!='z0': s.quad(P(x1,y0,z0),P(x0,y0,z0),P(x0,y1,z0),P(x1,y1,z0),col)
        s.quad(P(x1,y0,z1),P(x1,y0,z0),P(x1,y1,z0),P(x1,y1,z1),col)
        s.quad(P(x0,y0,z0),P(x0,y0,z1),P(x0,y1,z1),P(x0,y1,z0),col)
        s.quad(P(x0,y1,z1),P(x1,y1,z1),P(x1,y1,z0),P(x0,y1,z0),col)
        s.quad(P(x0,y0,z0),P(x1,y0,z0),P(x1,y0,z1),P(x0,y0,z1),col)
    def outline(s,cx,cy,w,h,r,seg):
        r=max(min(r,w/2-1e-5,h/2-1e-5),1e-5); pts=[]
        for (ox,oy,a0) in ((w/2-r,h/2-r,0),(-w/2+r,h/2-r,90),(-w/2+r,-h/2+r,180),(w/2-r,-h/2+r,270)):
            for i in range(seg+1):
                a=math.radians(a0+90*i/seg); pts.append((cx+ox+r*math.cos(a),cy+oy+r*math.sin(a)))
        return pts
    def rslab(s,cx,cy,cz,w,h,d,r,col,seg=3,front=None,bev=None):
        if d<0.004: return s.box(cx,cy,cz,w,h,d,front or col,hide='z1' if cz<0 else 'z0')
        bev=min(0.0009,d*0.2) if bev is None else bev
        o=s.outline(cx,cy,w,h,r,seg); n=len(o)
        zf,zb=cz+d/2,cz-d/2
        i2=s.outline(cx,cy,w-2*bev,h-2*bev,r-bev,seg) if bev>0 else o
        zf1=zf-bev if bev>0 else zf
        for i in range(1,n-1):
            s.tri((*i2[0],zf),(*i2[i],zf),(*i2[i+1],zf),front or col)
            s.tri((*o[0],zb),(*o[i+1],zb),(*o[i],zb),col)
        for i in range(n):
            j=(i+1)%n
            s.quad((*o[i],zb),(*o[j],zb),(*o[j],zf1),(*o[i],zf1),col)
            if bev>0: s.quad((*o[i],zf1),(*o[j],zf1),(*i2[j],zf),(*i2[i],zf),front or col)
    def cyl(s,cx,cy,cz,r,d,col,axis='z',seg=6):
        def T(x,y,z):
            return {'z':(cx+x,cy+y,cz+z),'x':(cx+z,cy+x,cz+y),'y':(cx+y,cy+z,cz+x)}[axis]
        ring=[(r*math.cos(2*math.pi*i/seg),r*math.sin(2*math.pi*i/seg)) for i in range(seg)]
        for i in range(seg):
            a,b=ring[i],ring[(i+1)%seg]
            s.quad(T(*a,-d/2),T(*b,-d/2),T(*b,d/2),T(*a,d/2),col)
        for i in range(1,seg-1):
            if axis!='z' or cz>=0: s.tri(T(*ring[0],d/2),T(*ring[i],d/2),T(*ring[i+1],d/2),col)
            if axis!='z' or cz<0: s.tri(T(*ring[0],-d/2),T(*ring[i+1],-d/2),T(*ring[i],-d/2),col)
    def screen(s,cx,cy,zf,w,h,r,col):
        o=s.outline(cx,cy,w,h,r,2)
        for i in range(1,len(o)-1): s.tri((*o[0],zf+0.0003),(*o[i],zf+0.0003),(*o[i+1],zf+0.0003),col)
        g=tuple(min(1,c+0.12+0.6*c) for c in col); t=cy+h/2-0.004; z=zf+0.0006; rr=cx+w/2-0.004; u=min(w,h)
        s.quad((rr,t-0.68*u,z),(rr,t-0.46*u,z),(cx+0.14*u,t,z),(cx-0.1*u,t,z),g)
    def camera(s,x,y,zb,n,body,lens):
        s.box(x,y,zb-0.001,0.016+0.011*(n-1)*0.0+ (0.012*(n>1)),0.016+0.013*(n>1)*(n-1)*0.6,0.003,body)
        for i in range(n):
            s.box(x,y+0.0 - (0.011*i if n>1 else 0)+ (0.011*(n-1)/2 if n>1 else 0),zb-0.0032,0.007,0.007,0.0015,lens)
    def keys(s,cx,cy,zf,cols,rows,kw,kh,gx,gy,col):
        for r in range(rows):
            for c in range(cols):
                s.box(cx+(c-(cols-1)/2)*(kw+gx),cy-(r-(rows-1)/2)*(kh+gy),zf+0.0008,kw,kh,0.0016,col)
    def tris(s): return len(s.t)
    def glb(s,path,name):
        pos=[];nor=[];colr=[];idx=[]
        for a,b,c,col in s.t:
            n=norm(cross(sub(b,a),sub(c,a)))
            for v in (a,b,c):
                idx.append(len(pos)); pos.append(v); nor.append(n); colr.append(col+(1.0,))
        mn=[min(p[i] for p in pos) for i in range(3)]; mx=[max(p[i] for p in pos) for i in range(3)]
        bp=b''.join(struct.pack('<3f',*p) for p in pos); bn=b''.join(struct.pack('<3f',*p) for p in nor)
        bc=b''.join(struct.pack('<4f',*p) for p in colr); bi=b''.join(struct.pack('<H',i) for i in idx)
        while len(bi)%4: bi+=b'\0'
        buf=bp+bn+bc+bi; N=len(pos)
        j={"asset":{"version":"2.0","generator":"anime-life phones generator"},"scene":0,"scenes":[{"nodes":[0]}],
         "nodes":[{"mesh":0,"name":name}],
         "meshes":[{"name":name,"primitives":[{"attributes":{"POSITION":0,"NORMAL":1,"COLOR_0":2},"indices":3,"material":0}]}],
         "materials":[{"name":"phone_mat","pbrMetallicRoughness":{"baseColorFactor":[1,1,1,1],"metallicFactor":0.2,"roughnessFactor":0.55}}],
         "buffers":[{"byteLength":len(buf)}],
         "bufferViews":[{"buffer":0,"byteOffset":0,"byteLength":len(bp),"target":34962},
           {"buffer":0,"byteOffset":len(bp),"byteLength":len(bn),"target":34962},
           {"buffer":0,"byteOffset":len(bp)+len(bn),"byteLength":len(bc),"target":34962},
           {"buffer":0,"byteOffset":len(bp)+len(bn)+len(bc),"byteLength":len(idx)*2,"target":34963}],
         "accessors":[{"bufferView":0,"componentType":5126,"count":N,"type":"VEC3","min":mn,"max":mx},
           {"bufferView":1,"componentType":5126,"count":N,"type":"VEC3"},
           {"bufferView":2,"componentType":5126,"count":N,"type":"VEC4"},
           {"bufferView":3,"componentType":5123,"count":len(idx),"type":"SCALAR"}]}
        js=json.dumps(j,separators=(',',':')).encode()
        while len(js)%4: js+=b' '
        tot=12+8+len(js)+8+len(buf)
        open(path,'wb').write(struct.pack('<III',0x46546C67,2,tot)+struct.pack('<II',len(js),0x4E4F534A)+js+struct.pack('<II',len(buf),0x004E4942)+buf)
        return mn,mx
    def render(s,path,yaw=32,pitch=16,size=640):
        S=2*size; im=Image.new('RGB',(S,S),(236,232,246)); d=ImageDraw.Draw(im)
        ya,pa=math.radians(yaw),math.radians(pitch)
        def rot(p):
            x,y,z=p; x,z=x*math.cos(ya)+z*math.sin(ya),-x*math.sin(ya)+z*math.cos(ya)
            y,z=y*math.cos(pa)-z*math.sin(pa),y*math.sin(pa)+z*math.cos(pa); return (x,y,z)
        R=[(tuple(rot(a)),tuple(rot(b)),tuple(rot(c)),col) for a,b,c,col in s.t]
        allp=[p for t in R for p in t[:3]]
        ext=max(max(abs(p[0]) for p in allp),max(abs(p[1]) for p in allp))
        import numpy as np
        k=S*0.44/ext; L=norm((-0.4,0.6,0.7))
        img=np.zeros((S,S,3),np.float32); img[:]=(236,232,246); zb=np.full((S,S),-1e9,np.float32)
        for a,b,c,col in R:
            n=norm(cross(sub(b,a),sub(c,a)))
            if n[2]<=0: continue
            sh=0.45+0.55*max(0,sum(n[i]*L[i] for i in range(3)))
            P=[(S/2+p[0]*k,S/2-p[1]*k,p[2]) for p in (a,b,c)]
            x0=int(max(0,min(p[0] for p in P))); x1=int(min(S-1,max(p[0] for p in P))+1)
            y0=int(max(0,min(p[1] for p in P))); y1=int(min(S-1,max(p[1] for p in P))+1)
            if x1<=x0 or y1<=y0: continue
            xs,ys=np.meshgrid(np.arange(x0,x1+1)+0.5,np.arange(y0,y1+1)+0.5)
            (ax,ay,az),(bx,by,bz),(cx,cy,cz)=P
            den=(by-cy)*(ax-cx)+(cx-bx)*(ay-cy)
            if abs(den)<1e-9: continue
            w0=((by-cy)*(xs-cx)+(cx-bx)*(ys-cy))/den; w1=((cy-ay)*(xs-cx)+(ax-cx)*(ys-cy))/den; w2=1-w0-w1
            m=(w0>=-1e-4)&(w1>=-1e-4)&(w2>=-1e-4); z=w0*az+w1*bz+w2*cz
            sl=(slice(y0,y1+1),slice(x0,x1+1)); zz=zb[sl]; sel=m&(z>zz)
            zz[sel]=z[sel]; img[sl][sel]=[255*x*sh for x in col]
        im=Image.fromarray(np.clip(img,0,255).astype('uint8'))
        im.resize((size,size),Image.LANCZOS).save(path)

def shade(c,f): return tuple(max(0,min(1,x*f)) for x in c)
def phone(p):
    m=M(); w,h,dd=[x/1000 for x in p['dim']]; b=hx(p['body']); sc=hx(p['screen']); dk=(0.05,0.05,0.06); kind=p['form']
    acc=hx(p['accent']) if 'accent' in p else shade(b,0.7)
    metal=shade(b,0.8) if sum(b)>0.5 else shade(b,1.6)
    lens=(0.08,0.1,0.18); ring=(0.55,0.57,0.6)
    def sidebtns(h_=h,dz=0):
        m.box(w/2+0.0005,h_*0.18,dz,0.0016,0.014,0.0035,metal); m.box(-w/2-0.0005,h_*0.26,dz,0.0016,0.018,0.0035,metal); m.box(-w/2-0.0005,h_*0.08,dz,0.0016,0.018,0.0035,metal)
    def front_details(top,sw):
        m.box(0,top-0.0035,dd/2+0.0007,min(0.014,sw*0.25),0.0016,0.0006,dk)   # speaker slot
        m.cyl(sw*0.0,top-0.0075,dd/2+0.0007,0.0022,0.0006,(0.02,0.02,0.05),seg=8) # selfie
    def cam(n,x,y,zb,style='plate'):
        pc=shade(b,0.55) if sum(b)>1.0 else shade(b,1.7)
        if style=='bar':
            m.rslab(0,y,zb-0.0012,w+0.0006,0.022,0.0024,0.004,pc,seg=2,bev=0.0004); x=-w/2+0.02
            for i in range(n): m.cyl(x+i*0.014,y,zb-0.0042,0.0033,0.0012,lens)
            return
        if n==1: pos=[(0,0)]; pw,ph=0.016,0.016
        elif n==2: pos=[(0,0.0075),(0,-0.0075)]; pw,ph=0.017,0.032
        else: pos=[(-0.0062,0.0062),(-0.0062,-0.0062),(0.0062,0)]; pw,ph=0.0285,0.0285
        m.rslab(x,y,zb-0.0011,pw,ph,0.0022,0.005,pc,seg=3,bev=0.0004)
        for (ox,oy) in pos:
            m.cyl(x+ox,y+oy,zb-0.0039,0.0031,0.0012,lens)
        m.cyl(x+0.0105 if n==3 else x+0.0,y-0.0105 if n==3 else y+ph/2+0.003,zb-0.0015,0.0014,0.001,(1,0.95,0.7),seg=6)
    if kind in('slab',):
        r=p.get('r',0.0095); m.rslab(0,0,0,w,h,dd,r,b)
        m.screen(0,0,dd/2,w-0.0034,h-0.0034,r-0.0016,sc); sidebtns()
        front_details(h/2-0.0017,w)
        if p.get('notch'): m.box(0,h/2-0.007,dd/2+0.0009,0.011,0.0035,0.0004,dk)
        cam(p.get('cams',2),-w/2+0.0185,h/2-0.0215,-dd/2,p.get('camstyle','plate'))
        if p.get('chin'): m.box(0,-h/2+0.0045,dd/2+0.0006,w*0.55,0.0016,0.0006,dk)
        if p.get('ears'):
            for sx in(-1,1): m.rslab(sx*(w/2-0.002),h/2-0.001,0,0.016,0.014,dd*0.9,0.006,acc,seg=3)
        if p.get('bumper'): m.rslab(0,0,0,w+0.004,h+0.004,dd*0.7,r+0.003,acc,seg=3,bev=0.0008)
    elif kind=='rugged':
        m.rslab(0,0,0,w,h,dd,0.005,b,seg=3)
        m.rslab(0,0,0,w+0.004,h-0.05,dd*0.9,0.004,dk,seg=1,bev=0)
        for sx in(-1,1):
            for sy in(-1,1):
                m.rslab(sx*(w/2-0.006),sy*(h/2-0.006),0,0.016,0.016,dd+0.003,0.004,dk,seg=1,bev=0)
                
        m.screen(0,0.002,dd/2,w-0.016,h-0.036,0.002,sc); front_details(h/2-0.012,w)
        m.box(w/2+0.0012,h*0.15,0,0.003,0.03,0.006,acc)  # SOS key
        m.box(-w/2-0.0012,h*0.15,0,0.003,0.02,0.006,dk)
        cam(2,0,h/2-0.03,-dd/2); m.cyl(0,-h/2+0.03,-dd/2-0.001,0.011,0.0022,acc,seg=8); 
    elif kind=='gaming':
        W,H=h,w   # landscape
        m.rslab(0,0,0,W,H,dd,0.009,b); m.screen(0,0,dd/2,W-0.056,H-0.004,0.004,sc)
        for sx in(-1,1):
            m.cyl(sx*(W/2-0.0125),0.005,dd/2+0.0013,0.0065,0.0026,dk,seg=8)
            m.cyl(sx*(W/2-0.0125),0.005,dd/2+0.0030,0.004,0.0012,acc,seg=8)
            for k in range(4):
                a=math.radians(90*k); m.cyl(sx*(W/2-0.0125)+0.0095*math.cos(a)*(1 if sx>0 else 0)-0.0095*math.cos(a)*(0 if sx>0 else 0),-0.0145+0.0095*math.sin(a)*(1 if sx>0 else 0),dd/2+0.001,0.0025,0.0016,acc if sx>0 else dk,seg=6)
            m.box(sx*(W/2-0.02),H/2+0.0015,0,0.02,0.004,dd*0.6,acc)   # shoulder triggers
        m.box(0,-H/2+0.0035,dd/2+0.0006,0.02,0.0016,0.0006,dk)
        m.cyl(0,0,-dd/2-0.002,0.012,0.004,acc,seg=8)                 # back fan/logo
        for i in range(3): m.box(-0.012+i*0.012,0.02,-dd/2-0.0008,0.007,0.03,0.0016,dk)  # vents
        cam(2,W/2-0.025,H/2-0.02,-dd/2)
    elif kind=='book':
        gap=0.0024; hw=(w-gap)/2; r=0.006
        for sx in(-1,1):
            m.rslab(sx*(hw/2+gap/2),0,0,hw,h,dd,r,b,seg=3); m.screen(sx*(hw/2+gap/2),0,dd/2,hw-0.003,h-0.003,r-0.0015,sc)
        m.cyl(0,0,0,dd*0.52,h-0.012,metal,axis='y',seg=6)
        m.box(0,h/2-0.004,dd/2+0.0009,0.016,0.003,0.0004,dk); m.cyl(hw/2+gap/2+0.01,h/2-0.008,dd/2+0.0008,0.0025,0.0005,(0.02,0.02,0.05))
        cam(3,w/2-0.02,h/2-0.024,-dd/2); sidebtns(h,0)
    elif kind=='flip':
        hh=(h-0.006)/2; r=0.008
        m.rslab(0,hh/2+0.003,0,w,hh,dd,r,b,seg=3); m.rslab(0,-hh/2-0.003,0,w,hh,dd,r,b,seg=3)
        m.cyl(0,0,0,dd*0.5,w-0.014,metal,axis='x',seg=6)
        m.screen(0,-hh/2-0.003,dd/2,w-0.004,hh-0.005,r-0.0015,sc)
        m.screen(0,hh/2+0.003,dd/2,w-0.004,hh-0.005,r-0.0015,sc if p.get('both') else (0.03,0.03,0.05))
        m.cyl(0,hh+0.003-0.005,dd/2+0.0008,0.0022,0.0006,(0.02,0.02,0.05))
        # cover screen + cameras on back
        m.rslab(w/2-0.019,hh+0.003-0.0185,-dd/2-0.0007,0.029,0.027,0.0014,0.004,dk,seg=2,bev=0.0003)
        
        m.rslab(0,hh/2+0.003-0.004+0.0,-dd/2-0.0003,w*0.5,0.003,0.0006,0.001,acc,seg=1,bev=0)
        m.box(w/2+0.0005,hh*0.5,0,0.0016,0.014,0.0035,metal)
    elif kind=='keypad':
        m.rslab(0,0,0,w,h,dd,0.009,b,seg=3); m.screen(0,h/2-0.026,dd/2,w-0.012,0.034,0.003,sc)
        m.box(0,h/2-0.0055,dd/2+0.0008,0.012,0.0016,0.0006,dk)
        m.cyl(0,-0.0045,dd/2+0.0013,0.0105,0.0026,shade(b,0.75),seg=10)
        m.cyl(0,-0.0045,dd/2+0.0028,0.0042,0.0012,acc,seg=8)
        for sx,cc in((-1,(0.2,0.7,0.3)),(1,(0.8,0.2,0.2))): m.rslab(sx*0.0165,-0.0012,dd/2+0.0013,0.011,0.0065,0.0026,0.002,cc,seg=2,bev=0.0003)
        kc=tuple(min(1,c*1.15+0.18) for c in b)
        for r_ in range(4):
            for c_ in range(3): m.rslab((c_-1)*0.0145,-0.0235-r_*0.0095,dd/2+0.0008,0.0125,0.0078,0.0016,0.0025,kc,seg=2,bev=0.0003)
        m.cyl(0,h/2-0.0155,-dd/2-0.0027,0.0033,0.0012,lens)
        m.cyl(0,h/2+0.0005,0,0.0017,0.001,acc,seg=3); m.box(-w/2-0.0004,0,0,0.001,0.02,0.004,metal)
        m.box(0,h/2-0.0015,-dd*0.2,0.0045,0.012,0.003,shade(b,0.6)) if False else None
    elif kind=='qwerty':
        m.rslab(0,0,0,w,h,dd,0.007,b,seg=3); m.screen(0,h/2-0.0245,dd/2,w-0.010,0.036,0.003,sc)
        m.cyl(0,h/2-0.0555,dd/2+0.001,0.0035,0.002,acc,seg=8)
        kc=tuple(min(1,c*1.2+0.2) for c in b)
        for r_ in range(3):
            for c_ in range(5): m.rslab((c_-2)*0.0107,-h/2+0.0345-r_*0.0095,dd/2+0.0008,0.0093,0.0078,0.0016,0.002,kc,seg=2,bev=0.0003)
        m.rslab(0,-h/2+0.0075,dd/2+0.0008,0.032,0.006,0.0016,0.002,kc,seg=2,bev=0.0003)
        cam(1,0,h/2-0.02,-dd/2); sidebtns(h*0.6)
    elif kind=='slider':
        th=dd*0.5; m.rslab(0,0.016,dd*0.25-0.0003,w,h-0.032,th,0.007,b,seg=3); m.screen(0,0.016,dd*0.5-0.0003,w-0.006,h-0.044,0.004,sc)
        m.rslab(0,-0.016,-dd*0.25,w,h-0.032,th,0.007,shade(b,0.7),seg=3)
        kc=acc
        for r_ in range(3):
            for c_ in range(3): m.rslab((c_-1)*0.0155,-0.0035-r_*0.0105,-dd*0.25+th/2+0.0008-0.0,0.0135,0.0085,0.0016,0.0025,kc,seg=2,bev=0.0003)
        m.box(0,h/2-0.0045,dd*0.5,0.012,0.0016,0.0006,dk); m.cyl(0,-h/2+0.002+0.0,0.0,0.0,0.0,dk) if False else None
        cam(1,0,h/2-0.02-0.016,dd*0.25-th/2-0.0003+0.0-dd*0.25,'plate') if False else None
        
    return m

P=[
 ("Kirin Works","Aurora X1","flagship",189800,"#0B1E3A","#C9CED8",(72,155,8.2),"slab",dict(cams=3),"glass_aurora"),
 ("Kirin Works","Aurora Mini","compact",98800,"#141B2D","#E8B4C8",(64,132,8.6),"slab",dict(cams=2,r=0.01),"pastel_pop"),
 ("Sakura Mobile","Hanami S5","midrange",64800,"#1A1030","#F4A6C0",(71,153,8.0),"slab",dict(cams=2,notch=1),"sakura_cards"),
 ("Sakura Mobile","Hanami Lite","budget",24800,"#101820","#6C8EAD",(70,150,9.2),"slab",dict(cams=1,notch=1),"simple_list"),
 ("Tanuki Tel","Pon C2","budget",14800,"#0E2418","#3F7D5A",(69,148,9.6),"slab",dict(cams=1,notch=1),"tanuki_leaf"),
 ("Yamabiko","Fold Z7","foldable",298000,"#0E1626","#2B2F3A",(134,160,6.4),"book",dict(),"split_pane"),
 ("Yamabiko","Flip Petal","flip",128000,"#1B1230","#B9A3E3",(72,82,7.2),"flip",dict(),"retro_pixel"),
 ("Kumo Rugged","Bedrock R9","rugged",79800,"#10190F","#E0A21A",(80,168,15.5),"rugged",dict(),"hazard_big"),
 ("Raiden Gear","Storm GX","gaming",138000,"#12061E","#1A1A22",(86,176,10.5),"gaming",dict(accent="#FF2D6F"),"neon_grid"),
 ("Noir Slim","Hairline 6","slim",119800,"#05070D","#222831",(70,158,5.1),"slab",dict(cams=2,r=0.011),"mono_minimal"),
 ("Moshi Moshi","Gara-Kei Classic","keypad",5800,"#122B1E","#8A8F98",(50,108,17),"keypad",dict(accent="#2E7D32"),"lcd_green"),
 ("Moshi Moshi","Gara-Kei Pro","keypad",9800,"#0E2A44","#C23B3B",(54,118,15),"keypad",dict(accent="#FFD54F"),"retro_blue"),
 ("Lumen Optics","Shutter P1","camera",168000,"#1B1B1F","#2E2E34",(76,162,9.8),"slab",dict(cams=3,r=0.008,chin=1),"camera_dark"),
 ("Kirin Works","Aurora Max","phablet",159800,"#0D2748","#D8DCE6",(80,170,8.6),"slab",dict(cams=3,camstyle="bar"),"widgets_big"),
 ("Hoshi Kids","Pochi Jr","kids",19800,"#FFF3C4","#FFB84D",(66,128,12.5),"slab",dict(cams=1,r=0.014,ears=1,bumper=1,accent="#FF7043"),"kids_bubbles"),
 ("Tsukue Biz","Memo QW","business",58800,"#0F2233","#2C3440",(64,120,13),"qwerty",dict(accent="#00B0FF"),"corporate_blue"),
 ("Yamabiko","Slide Origami","slider",44800,"#1A2230","#B22222",(60,120,18),"slider",dict(accent="#FFFFFF"),"origami_tiles"),
 ("Ink&Co","Washi E1","eink",36800,"#E7E2D3","#F2EFE6",(75,160,7.6),"slab",dict(cams=1,r=0.006,chin=1),"eink_paper"),
 ("Sakura Mobile","Hanami Flip Duo","flip",108000,"#2A0F2A","#F28DB2",(70,78,7.8),"flip",dict(both=1),"candy_pink"),
 ("Raiden Gear","Storm Lite","gaming",68000,"#101A2A","#1E2A3A",(82,170,9.4),"gaming",dict(accent="#00E5FF"),"cyber_teal"),
]
import sys as _s; _s.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import ui2
THEMES=ui2.THEMES
if __name__=="__main__":
    os.makedirs(OUT+"/models",exist_ok=True); os.makedirs(OUT+"/ui",exist_ok=True); cat=[]
    only=set(sys.argv[2].split(',')) if len(sys.argv)>2 else None
    for i,(br,nm,ty,pr,scr,body,dim,form,ex,th) in enumerate(P,1):
        pid=f"phone_{i:02d}"; p=dict(name=nm,screen=scr,body=body,dim=dim,form=form,**ex)
        m=phone(p); mn,mx=m.glb(f"{OUT}/models/{pid}.glb",pid); ui2.home(p,THEMES[th],f"{OUT}/ui/{pid}_ui.png"); ui2.lock(p,THEMES[th],f"{OUT}/ui/{pid}_lock.png")
        if only and pid in only: m.render(f"{OUT}/render_{pid}.png"); m.render(f"{OUT}/render_{pid}_back.png",yaw=155)
        T=THEMES[th]; hx2=lambda c:'#%02X%02X%02X'%c
        cat.append(dict(id=pid,brand=br,name=nm,type=ty,price=pr,screen_color=scr,body_color=body,model=f"res://assets/phones/models/{pid}.glb",
            ui_theme=th,ui_screen=f"res://assets/phones/ui/{pid}_ui.png",ui_lock_screen=f"res://assets/phones/ui/{pid}_lock.png",
            ui={"layout":T['layout'],"icon_style":T['icon'],"background":[hx2(T['bg1']),hx2(T['bg2'])],"accent":hx2(T['accent']),"text":hx2(T['text']),"tile":hx2(T['tile']),"border":hx2(T['border']),"decoration":T['deco'],"carrier":T['carrier'],"dock":not T['soft'],"softkeys":T['soft']},
            size_mm=list(dim),triangles=m.tris()))
    json.dump({"version":1,"currency":"JPY","note":"all brands/models fictional","phones":cat},open(OUT+"/phones_catalog.json","w"),indent=1)
    print([(c['id'],c['triangles']) for c in cat])
