"""Permanent gate check: every convex box component in every primitive, outward test against the
component centroid, inward triangles reported by id.

Why this exists: the earlier box test grouped triangles by shared vertex ROW. A primitive that stores
three fresh rows per triangle has no shared rows at all, so every triangle was its own component and
58 inward-facing baluster triangles passed every gate. This check never looks at row identity.

How a component is found (position based, no radius):
 1. Every triangle is axis-aligned (one coordinate constant across its three corners) and defines a face
    rectangle on that axis.
 2. Two parallel face rectangles with the same extents on the other two axes fix a corner set:
    {xa,xb} x {Y0,Y1} x {Z0,Z1}.
 3. The component is every triangle whose three corners all lie in that corner set.
A fixed centroid radius cannot do this job: inside one baluster the triangle centroids are up to 0.69 m
apart while neighbouring balusters stand 0.194 m apart, so no radius separates a baluster from its
neighbour.
Outward test: triangle normal cross(v1-v0, v2-v0) against the vector from the component centroid (mean of
the eight corners) to the triangle centroid. Negative dot = inward.
A face that carries triangles of both orientations is a deliberate two-sided sheet (a plate closed from
above and below); its triangles are counted as two-sided and are not reported as inward.
"""
import json,struct,collections
import numpy as np
CT={5126:('f4',4),5123:('u2',2),5125:('u4',4)}; NC={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
def load_prims(path):
    raw=open(path,'rb').read(); off=12; ch=[]
    while off<len(raw):
        clen,ctype=struct.unpack('<II',raw[off:off+8]); ch.append((ctype,raw[off+8:off+8+clen])); off+=8+clen
    J=json.loads(ch[0][1].decode('utf-8')); BIN=ch[1][1]; out=[]
    for pr in J['meshes'][0]['primitives']:
        def arr(ai):
            a=J['accessors'][ai]; bv=J['bufferViews'][a['bufferView']]
            fmt,sz=CT[a['componentType']]; n=NC[a['type']]
            base=bv.get('byteOffset',0)+a.get('byteOffset',0)
            return np.frombuffer(BIN[base:base+a['count']*sz*n],dtype='<'+fmt).reshape(-1,n)
        out.append(dict(pos=arr(pr['attributes']['POSITION']).astype(float),
                        nrm=arr(pr['attributes']['NORMAL']).astype(float) if 'NORMAL' in pr['attributes'] else None,
                        idx=arr(pr['indices']).ravel().astype(int)))
    return out
R=6
def rp(p): return (round(float(p[0]),R),round(float(p[1]),R),round(float(p[2]),R))
def prim_boxes(pos,idx,tol=1e-6):
    T=len(idx)
    tri=[]
    for t in range(T):
        v=pos[idx[t]]; n=np.cross(v[1]-v[0],v[2]-v[0]); L=np.linalg.norm(n)
        tri.append(dict(t=t,v=v,n=n,L=L,corners=frozenset(rp(x) for x in v)))
    faces=collections.defaultdict(list); flat=[]
    for d in tri:
        if d['L']<1e-12: flat.append(d['t']); continue
        u=d['n']/d['L']; ax=int(np.argmax(np.abs(u)))
        if abs(abs(u[ax])-1.0)>1e-6: continue          # not axis aligned: not a box face
        o=[a for a in (0,1,2) if a!=ax]
        if float(d['v'][:,ax].max()-d['v'][:,ax].min())>tol: continue   # not planar on this axis
        rect=(round(float(d['v'][:,o[0]].min()),R),round(float(d['v'][:,o[0]].max()),R),
              round(float(d['v'][:,o[1]].min()),R),round(float(d['v'][:,o[1]].max()),R))
        faces[(ax,round(float(d['v'][0][ax]),R),rect)].append((d['t'],1 if u[ax]>0 else -1))
    cand=set()
    for (ax,c1,rect) in faces:
        for (ax2,c2,rect2) in faces:
            if ax2!=ax or rect2!=rect or c2<=c1: continue
            o=[a for a in (0,1,2) if a!=ax]
            S=set()
            for x in (c1,c2):
                for a in (rect[0],rect[1]):
                    for b in (rect[2],rect[3]):
                        p=[0,0,0]; p[ax]=x; p[o[0]]=a; p[o[1]]=b; S.add(tuple(p))
            cand.add(frozenset(S))
    boxes=[]
    for S in cand:
        inside=[d for d in tri if d['corners']<=S]
        if len(inside)<12: continue
        C=np.array([list(p) for p in S]).mean(0)
        byface=collections.defaultdict(lambda: collections.defaultdict(list))
        for d in inside:
            u=d['n']/d['L']; ax=int(np.argmax(np.abs(u)))
            byface[(ax,round(float(d['v'][0][ax]),R))][1 if u[ax]>0 else -1].append(
                (d['t'],tuple(round(float(x),6) for x in d['v'].mean(0))))
        twosided=set()
        for key,grp in byface.items():
            if len(grp)==2:
                a={c for _,c in grp[1]}; b={c for _,c in grp[-1]}
                if a<=b or b<=a: twosided|={t for t,_ in grp[1]}|{t for t,_ in grp[-1]}
        inward=[]
        for d in inside:
            if d['t'] in twosided: continue
            dd=float(np.dot(d['n']/d['L'],d['v'].mean(0)-C))
            if dd<-1e-4: inward.append(dict(triangle=d['t'],dot=round(dd,6),
                centroid=[round(float(x),4) for x in d['v'].mean(0)],
                normal=[round(float(x),3) for x in d['n']/d['L']],
                corner_min=[min(p[i] for p in S) for i in range(3)],
                corner_max=[max(p[i] for p in S) for i in range(3)]))
        boxes.append(dict(corners=sorted([list(p) for p in S]),triangles=[d['t'] for d in inside],
                          two_sided=sorted(twosided),inward=inward))
    return boxes,flat
def run(path):
    P=load_prims(path); OFF=[];s=0
    for p in P: OFF.append(s); s+=len(p['idx'])//3
    out=dict(path=path,prims=len(P),boxes=[],inward=[],two_sided=0,flat=[])
    for pi in range(len(P)):
        bx,flat=prim_boxes(P[pi]['pos'],P[pi]['idx'].reshape(-1,3))
        for b in bx:
            b['prim']=pi; b['global']=[t+OFF[pi] for t in b['triangles']]
            out['two_sided']+=len(b['two_sided'])
        out['boxes']+=bx
        out['flat']+=[t+OFF[pi] for t in flat]
        for b in bx:
            for x in b['inward']:
                x['prim']=pi; x['global']=x['triangle']+OFF[pi]; out['inward'].append(x)
    out['n_boxes']=len(out['boxes']); out['n_inward']=len(out['inward'])
    return out
if __name__=='__main__':
    import sys
    for p in sys.argv[1:]:
        r=run(p)
        print('%s: %d primitives, %d box components, %d inward triangles, %d triangles on two-sided faces, %d degenerate'
              %(p.split('/')[-1],r['prims'],r['n_boxes'],r['n_inward'],r['two_sided'],len(r['flat'])))
        for x in r['inward'][:70]:
            print('   INWARD prim %d local %d global %d dot %.6f at %s'%(x['prim'],x['triangle'],x['global'],x['dot'],x['centroid']))
