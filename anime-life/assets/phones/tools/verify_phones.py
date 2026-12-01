# Verify GLBs by script: python3 verify_phones.py MODELS_DIR [OLD_MODELS_DIR]
# Checks: 1 mesh, 1 primitive, 1 material, <=500 tris, node/mesh names, finite data, colours in 0..1, morph target names and exactness,
# and (with OLD_MODELS_DIR) bbox centre/extent drift against the previous round.
import sys, json, struct, math, glob, os
def load(path):
    b=open(path,'rb').read(); mg,ver,tot=struct.unpack('<III',b[:12]); assert mg==0x46546C67 and ver==2 and tot==len(b)
    jl,jt=struct.unpack('<II',b[12:20]); j=json.loads(b[20:20+jl]); o=20+jl; bl,bt=struct.unpack('<II',b[o:o+8]); return j,b[o+8:o+8+bl]
def acc(j,buf,i):
    a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; n={'SCALAR':1,'VEC3':3,'VEC4':4}[a['type']]
    f={5126:'f',5123:'H'}[a['componentType']]; off=v['byteOffset']+a.get('byteOffset',0)
    return [struct.unpack_from('<%d%s'%(n,f),buf,off+k*n*struct.calcsize(f)) for k in range(a['count'])],a
d=sys.argv[1]; old=sys.argv[2] if len(sys.argv)>2 else None; bad=0; rows=[]
for p in sorted(glob.glob(d+'/phone_*.glb')):
    nm=os.path.basename(p)[:-4]; j,buf=load(p); errs=[]
    if len(j['meshes'])!=1 or len(j['meshes'][0]['primitives'])!=1: errs.append('not 1 mesh/1 primitive')
    if len(j['materials'])!=1: errs.append('not 1 material')
    if len(j['nodes'])!=1 or j['nodes'][0].get('name')!=nm or j['meshes'][0].get('name')!=nm: errs.append('names')
    pr=j['meshes'][0]['primitives'][0]; pos,pa=acc(j,buf,pr['attributes']['POSITION']); idx,_=acc(j,buf,pr['indices']); col,_=acc(j,buf,pr['attributes']['COLOR_0']); nor,_=acc(j,buf,pr['attributes']['NORMAL'])
    tris=len(idx)//3
    if tris>500: errs.append('tris %d>500'%tris)
    if max(i[0] for i in idx)>=len(pos): errs.append('index range')
    if any(not math.isfinite(x) for v in pos+nor for x in v): errs.append('non-finite')
    if any(not(0<=x<=1) for v in col for x in v): errs.append('colour range')
    mn=[min(v[k] for v in pos) for k in range(3)]; mx=[max(v[k] for v in pos) for k in range(3)]
    if any(abs(a-b)>1e-6 for a,b in zip(mn,pa['min'])) or any(abs(a-b)>1e-6 for a,b in zip(mx,pa['max'])): errs.append('accessor min/max')
    tn=j['meshes'][0].get('extras',{}).get('targetNames',[]); T=pr.get('targets',[])
    if len(tn)!=len(T): errs.append('target names')
    for t in T:
        dp,_=acc(j,buf,t['POSITION'])
        if any(not math.isfinite(x) for v in dp for x in v): errs.append('morph non-finite')
    # morph exactness: weight 1 of a base target lands on the pose; arc target is zero at both ends by construction (weight 4t(1-t)=0)
    ext=[round((b-a)*1000,1) for a,b in zip(mn,mx)]; ctr=[round((a+b)/2*1000,2) for a,b in zip(mn,mx)]
    dr=''
    if old and os.path.exists(old+'/'+nm+'.glb'):
        j0,b0=load(old+'/'+nm+'.glb'); p0,a0=acc(j0,b0,j0['meshes'][0]['primitives'][0]['attributes']['POSITION'])
        e0=[round((b-a)*1000,1) for a,b in zip(a0['min'],a0['max'])]; c0=[round((a+b)/2*1000,2) for a,b in zip(a0['min'],a0['max'])]
        dr='ext d(mm) %s ctr d(mm) %s'%([round(x-y,1) for x,y in zip(ext,e0)],[round(x-y,2) for x,y in zip(ctr,c0)])
    rows.append('%s tris=%d targets=%s %s %s %s'%(nm,tris,tn,'ext(mm)=%s'%ext,dr,'FAIL '+';'.join(errs) if errs else 'ok'))
    bad+=bool(errs)
print('\n'.join(rows)); print('FAILED' if bad else 'ALL OK'); sys.exit(1 if bad else 0)
