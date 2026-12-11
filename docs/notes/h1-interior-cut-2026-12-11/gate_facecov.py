"""Face coverage for every triangle in the declared inversion set.
For each declared triangle, the quad it shares with its sibling is found, and the share of that
quad covered by coplanar triangles facing the same side as the declared pair is sampled.
Full coverage from that side is required. A hole, or a face closed only from the far side, fails.
"""
import struct,json
import numpy as np
AX={'x':0,'y':1,'z':2}
def _load(p):
    b=open(p,'rb').read(); jl=struct.unpack('<I',b[12:16])[0]; js=json.loads(b[20:20+jl])
    o=20+jl; bl=struct.unpack('<I',b[o:o+4])[0]; BIN=b[o+8:o+8+bl]
    def acc(i):
        a=js['accessors'][i]; bv=js['bufferViews'][a['bufferView']]
        sz={5126:4,5123:2,5125:4,5121:1}[a['componentType']]; n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
        off=bv.get('byteOffset',0)+a.get('byteOffset',0); dt={5126:'<f4',5123:'<u2',5125:'<u4',5121:'<u1'}[a['componentType']]
        return np.frombuffer(BIN,dtype=dt,count=a['count']*n,offset=off).reshape(a['count'],n)
    T=[];S=[]
    for pi,pr in enumerate(js['meshes'][0]['primitives'],1):
        P=acc(pr['attributes']['POSITION']).astype(float); idx=acc(pr['indices']).reshape(-1,3)
        for li,t in enumerate(idx): T.append(P[t]); S.append((pi,li))
    return np.array(T),S
def _inside(pt,q):
    a,b,c=q[0],q[1],q[2]; v0=c-a; v1=b-a; v2=pt-a
    d00=v0@v0; d01=v0@v1; d11=v1@v1; d20=v2@v0; d21=v2@v1
    den=d00*d11-d01*d01
    if abs(den)<1e-18: return False
    u=(d11*d20-d01*d21)/den; v=(d00*d21-d01*d20)/den
    return u>=-1e-9 and v>=-1e-9 and u+v<=1+1e-9
def run(MESH,declared,n=120):
    T,S=_load(MESH)
    out=[]
    for e in declared:
        pi=int(e['prim']); li=int(e['local'])
        idx=[i for i,s in enumerate(S) if s==(pi,li)][0]
        q=T[idx]
        corners=list(np.round(q,6))
        # sibling: another triangle of the same primitive sharing exactly two corners
        sib=None
        for j,(pj,lj) in enumerate(S):
            if pj!=pi or j==idx: continue
            sh=sum(1 for a in T[j] for b in q if np.allclose(a,b,atol=1e-6))
            if sh>=2: sib=j; break
        quad=[q[0],q[1],q[2]]+([T[sib][k] for k in range(3)] if sib is not None else [])
        P=np.array(quad)
        c=np.cross(q[1]-q[0],q[2]-q[0])
        ax=int(np.argmax(np.abs(c))); sign=np.sign(c[ax])
        cst=float(np.round(q[0][ax],6))
        o1,o2=[i for i in range(3) if i!=ax]
        lo=P[:,[o1,o2]].min(0); hi=P[:,[o1,o2]].max(0)
        if (hi-lo).min()<=1e-9: out.append((pi,li,'degenerate quad')); continue
        uu=lo[0]+(hi[0]-lo[0])*(np.arange(n)+0.5)/n; vv=lo[1]+(hi[1]-lo[1])*(np.arange(n)+0.5)/n
        U,V=np.meshgrid(uu,vv); Q=np.stack([U.ravel(),V.ravel()],1)
        on=(np.abs(T[:,:,ax]-cst)<1e-6).all(1)
        cov=np.zeros(len(Q),bool)
        for k in np.where(on)[0]:
            tk=T[k]; ck=np.cross(tk[1]-tk[0],tk[2]-tk[0])
            if abs(ck[ax])<1e-12 or np.sign(ck[ax])!=sign: continue
            qq=tk[:,[o1,o2]]
            if qq[:,0].max()<lo[0]-1e-9 or qq[:,0].min()>hi[0]+1e-9 or qq[:,1].max()<lo[1]-1e-9 or qq[:,1].min()>hi[1]+1e-9: continue
            cov=cov|np.array([_inside(p,qq) for p in Q])
        pct=100*cov.mean()
        out.append((pi,li,round(pct,2)))
    return out
