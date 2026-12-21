# DOES A FLIGHT'S TREAD OVERHANG ITS RISER? Read out of the shipped GLBs, no walking involved.
#
# For every tread top in every interior, this pairs the tread with the riser that rises off it (a vertical face whose
# bottom is the tread's level and whose top is the next level up, within 0.12 m of the tread's far edge in the ascent
# direction) and reports far_edge - riser_plane: positive is an overhang (a nosing), zero is flush.
#
# Written 21 Dec 2026 to answer whether H5's flush riser was the anomaly behind a body that stops at the top of its
# first flight. It is not: H1, H3 and H5 are flush on every tread the matcher pairs (15, 2 and 26), H6 has one 2 cm
# overhang, and the only 3 cm nosing found is on H2 - the house that walks. Flush is the norm and a flush stair is
# walkable, so the nosing theory is dead and the defect is in where the body ends up, not in the detail.
#
#   python3 tools/flight_riser_survey.py            (run from anime-life/)
import json,struct,math,glob
def load(path):
    b=open(path,'rb').read(); off=12; js=None; binc=None
    while off<len(b):
        ln,ty=struct.unpack_from('<II',b,off); off+=8
        chunk=b[off:off+ln]; off+=ln
        if ty==0x4E4F534A: js=json.loads(chunk)
        elif ty==0x004E4942: binc=chunk
    return js,binc
def acc(j,bn,i):
    a=j['accessors'][i]; bv=j['bufferViews'][a['bufferView']]
    ncomp={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
    fmt={5126:'f',5123:'H',5125:'I',5121:'B'}[a['componentType']]
    size=struct.calcsize(fmt); start=bv.get('byteOffset',0)+a.get('byteOffset',0)
    stride=bv.get('byteStride',size*ncomp)
    return [struct.unpack_from('<'+fmt*ncomp,bn,start+k*stride) for k in range(a['count'])]
def tris(path):
    j,bn=load(path); out=[]
    for prim in j['meshes'][0]['primitives']:
        pos=acc(j,bn,prim['attributes']['POSITION']); idx=[t[0] for t in acc(j,bn,prim['indices'])]
        for t in range(0,len(idx),3):
            vs=[pos[idx[t]],pos[idx[t+1]],pos[idx[t+2]]]
            ax,ay,az=vs[1][0]-vs[0][0],vs[1][1]-vs[0][1],vs[1][2]-vs[0][2]
            bx,by,bz=vs[2][0]-vs[0][0],vs[2][1]-vs[0][1],vs[2][2]-vs[0][2]
            nx,ny,nz=ay*bz-az*by, az*bx-ax*bz, ax*by-ay*bx
            L=math.sqrt(nx*nx+ny*ny+nz*nz) or 1
            out.append((t//3,vs,(nx/L,ny/L,nz/L),0.5*L))
    return out
def clusters(tops):
    # group tread triangles at one level into treads by plan adjacency
    groups=[]
    for vs in tops:
        xs=[v[0] for v in vs]; zs=[v[2] for v in vs]
        bb=(min(xs),max(xs),min(zs),max(zs))
        placed=False
        for g in groups:
            if not (bb[1]<g[0]-0.05 or bb[0]>g[1]+0.05 or bb[3]<g[2]-0.05 or bb[2]>g[3]+0.05):
                g[0]=min(g[0],bb[0]); g[1]=max(g[1],bb[1]); g[2]=min(g[2],bb[2]); g[3]=max(g[3],bb[3]); placed=True; break
        if not placed: groups.append([bb[0],bb[1],bb[2],bb[3]])
    return groups
for path in sorted(glob.glob('assets/models/easttown/interiors/et_house_*_int.glb')):
    T=tris(path); name=path.split('/')[-1].replace('.glb','')
    up=[(i,vs,n,a) for i,vs,n,a in T if n[1]>0.99 and 0.02<a<0.45]
    levels={}
    for i,vs,n,a in up:
        y=round(vs[0][1],3)
        if max(abs(v[1]-y) for v in vs)>0.003: continue
        levels.setdefault(y,[]).append(vs)
    risers=[(i,vs,n) for i,vs,n,a in T if abs(n[1])<0.02 and (abs(abs(n[0])-1)<0.02 or abs(abs(n[2])-1)<0.02)]
    rows=[]
    for y,tops in levels.items():
        for g in clusters(tops):
            cx,cz=(g[0]+g[1])/2,(g[2]+g[3])/2
            # the next tread up within 0.8 m in plan
            best_next=None
            for y2,tops2 in levels.items():
                if not (0.05<y2-y<0.30): continue
                for g2 in clusters(tops2):
                    c2=((g2[0]+g2[1])/2,(g2[2]+g2[3])/2)
                    d=math.hypot(c2[0]-cx,c2[1]-cz)
                    if d<0.8 and (best_next is None or d<best_next[0]): best_next=(d,y2,g2,c2)
            if best_next is None: continue
            _,y2,g2,c2=best_next
            dx,dz=c2[0]-cx,c2[1]-cz
            axis=0 if abs(dx)>abs(dz) else 2
            sgn=1.0 if (dx if axis==0 else dz)>0 else -1.0
            far=(g[1] if sgn>0 else g[0]) if axis==0 else (g[3] if sgn>0 else g[2])
            # the riser rising off this tread: bottom at y, top near y2, plane within 0.12 of far
            cands=[]
            for (i,vs,n) in risers:
                bot=min(v[1] for v in vs); top=max(v[1] for v in vs)
                if abs(bot-y)>0.01 or abs(top-y2)>0.03: continue
                ax2=2 if abs(abs(n[2])-1)<0.02 else 0
                if ax2!=axis: continue
                if max(v[ax2] for v in vs)-min(v[ax2] for v in vs)>0.01: continue
                plane=vs[0][ax2]
                d=abs(plane-far)
                if d<0.12: cands.append((d,i,plane))
            if not cands: continue
            d,i,plane=min(cands)
            rows.append((y,y2,far,plane,(far-plane)*sgn,i))
    print("==",name," treads with a matched riser:",len(rows))
    for y,y2,far,plane,oh,i in sorted(rows):
        print("   tread y %.3f -> %.3f  far edge %.4f  riser plane %.4f  overhang %+.4f (tri %d)"%(y,y2,far,plane,oh,i))
