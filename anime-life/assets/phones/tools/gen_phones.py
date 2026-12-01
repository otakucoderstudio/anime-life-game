import json, math, struct, os, sys
from PIL import Image, ImageDraw, ImageFont
OUT = sys.argv[1] if len(sys.argv)>1 else '.'
def hx(c): c=c.lstrip('#'); return tuple(int(c[i:i+2],16)/255 for i in (0,2,4))
def sub(a,b): return (a[0]-b[0],a[1]-b[1],a[2]-b[2])
def cross(a,b): return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def norm(v):
    l=math.sqrt(sum(x*x for x in v)) or 1; return tuple(x/l for x in v)
def shade(c,f): return tuple(max(0,min(1,x*f)) for x in c)
def mixc(a,b,t): return tuple(a[i]*(1-t)+b[i]*t for i in range(3))
class M:
    def __init__(s): s.t=[]; s.part='body'; s.morph=[]
    def tri(s,a,b,c,col): s.t.append((a,b,c,col,s.part))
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
    def rslab(s,cx,cy,cz,w,h,d,r,col,seg=3,front=None,bev=None,side=None,grad=None):
        # side: colour of the rim; grad=(top_factor,bottom_factor): vertical shade on the back face (per-vertex colour)
        if d<0.004: return s.box(cx,cy,cz,w,h,d,front or col,hide='z1' if cz<0 else 'z0')
        bev=min(0.0009,d*0.2) if bev is None else bev
        o=s.outline(cx,cy,w,h,r,seg); n=len(o)
        zf,zb=cz+d/2,cz-d/2
        i2=s.outline(cx,cy,w-2*bev,h-2*bev,r-bev,seg) if bev>0 else o
        zf1=zf-bev if bev>0 else zf
        sc=side or col
        def bc(p):
            if not grad: return col
            t=(p[1]-(cy-h/2))/h; return shade(col,grad[1]+(grad[0]-grad[1])*t)
        for i in range(1,n-1):
            s.tri((*i2[0],zf),(*i2[i],zf),(*i2[i+1],zf),front or col)
            if grad: s.tri((*o[0],zb),(*o[i+1],zb),(*o[i],zb),(bc(o[0]),bc(o[i+1]),bc(o[i])))
            else: s.tri((*o[0],zb),(*o[i+1],zb),(*o[i],zb),col)
        for i in range(n):
            j=(i+1)%n
            s.quad((*o[i],zb),(*o[j],zb),(*o[j],zf1),(*o[i],zf1),sc)
            if bev>0: s.quad((*o[i],zf1),(*o[j],zf1),(*i2[j],zf),(*i2[i],zf),sc if front is None else front)
    def cyl(s,cx,cy,cz,r,d,col,axis='z',seg=6,cap=None,both=False):
        cap=cap or col
        def T(x,y,z):
            return {'z':(cx+x,cy+y,cz+z),'x':(cx+z,cy+x,cz+y),'y':(cx+y,cy+z,cz+x)}[axis]
        ring=[(r*math.cos(2*math.pi*i/seg),r*math.sin(2*math.pi*i/seg)) for i in range(seg)]
        for i in range(seg):
            a,b=ring[i],ring[(i+1)%seg]
            s.quad(T(*a,-d/2),T(*b,-d/2),T(*b,d/2),T(*a,d/2),col)
        for i in range(1,seg-1):
            if axis!='z' or cz>=0 or both: s.tri(T(*ring[0],d/2),T(*ring[i],d/2),T(*ring[i+1],d/2),cap)
            if axis!='z' or cz<0 or both: s.tri(T(*ring[0],-d/2),T(*ring[i+1],-d/2),T(*ring[i],-d/2),cap)
    def disc(s,cx,cy,z,r,col,seg=8,face=1):
        ring=[(cx+r*math.cos(2*math.pi*i/seg),cy+r*math.sin(2*math.pi*i/seg)) for i in range(seg)]
        for i in range(1,seg-1):
            if face>0: s.tri((*ring[0],z),(*ring[i],z),(*ring[i+1],z),col)
            else: s.tri((*ring[0],z),(*ring[i+1],z),(*ring[i],z),col)
    def lens(s,x,y,zc,r,ringc,glass=(0.04,0.06,0.15),seg=8,depth=0.0013):
        # back lens (faces -z): metal barrel with light ring cap, recessed dark glass, small highlight
        s.cyl(x,y,zc,r,depth,ringc,seg=seg,cap=shade(ringc,1.3))
        s.disc(x,y,zc-depth/2-0.00006,r*0.72,glass,seg=seg,face=-1)
        s.disc(x-r*0.25,y+r*0.25,zc-depth/2-0.00012,r*0.2,(0.62,0.68,0.9),seg=4,face=-1)
    def bq(s,cx,cy,zb,w,h,col):
        # flat quad on the back face (faces -z)
        x0,x1,y0,y1=cx-w/2,cx+w/2,cy-h/2,cy+h/2
        s.quad((x0,y0,zb),(x0,y1,zb),(x1,y1,zb),(x1,y0,zb),col)
    def ring_rgb(s,cx,cy,zb,r,seg=8):
        # back RGB ring: per-vertex hue gradient
        def hue(k):
            a=2*math.pi*k/seg; return tuple(0.55+0.45*math.cos(a+o) for o in (0,2.1,4.2))
        for k in range(seg):
            a0,a1=2*math.pi*k/seg,2*math.pi*(k+1)/seg
            s.tri((cx,cy,zb),(cx+r*math.cos(a1),cy+r*math.sin(a1),zb),(cx+r*math.cos(a0),cy+r*math.sin(a0),zb),((1,1,1),hue(k+1),hue(k)))
    def screen(s,cx,cy,zf,w,h,r,col,bezel=0):
        z=zf+0.0003
        if bezel:
            o=s.outline(cx,cy,w,h,r,2); i=s.outline(cx,cy,w-2*bezel,h-2*bezel,max(r-bezel,1e-4),2); n=len(o)
            for a in range(n):
                b=(a+1)%n; s.quad((*o[a],z),(*o[b],z),(*i[b],z),(*i[a],z),(0.012,0.012,0.016))
            w-=2*bezel; h-=2*bezel; r=max(r-bezel,1e-4)
        o=s.outline(cx,cy,w,h,r,2)
        def cf(p):
            t=(p[1]-(cy-h/2))/h
            return tuple(max(0,min(1,col[k]*(0.5+1.2*t)+(0.01,0.02,0.05)[k]*t)) for k in range(3))
        for i in range(1,len(o)-1): s.tri((*o[0],z),(*o[i],z),(*o[i+1],z),(cf(o[0]),cf(o[i]),cf(o[i+1])))
        g=tuple(min(1,c+0.12+0.6*c) for c in col); t=cy+h/2-0.004; z=zf+0.0006; rr=cx+w/2-0.004; u=min(w,h)
        s.quad((rr,t-0.68*u,z),(rr,t-0.46*u,z),(cx+0.14*u,t,z),(cx-0.1*u,t,z),g)
    def camera(s,x,y,zb,n,body,lens):
        s.box(x,y,zb-0.001,0.016+0.011*(n-1)*0.0+ (0.012*(n>1)),0.016+0.013*(n>1)*(n-1)*0.6,0.003,body)
    def keys(s,cx,cy,zf,cols,rows,kw,kh,gx,gy,col):
        for r in range(rows):
            for c in range(cols):
                s.box(cx+(c-(cols-1)/2)*(kw+gx),cy-(r-(rows-1)/2)*(kh+gy),zf+0.0008,kw,kh,0.0016,col)
    def tris(s): return len(s.t)
    def mapped(s,fn):
        # returns triangle list with fn(part, point) applied to every vertex
        return [(fn(p,a),fn(p,b),fn(p,c)) for a,b,c,col,p in s.t]
    def posed(s,fns):
        # new mesh with the listed morph functions applied in order (exact poses, for previews)
        n=M(); n.t=[(a,b,c,col,p) for (a,b,c),(_,_,_,col,p) in zip(s.mapped(lambda p,x:x),s.t)]
        for f in fns: n.t=[(f(p,a),f(p,b),f(p,c),col,p) for a,b,c,col,p in n.t]
        return n
    def at(s,wd):
        # mesh at morph weights wd (dict name->weight): linear blend exactly like glTF, including the *_arc correctives
        n=M(); n.t=[]
        idf=lambda p,q:q
        for a,b,c,col,p in s.t:
            vs=[]
            for q in (a,b,c):
                v=list(q)
                for ent in s.morph:
                    nm,f0,f1=ent[:3]; fm=ent[3] if len(ent)>3 else None
                    P0=(f0 or idf)(p,q); P1=(f1 or idf)(p,q)
                    w=wd.get(nm,0)
                    for k in range(3): v[k]+=w*(P1[k]-P0[k])
                    if fm:
                        Pm=fm(p,q); wa=wd.get(nm+'_arc',0)
                        for k in range(3): v[k]+=wa*(Pm[k]-(P0[k]+P1[k])/2)
                vs.append(tuple(v))
            n.t.append((vs[0],vs[1],vs[2],col,p))
        return n
    def glb(s,path,name):
        pos=[];nor=[];colr=[];idx=[]
        for a,b,c,col,_p in s.t:
            n=norm(cross(sub(b,a),sub(c,a)))
            cs=col if isinstance(col[0],tuple) else (col,col,col)
            for v,cc in zip((a,b,c),cs):
                idx.append(len(pos)); pos.append(v); nor.append(n); colr.append(tuple(cc)+(1.0,))
        mn=[min(p[i] for p in pos) for i in range(3)]; mx=[max(p[i] for p in pos) for i in range(3)]
        N=len(pos); assert N<65535
        buf=b''; views=[]; accs=[]
        def add(data,count,typ,ctype,target,mm=None):
            nonlocal buf
            while len(buf)%4: buf+=b'\0'
            views.append({"buffer":0,"byteOffset":len(buf),"byteLength":len(data),"target":target}); buf+=data
            a={"bufferView":len(views)-1,"componentType":ctype,"count":count,"type":typ}
            if mm: a["min"],a["max"]=mm
            accs.append(a); return len(accs)-1
        pk=lambda arr,f:b''.join(struct.pack(f,*p) for p in arr)
        add(pk(pos,'<3f'),N,"VEC3",5126,34962,(mn,mx)); add(pk(nor,'<3f'),N,"VEC3",5126,34962)
        add(pk(colr,'<4f'),N,"VEC4",5126,34962)
        bi=b''.join(struct.pack('<H',i) for i in idx); add(bi,len(idx),"SCALAR",5123,34963)
        targets=[]; names=[]
        for ent in s.morph:
            nm,f0,f1=ent[:3]; fm=ent[3] if len(ent)>3 else None
            def tv(f):
                P=[];Nn=[]
                for a,b,c,col,p in s.t:
                    v=[(f(p,q) if f else q) for q in (a,b,c)]; n=norm(cross(sub(v[1],v[0]),sub(v[2],v[0])))
                    P+=v; Nn+=[n]*3
                return P,Nn
            def emit(name,dp,dn):
                dmn=[min(p[i] for p in dp) for i in range(3)]; dmx=[max(p[i] for p in dp) for i in range(3)]
                targets.append({"POSITION":add(pk(dp,'<3f'),N,"VEC3",5126,34962,(dmn,dmx)),"NORMAL":add(pk(dn,'<3f'),N,"VEC3",5126,34962)}); names.append(name)
            P0,N0=tv(f0); P1,N1=tv(f1)
            emit(nm,[tuple(P1[i][k]-P0[i][k] for k in range(3)) for i in range(N)],[tuple(N1[i][k]-N0[i][k] for k in range(3)) for i in range(N)])
            if fm:   # arc corrective: exact mid pose minus the linear mid blend. Drive with weight 4*t*(1-t) where t is this morph's weight
                Pm,Nm=tv(fm)
                emit(nm+"_arc",[tuple(Pm[i][k]-(P0[i][k]+P1[i][k])/2 for k in range(3)) for i in range(N)],[tuple(Nm[i][k]-(N0[i][k]+N1[i][k])/2 for k in range(3)) for i in range(N)])
        prim={"attributes":{"POSITION":0,"NORMAL":1,"COLOR_0":2},"indices":3,"material":0}
        mesh={"name":name,"primitives":[prim]}
        if targets: prim["targets"]=targets; mesh["weights"]=[0.0]*len(targets); mesh["extras"]={"targetNames":names,"arcNote":"X_arc corrects mid values of X: set it to 4*t*(1-t) where t is the weight of X (0 at both ends)"}
        j={"asset":{"version":"2.0","generator":"anime-life phones generator"},"scene":0,"scenes":[{"nodes":[0]}],
         "nodes":[{"mesh":0,"name":name}],"meshes":[mesh],
         "materials":[{"name":"phone_mat","pbrMetallicRoughness":{"baseColorFactor":[1,1,1,1],"metallicFactor":0.2,"roughnessFactor":0.55}}],
         "buffers":[{"byteLength":len(buf)}],"bufferViews":views,"accessors":accs}
        js=json.dumps(j,separators=(',',':')).encode()
        while len(js)%4: js+=b' '
        while len(buf)%4: buf+=b'\0'
        j["buffers"][0]["byteLength"]=len(buf)
        js=json.dumps(j,separators=(',',':')).encode()
        while len(js)%4: js+=b' '
        tot=12+8+len(js)+8+len(buf)
        open(path,'wb').write(struct.pack('<III',0x46546C67,2,tot)+struct.pack('<II',len(js),0x4E4F534A)+js+struct.pack('<II',len(buf),0x004E4942)+buf)
        return mn,mx
    def render(s,path,yaw=32,pitch=16,size=640,bg=(236,232,246)):
        import numpy as np
        S=2*size; ya,pa=math.radians(yaw),math.radians(pitch)
        def rot(p):
            x,y,z=p; x,z=x*math.cos(ya)+z*math.sin(ya),-x*math.sin(ya)+z*math.cos(ya)
            y,z=y*math.cos(pa)-z*math.sin(pa),y*math.sin(pa)+z*math.cos(pa); return (x,y,z)
        R=[(tuple(rot(a)),tuple(rot(b)),tuple(rot(c)),col) for a,b,c,col,_p in s.t]
        allp=[p for t in R for p in t[:3]]
        ext=max(max(abs(p[0]) for p in allp),max(abs(p[1]) for p in allp))
        k=S*0.44/ext; L=norm((-0.4,0.6,0.7))
        img=np.zeros((S,S,3),np.float32); img[:]=bg; zb=np.full((S,S),-1e9,np.float32)
        for a,b,c,col in R:
            n=norm(cross(sub(b,a),sub(c,a)))
            if n[2]<=0: continue
            cs=np.array(col if isinstance(col[0],tuple) else (col,col,col),np.float32)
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
            zz[sel]=z[sel]
            ci=(w0[...,None]*cs[0]+w1[...,None]*cs[1]+w2[...,None]*cs[2])*255*sh
            img[sl][sel]=ci[sel]
        im=Image.fromarray(np.clip(img,0,255).astype('uint8'))
        im.resize((size,size),Image.LANCZOS).save(path)

def phone(p):
    m=M(); w,h,dd=[x/1000 for x in p['dim']]; b=hx(p['body']); sc=hx(p['screen']); dk=(0.05,0.05,0.06); kind=p['form']
    acc=hx(p['accent']) if 'accent' in p else shade(b,0.7)
    metal=shade(b,0.8) if sum(b)>0.5 else shade(b,1.6)
    rim=hx(p['rim']) if 'rim' in p else mixc(b,(0.78,0.8,0.84),0.4)
    lensc=(0.5,0.52,0.56); GR=(1.1,0.88)
    bz=0 if p.get('nobezel') else 0.0022
    def sidebtns(h_=h,dz=0):
        if kind=='book': m.part='right'
        m.box(w/2+0.0005,h_*0.18,dz,0.0016,0.014,0.0035,metal); m.part='body'
        m.box(-w/2-0.0005,h_*0.26,dz,0.0016,0.018,0.0035,metal); m.box(-w/2-0.0005,h_*0.08,dz,0.0016,0.018,0.0035,metal)
    def front_details(top,sw):
        m.box(0,top-0.0035,dd/2+0.0007,min(0.014,sw*0.25),0.0016,0.0006,dk)   # speaker slot
        m.cyl(sw*0.0,top-0.0075,dd/2+0.0007,0.0022,0.0006,(0.02,0.02,0.05),seg=8) # selfie
    def cam(n,x,y,zb,style='plate'):
        pc=shade(b,0.55) if sum(b)>1.0 else shade(b,1.7)
        if style=='bar':
            m.rslab(0,y,zb-0.0012,w+0.0006,0.022,0.0024,0.004,pc,seg=2,bev=0.0004); x=-w/2+0.02
            for i in range(n): m.lens(x+i*0.014,y,zb-0.003,0.0033,lensc)
            return
        if n==1: pos=[(0,0)]; pw,ph=0.016,0.016
        elif n==2: pos=[(0,0.0075),(0,-0.0075)]; pw,ph=0.017,0.032
        else: pos=[(-0.0062,0.0062),(-0.0062,-0.0062),(0.0062,0)]; pw,ph=0.0285,0.0285
        m.rslab(x,y,zb-0.0011,pw,ph,0.0022,0.005,pc,seg=3,bev=0.0004)
        for (ox,oy) in pos:
            if not p.get('bumper'): m.disc(x+ox,y+oy,zb-0.0023,0.0043,shade(pc,1.6),seg=8,face=-1)   # raised lens mount ring
            m.lens(x+ox,y+oy,zb-0.0029,0.0031,lensc,seg=6 if p.get('bumper') else 8)
        m.cyl(x+0.0105 if n==3 else x+0.0,y-0.0105 if n==3 else y+ph/2+0.003,zb-0.0005,0.0014,0.001,(1,0.95,0.7),seg=6)
    if kind in('slab',):
        r=p.get('r',0.0095); m.rslab(0,0,0,w,h,dd,r,b,side=rim,grad=GR)
        sw_=0.012 if p.get('sidebezel') else 0
        m.screen(sw_/2,0,dd/2,w-0.0034-sw_,h-0.0034,r-0.0016,sc,bezel=bz); sidebtns()
        if sw_:   # e-reader: wide left bezel with page-turn keys
            for sy in(1,-1): m.rslab(-w/2+0.0065,sy*0.014,dd/2+0.0003,0.0058,0.012,0.0016,0.0015,shade(b,0.8),seg=1,bev=0)
        front_details(h/2-0.0017,w)
        if p.get('notch'): m.box(0,h/2-0.007,dd/2+0.0009,0.011,0.0035,0.0004,dk)
        if p.get('cambody'):
            cy=h/2-0.042; zb=-dd/2; leather=shade(b,0.55)
            m.rslab(0,-h*0.17,zb-0.0004,w-0.003,h*0.58,0.0008,0.005,leather)           # leather-look back panel
            m.cyl(0,cy,zb-0.0035,0.0185,0.007,shade(b,0.7),seg=12,cap=shade(b,0.5))      # lens housing
            m.cyl(0,cy,zb-0.009,0.0146,0.004,lensc,seg=12,cap=shade(b,0.35))              # barrel ring
            m.cyl(0,cy,zb-0.0116,0.0108,0.0016,(0.07,0.07,0.1),seg=10,cap=(0.04,0.06,0.15)) # glass
            m.disc(-0.0035,cy+0.0035,zb-0.0125,0.0032,(0.62,0.68,0.9),seg=4,face=-1)
            m.disc(0.0,cy-0.0175,zb-0.0072,0.0022,(0.9,0.15,0.12),seg=6,face=-1)           # red dot
            m.cyl(-w/2+0.012,cy+0.012,zb-0.0007,0.0028,0.0014,(1,0.95,0.7),seg=6)         # flash
            m.rslab(w/2-0.0085,-h*0.02,zb-0.003,0.017,h*0.5,0.006,0.006,shade(b,0.45),seg=2,bev=0)  # hand grip
            m.cyl(w/2-0.013,h/2+0.0012,-0.0015,0.0035,0.0034,(0.9,0.35,0.1),axis='y',seg=8)  # shutter button
            m.cyl(w/2-0.027,h/2+0.0010,-0.0015,0.0052,0.0028,metal,axis='y',seg=8)           # mode dial
        elif p.get('tears'):
            m.cyl(-w/2+0.0185,h/2-0.0215,-dd/2-0.0004,0.0095,0.0006,(0.08,0.12,0.09),seg=8)  # tanuki eye patch
            m.cyl(-w/2+0.0295,h/2-0.0215,-dd/2-0.0004,0.0068,0.0006,(0.08,0.12,0.09),seg=8)
            for sx in(-1,1): m.cyl(sx*(w/2-0.007),h/2+0.0005,0,0.0058,dd*0.75,shade(b,0.8),seg=8,both=True)  # round ears
            cam(1,-w/2+0.0185,h/2-0.0215,-dd/2)
        else:
            cam(p.get('cams',2),-w/2+0.0185,h/2-0.0215,-dd/2,p.get('camstyle','plate'))
        if p.get('fp'):    # back fingerprint reader
            m.disc(0,h*0.1,-dd/2-0.0003,0.0062,shade(b,0.75),seg=8,face=-1); m.disc(0,h*0.1,-dd/2-0.0007,0.0045,shade(b,0.5),seg=8,face=-1)
        if p.get('chin'): m.box(0,-h/2+0.0045,dd/2+0.0006,w*0.55,0.0016,0.0006,dk)
        if p.get('ears'):
            for sx in(-1,1): m.rslab(sx*(w/2-0.002),h/2-0.001,0,0.016,0.014,dd*0.9,0.006,acc,seg=3)
        if p.get('bumper'): m.rslab(0,0,0,w+0.004,h+0.004,dd*0.7,r+0.003,acc,seg=3,bev=0.0008)
    elif kind=='rugged':
        m.rslab(0,0,0,w,h,dd,0.005,b,seg=3,grad=GR)
        m.rslab(0,0,0,w+0.004,h-0.05,dd*0.9,0.004,dk,seg=1,bev=0)
        for sx in(-1,1):
            for sy in(-1,1):
                m.rslab(sx*(w/2-0.006),sy*(h/2-0.006),0,0.016,0.016,dd+0.003,0.004,dk,seg=1,bev=0)
                m.disc(sx*(w/2-0.006),sy*(h/2-0.006),dd/2+0.0016,0.0028,(0.6,0.62,0.66),seg=6)   # corner screws
        m.screen(0,0.002,dd/2,w-0.016,h-0.036,0.002,sc); front_details(h/2-0.012,w)
        m.box(w/2+0.0012,h*0.15,0,0.003,0.03,0.006,acc)  # SOS key
        m.box(-w/2-0.0012,h*0.15,0,0.003,0.02,0.006,dk)
        cam(2,0,h/2-0.03,-dd/2); m.cyl(0,-h/2+0.03,-dd/2-0.001,0.011,0.0022,acc,seg=8)
        for k in range(5): m.bq(0,-0.01-k*0.0075,-dd/2-0.0003,w-0.03,0.0036,shade(b,0.55))   # back tread bands
        m.box(-w/2-0.0012,-h*0.1,0,0.003,0.018,0.006,acc)   # PTT key
    elif kind=='gaming':
        W,H=h,w   # landscape
        m.rslab(0,0,0,W,H,dd,0.009,b,side=rim,grad=(1.12,0.9)); m.screen(0,0,dd/2,W-0.056,H-0.004,0.004,sc,bezel=0.0016)
        xl,xr=-(W/2-0.0125),(W/2-0.0125)
        # left: stick on top, d-pad below. right: ABXY diamond on top (coloured), stick below
        for (xc,yc) in((xl,0.014),(xr,-0.016)):
            m.cyl(xc,yc,dd/2+0.0013,0.0065,0.0026,dk,seg=8)
            m.disc(xc,yc,dd/2+0.0027,0.0042,acc,seg=8)
        m.box(xl,-0.016,dd/2+0.0008,0.0095,0.0030,0.0016,dk); m.box(xl,-0.016,dd/2+0.0008,0.0030,0.0095,0.0016,dk)
        for k,cc in enumerate(((0.2,0.8,0.35),(0.9,0.2,0.2),(0.2,0.45,0.95),(0.95,0.8,0.15))):
            a=math.radians(90*k); m.cyl(xr+0.0085*math.cos(a),0.014+0.0085*math.sin(a),dd/2+0.0008,0.0026,0.0016,cc,seg=6)
        for sx in(-1,1): m.box(sx*(W/2-0.02),H/2+0.0015,0,0.02,0.004,dd*0.6,acc)   # shoulder triggers
        m.box(0,-H/2+0.0035,dd/2+0.0006,0.02,0.0016,0.0006,dk)
        zb=-dd/2-0.0002
        m.ring_rgb(0,0,zb-0.0002,0.0125)                                  # RGB ring fan
        for i in range(5): m.bq(-0.0135+i*0.00675,0.026,zb,0.0028,0.034,dk)  # vent louvres
        for sx in(-1,1):
            for k in range(3): m.bq(sx*(W/2-0.014),-0.012-k*0.009,zb,0.0045,0.0045,shade(b,0.7) if sum(b)>0.5 else shade(b,1.8))   # grip dots
        cam(2,W/2-0.025,H/2-0.02,-dd/2)
    elif kind=='book':
        gap=0.0024; hw=(w-gap)/2; r=0.006
        m.part='right'; m.rslab(hw/2+gap/2,0,0,hw,h,dd,r,b,seg=3,side=rim,grad=GR); m.screen(hw/2+gap/2,0,dd/2,hw-0.003,h-0.003,r-0.0015,sc,bezel=bz)
        m.part='body'; m.rslab(-(hw/2+gap/2),0,0,hw,h,dd,r,b,seg=3,side=rim,grad=GR); m.screen(-(hw/2+gap/2),0,dd/2,hw-0.003,h-0.003,r-0.0015,sc,bezel=bz)
        m.part='hinge'; m.cyl(0,0,0,dd*0.52,h-0.012,metal,axis='y',seg=6); m.part='body'
        m.part='right'; m.cyl(hw/2+gap/2+0.01,h/2-0.008,dd/2+0.0008,0.0025,0.0005,(0.02,0.02,0.05))
        cam(3,w/2-0.02,h/2-0.024,-dd/2); sidebtns(h,0); m.part='body'
        G=0.0018
        def F(a):
            ca,sa=math.cos(math.radians(a)),math.sin(math.radians(a))
            def f(part,q):
                if part=='hinge': return (q[0],q[1],q[2]+(dd/2+G/2)*a/180)   # hinge barrel follows to the centre of the folded stack
                if part!='right': return q
                u=q[0]; v=q[2]-dd/2
                return (u*ca-v*sa,q[1],dd/2+u*sa+v*ca+G*a/180)
            return f
        m.morph=[('fold_half',None,F(90),F(45)),('fold_closed',F(90),F(180),F(135))]; m.F=F
    elif kind=='flip':
        hh=(h-0.006)/2; r=0.008
        m.part='top'; m.rslab(0,hh/2+0.003,0,w,hh,dd,r,b,seg=3,side=rim,grad=GR); m.part='body'; m.rslab(0,-hh/2-0.003,0,w,hh,dd,r,b,seg=3,side=rim,grad=GR)
        m.part='hinge'; m.cyl(0,0,0,dd*0.5,w-0.014,metal,axis='x',seg=6); m.part='body'
        m.screen(0,-hh/2-0.003,dd/2,w-0.004,hh-0.005,r-0.0015,sc,bezel=bz)
        m.part='top'
        m.screen(0,hh/2+0.003,dd/2,w-0.004,hh-0.005,r-0.0015,sc if p.get('both') else (0.03,0.03,0.05),bezel=bz)
        m.cyl(0,hh+0.003-0.005,dd/2+0.0008,0.0022,0.0006,(0.02,0.02,0.05))
        # cover screen + cameras on back
        m.rslab(w/2-0.019,hh+0.003-0.0185,-dd/2-0.0007,0.029,0.027,0.0014,0.004,dk,seg=2,bev=0.0003)
        m.rslab(0,hh/2+0.003-0.004+0.0,-dd/2-0.0003,w*0.5,0.003,0.0006,0.001,acc,seg=1,bev=0)
        cyc=hh+0.003-0.0185; cxc=w/2-0.019
        for oy in(0.0068,-0.0068): m.lens(cxc-0.0215,cyc+oy,-dd/2-0.0017,0.0028,lensc)   # back cameras beside the cover screen
        m.cyl(cxc-0.0215,cyc,-dd/2-0.0009,0.0012,0.0008,(1,0.95,0.7),seg=5)
        zc=-dd/2-0.0016
        m.bq(cxc-0.002,cyc+0.004,zc,0.016,0.0032,acc); m.bq(cxc-0.002,cyc-0.002,zc,0.01,0.002,shade(acc,0.6)); m.bq(cxc+0.008,cyc-0.008,zc,0.004,0.002,(0.5,0.6,0.9))   # cover-screen clock + widgets
        m.box(w/2+0.0005,hh*0.5,0,0.0016,0.014,0.0035,metal); m.part='body'
        G=0.0018
        def F(a):
            ca,sa=math.cos(math.radians(a)),math.sin(math.radians(a))
            def f(part,q):
                if part=='hinge': return (q[0],q[1]-0.003*a/180,q[2]+(dd/2+G/2)*a/180)
                if part!='top': return q
                u=q[1]; v=q[2]-dd/2
                return (q[0],u*ca-v*sa,dd/2+u*sa+v*ca+G*a/180)
            return f
        m.morph=[('fold_half',None,F(90),F(45)),('fold_closed',F(90),F(180),F(135))]; m.F=F
    elif kind=='keypad':
        m.rslab(0,0,0,w,h,dd,0.009,b,seg=3,side=rim,grad=GR); m.screen(0,h/2-0.026,dd/2,w-0.012,0.034,0.003,sc)
        m.box(0,h/2-0.0055,dd/2+0.0008,0.012,0.0016,0.0006,dk)
        m.cyl(0,-0.0045,dd/2+0.0013,0.0105,0.0026,shade(b,0.75),seg=10)
        m.cyl(0,-0.0045,dd/2+0.0028,0.0042,0.0012,acc,seg=8)
        for sx,cc in((-1,(0.2,0.7,0.3)),(1,(0.8,0.2,0.2))): m.rslab(sx*0.0165,-0.0012,dd/2+0.0013,0.011,0.0065,0.0026,0.002,cc,seg=2,bev=0.0003)
        kc=tuple(min(1,c*1.15+0.18) for c in b)
        for r_ in range(4):
            for c_ in range(3): m.rslab((c_-1)*0.0145,-0.0235-r_*0.0095,dd/2+0.0008,0.0125,0.0078,0.0016,0.0025,kc,seg=2,bev=0.0003)
        m.lens(0,h/2-0.0155,-dd/2-0.0005,0.0033,lensc)
        m.cyl(0,h/2+0.0005,0,0.0017,0.001,acc,seg=3); m.box(-w/2-0.0004,0,0,0.001,0.02,0.004,metal)
        zb=-dd/2-0.0002
        for k in range(4): m.bq(0,-h/2+0.016-k*0.0 + k*0.0045,zb,0.014,0.0022,shade(b,0.55))   # speaker slots
        m.bq(0,h*0.02,zb,w-0.012,0.0012,shade(b,0.7)); m.bq(0,-h*0.2,zb,w-0.012,0.0012,shade(b,0.7))  # battery cover seams
    elif kind=='qwerty':
        m.rslab(0,0,0,w,h,dd,0.007,b,seg=3,side=rim,grad=GR); m.screen(0,h/2-0.0245,dd/2,w-0.010,0.036,0.003,sc)
        m.cyl(0,h/2-0.0555,dd/2+0.001,0.0035,0.002,acc,seg=8)
        kc=tuple(min(1,c*1.2+0.2) for c in b)
        for r_ in range(3):
            for c_ in range(5): m.rslab((c_-2)*0.0107,-h/2+0.0345-r_*0.0095,dd/2+0.0008,0.0093,0.0078,0.0016,0.002,kc,seg=2,bev=0.0003)
        m.rslab(0,-h/2+0.0075,dd/2+0.0008,0.032,0.006,0.0016,0.002,kc,seg=2,bev=0.0003)
        cam(1,0,h/2-0.02,-dd/2); sidebtns(h*0.6)
        zb=-dd/2-0.0002; m.bq(0,-h*0.1,zb,w-0.012,0.0012,shade(b,0.7)); m.bq(0,-h/2+0.02,zb,0.022,0.0016,shade(b,1.6))
    elif kind=='slider':
        s_=0.036; H1=h-s_; th=dd*0.5
        m.rslab(0,-s_/2,-dd/4,w,H1,th,0.007,shade(b,0.7),seg=3,side=rim,grad=GR)       # lower half, keys on its top face
        m.lens(0,h/2-s_-0.016,-dd/2-0.0005,0.0033,lensc)
        for r_ in range(3):
            for c_ in range(3): m.rslab((c_-1)*0.0155,-h/2+0.0055+r_*0.0105,0.0008,0.0135,0.0085,0.0016,0.0025,acc,seg=2,bev=0.0003)
        m.part='top'
        m.rslab(0,s_/2,dd/4,w,H1,th,0.007,b,seg=3,side=rim,grad=GR); m.screen(0,s_/2,dd/2,w-0.006,H1-0.008,0.004,sc,bezel=0.0018)
        m.box(0,h/2-0.0045,dd/2+0.0009,0.012,0.0016,0.0006,dk); m.part='body'
        m.morph=[('slide_closed',None,lambda part,q:(q[0],q[1]-s_,q[2]) if part=='top' else q)]
    # back logo + antenna band for slabs (vertex-colour variety)
    lg=p.get('logo')
    if lg and kind=='slab':
        zb=-dd/2-0.0002; lc=shade(b,0.62) if sum(b)>1.3 else tuple(min(1,c*1.8+0.14) for c in b)
        ly=-h*0.16 if p.get('fp') else -h*0.06
        if lg=='ring': m.disc(0,ly,zb,0.0048,lc,seg=8,face=-1); m.disc(0,ly,zb-0.0001,0.0029,b,seg=8,face=-1)
        elif lg=='petal':
            for k in range(5):
                a=2*math.pi*k/5; m.disc(0.0035*math.cos(a),ly+0.0035*math.sin(a),zb,0.0024,lc,seg=4,face=-1)
        elif lg=='bar': m.bq(0,ly,zb,0.018,0.0012,lc); m.bq(0,ly-0.003,zb,0.01,0.0012,lc)
        elif lg=='ink': m.disc(-0.002,ly,zb,0.0036,lc,seg=6,face=-1); m.disc(0.002,ly,zb-0.0001,0.0036,shade(b,0.8),seg=6,face=-1)
        m.bq(0,-h/2+0.016,zb,w-0.003,0.0012,shade(b,0.78) if sum(b)>1.0 else shade(b,1.5))
    return m

def screens(p):
    """Active (lit) screen areas in metres, matching the geometry built in phone(): list of dict(id,part,w,h)."""
    w,h,dd=[x/1000 for x in p['dim']]; kind=p['form']; bz=0 if p.get('nobezel') else 0.0022
    if kind=='slab':
        sw_=0.012 if p.get('sidebezel') else 0
        return [dict(id='main',part='body',w=w-0.0034-sw_-2*bz,h=h-0.0034-2*bz)]
    if kind=='rugged': return [dict(id='main',part='body',w=w-0.016,h=h-0.036)]
    if kind=='gaming': return [dict(id='main',part='body',w=h-0.056-0.0032,h=w-0.004-0.0032)]
    if kind=='book':
        hw=(w-0.0024)/2; pw=hw-0.003-2*bz
        return [dict(id='inner',part='body+right',w=2*pw+(0.0024+0.003+2*bz),h=h-0.003-2*bz)]
    if kind=='flip':
        hh=(h-0.006)/2; sc=dict(w=w-0.004-2*bz,h=hh-0.005-2*bz)
        r=[dict(id='lower',part='body',**sc)]
        if p.get('both'): r.append(dict(id='upper',part='top',**sc))
        r.append(dict(id='cover',part='top (back)',w=0.029,h=0.027))
        return r
    if kind=='keypad': return [dict(id='main',part='body',w=w-0.012,h=0.034)]
    if kind=='qwerty': return [dict(id='main',part='body',w=w-0.010,h=0.036)]
    if kind=='slider': return [dict(id='main',part='top',w=w-0.006-2*0.0018,h=(h-0.036)-0.008-2*0.0018)]
    return []

P=[
 ("Kirin Works","Aurora X1","flagship",189800,"#0B1E3A","#C9CED8",(72,155,8.2),"slab",dict(logo="ring",cams=3),"glass_aurora"),
 ("Kirin Works","Aurora Mini","compact",98800,"#141B2D","#E8B4C8",(64,132,8.6),"slab",dict(logo="ring",cams=2,r=0.01),"pastel_pop"),
 ("Sakura Mobile","Hanami S5","midrange",64800,"#1A1030","#F4A6C0",(71,153,8.0),"slab",dict(logo="petal",cams=2,notch=1,fp=1),"sakura_cards"),
 ("Sakura Mobile","Hanami Lite","budget",24800,"#101820","#6C8EAD",(70,150,9.2),"slab",dict(logo="petal",cams=1,notch=1,fp=1),"simple_list"),
 ("Tanuki Tel","Pon C2","budget",14800,"#0E2418","#3F7D5A",(69,148,9.6),"slab",dict(cams=1,notch=1,tears=1),"tanuki_leaf"),
 ("Yamabiko","Fold Z7","foldable",298000,"#0E1626","#2B2F3A",(134,160,6.4),"book",dict(),"split_pane"),
 ("Yamabiko","Flip Petal","flip",128000,"#1B1230","#B9A3E3",(72,82,7.2),"flip",dict(),"retro_pixel"),
 ("Kumo Rugged","Bedrock R9","rugged",79800,"#10190F","#E0A21A",(80,168,15.5),"rugged",dict(),"hazard_big"),
 ("Raiden Gear","Storm GX","gaming",138000,"#12061E","#1A1A22",(86,176,10.5),"gaming",dict(accent="#FF2D6F"),"neon_grid"),
 ("Noir Slim","Hairline 6","slim",119800,"#05070D","#222831",(70,158,5.1),"slab",dict(logo="bar",cams=2,r=0.011),"mono_minimal"),
 ("Moshi Moshi","Gara-Kei Classic","keypad",5800,"#122B1E","#8A8F98",(50,108,17),"keypad",dict(accent="#2E7D32"),"lcd_green"),
 ("Moshi Moshi","Gara-Kei Pro","keypad",9800,"#0E2A44","#C23B3B",(54,118,15),"keypad",dict(accent="#FFD54F"),"retro_blue"),
 ("Lumen Optics","Shutter P1","camera",168000,"#1B1B1F","#2E2E34",(76,162,9.8),"slab",dict(cams=3,r=0.008,chin=1,cambody=1),"camera_dark"),
 ("Kirin Works","Aurora Max","phablet",159800,"#0D2748","#D8DCE6",(80,170,8.6),"slab",dict(logo="ring",cams=3,camstyle="bar"),"widgets_big"),
 ("Hoshi Kids","Pochi Jr","kids",19800,"#FFF3C4","#FFB84D",(66,128,12.5),"slab",dict(cams=1,r=0.014,ears=1,bumper=1,nobezel=1,accent="#FF7043",rim="#FFB84D"),"kids_bubbles"),
 ("Tsukue Biz","Memo QW","business",58800,"#0F2233","#2C3440",(64,120,13),"qwerty",dict(accent="#00B0FF"),"corporate_blue"),
 ("Yamabiko","Slide Origami","slider",44800,"#1A2230","#B22222",(60,120,18),"slider",dict(accent="#FFFFFF"),"origami_tiles"),
 ("Ink&Co","Washi E1","eink",36800,"#E7E2D3","#F2EFE6",(75,160,7.6),"slab",dict(logo="ink",cams=1,r=0.006,chin=1,sidebezel=1),"eink_paper"),
 ("Sakura Mobile","Hanami Flip Duo","flip",108000,"#2A0F2A","#F28DB2",(70,78,7.8),"flip",dict(both=1),"candy_pink"),
 ("Raiden Gear","Storm Lite","gaming",68000,"#101A2A","#1E2A3A",(82,170,9.4),"gaming",dict(accent="#00E5FF"),"cyber_teal"),
]
import sys as _s; _s.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import ui2, ui_fit
THEMES=ui2.THEMES
if __name__=="__main__":
    os.makedirs(OUT+"/models",exist_ok=True); os.makedirs(OUT+"/ui",exist_ok=True); cat=[]
    only=set(sys.argv[2].split(',')) if len(sys.argv)>2 else None
    for i,(br,nm,ty,pr,scr,body,dim,form,ex,th) in enumerate(P,1):
        pid=f"phone_{i:02d}"; p=dict(name=nm,screen=scr,body=body,dim=dim,form=form,**ex)
        m=phone(p); mn,mx=m.glb(f"{OUT}/models/{pid}.glb",pid); scrmeta=ui_fit.render(p,THEMES[th],f"{OUT}/ui",pid,screens(p))
        if only and pid in only: m.render(f"{OUT}/render_{pid}.png"); m.render(f"{OUT}/render_{pid}_back.png",yaw=155)
        T=THEMES[th]; hx2=lambda c:'#%02X%02X%02X'%c
        cat.append(dict(id=pid,brand=br,name=nm,type=ty,price=pr,screen_color=scr,body_color=body,model=f"res://assets/phones/models/{pid}.glb",
            ui_theme=th,ui_screen=f"res://assets/phones/ui/{pid}_ui.png",ui_lock_screen=f"res://assets/phones/ui/{pid}_lock.png",
            ui={"layout":T['layout'],"icon_style":T['icon'],"background":[hx2(T['bg1']),hx2(T['bg2'])],"accent":hx2(T['accent']),"text":hx2(T['text']),"tile":hx2(T['tile']),"border":hx2(T['border']),"decoration":T['deco'],"carrier":T['carrier'],"dock":not T['soft'],"softkeys":T['soft']},
            size_mm=list(dim),triangles=m.tris(),morph_targets=[n for n in (m.morph and [e for x in m.morph for e in ((x[0],x[0]+'_arc') if len(x)>3 else (x[0],))])],screens=scrmeta))
    json.dump({"version":1,"polish_round":4,"currency":"JPY","note":"all brands/models fictional","phones":cat},open(OUT+"/phones_catalog.json","w"),indent=1)
    print([(c['id'],c['triangles']) for c in cat])
