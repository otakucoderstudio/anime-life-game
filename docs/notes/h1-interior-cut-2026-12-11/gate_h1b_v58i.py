import json,struct,hashlib,sys,os,re,collections
import numpy as np
import gatewrite
# ---- THE CUT: the four modules this gate is built on, pinned by their bytes.
# A gate that imports four files and pins none of them is a number with a label on it: swap a module
# and the same record reads a different result under the same green block. Each pin is the module's
# sha256 and byte size, checked before this gate touches the record, and again as four counted checks
# in the run, so the pin is part of what the gate reports and not a comment beside it.
_PINS = {
    'gatewrite': ('de4c753df1ef610360cdf2091fd31cfac2d49c3a0402e840373811a1bf35379b', 3149),
    'gate_boxcen': ('5cf8f5ff18ea84d16c33a368e3bc24da418d580d92b868779ce6ab086f956115', 6538),
    'gate_facecov': ('6dbc80379b42e4ff750ceb50edb6848fc0b6813a9e4f367410c13dc5095fde28', 3239),
    'deliverable_scan': ('6921eab938df87857f5d2dcccbd8f953af346180120a95995850f6122fb4270c', 1762),
}
def _pin_failures():
    import importlib
    bad=[]
    for _n,_p in _PINS.items():
        try:
            _m=importlib.import_module(_n)
        except Exception as _e:
            bad.append("%s could not be imported: %s"%(_n,_e)); continue
        _f=getattr(_m,"__file__","")
        try:
            _b=open(_f,"rb").read()
        except Exception as _e:
            bad.append("%s has no readable file (%s)"%(_n,_e)); continue
        _s=hashlib.sha256(_b).hexdigest()
        if len(_b)!=_p[1] or _s!=_p[0]:
            bad.append("%s at %s is %d bytes sha %s, pinned %d bytes sha %s"%(_n,_f,len(_b),_s[:8],_p[1],_p[0][:8]))
    return bad
_BAD_PINS=_pin_failures()
if _BAD_PINS:
    raise SystemExit("REFUSED: this gate is built on four modules and at least one is not the pinned bytes; nothing was run and the record was not touched: "+"; ".join(_BAD_PINS))


COLL=sys.argv[1]; MESH=sys.argv[2]
gatewrite.strip(COLL)     # a run that dies must not leave the previous green block behind
b=open(MESH,'rb').read()
n=struct.unpack('<I',b[12:16])[0]; js=json.loads(b[20:20+n])
jl=20+n; bl=struct.unpack('<I',b[jl:jl+4])[0]; bn=b[jl+8:jl+8+bl]
def reg(i):
    a=js['accessors'][i]; bv=js['bufferViews'][a['bufferView']]; o=bv['byteOffset']+a.get('byteOffset',0)
    dt={5126:'<f4',5123:'<u2',5125:'<u4',5121:'<u1'}[a['componentType']]; nc={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
    return np.frombuffer(bn,dtype=dt,count=a['count']*nc,offset=o).reshape(a['count'],nc).copy()
_POS=[]; _T=[]; _voff=0
for pr in js['meshes'][0]['primitives']:
    _p=reg(pr['attributes']['POSITION']).astype(float)
    _POS.append(_p); _T.append(reg(pr['indices']).astype(np.int64).reshape(-1,3)+_voff); _voff+=len(_p)
P=np.vstack(_POS)
T=_T
OFF=[];s=0
for t in T: OFF.append(s); s+=len(t)
NTRI=s; NREC=len(P); BYTES=len(b); SHA=hashlib.sha256(b).hexdigest(); NAME=os.path.basename(MESH)
SIZES=[len(t) for t in T]
def tri(g0):
    for si in range(len(T)):
        if g0<OFF[si]+len(T[si]): return si,g0-OFF[si]
    raise IndexError(g0)
def nrm(q):
    c=np.cross(q[1]-q[0],q[2]-q[0]); L=np.linalg.norm(c); return c/L if L>1e-20 else c
def bary(q,x,z):
    a,bb,cc=[(v[0],v[2]) for v in q]
    den=(bb[1]-cc[1])*(a[0]-cc[0])+(cc[0]-bb[0])*(a[1]-cc[1])
    if abs(den)<1e-16: return None
    l1=((bb[1]-cc[1])*(x-cc[0])+(cc[0]-bb[0])*(z-cc[1]))/den
    l2=((cc[1]-a[1])*(x-cc[0])+(a[0]-cc[0])*(z-cc[1]))/den
    return (l1,l2,1-l1-l2)
def cast_top_any(x,z,ymax=None):
    best=None
    for si in range(len(T)):
        for li in range(len(T[si])):
            q=P[T[si][li]]
            if abs(q[:,1].max()-q[:,1].min())>1e-6: continue
            yy=float(q[0][1])
            if ymax is not None and yy>ymax+1e-9: continue
            if float(nrm(q)[1])<0.9999: continue
            b_=bary(q,x,z)
            if b_ is None or min(b_)<=1e-9: continue
            if best is None or yy>best[0]: best=(yy,OFF[si]+li)
    return best
def above(x,z,y0):
    best=None
    for si in range(len(T)):
        for li in range(len(T[si])):
            q=P[T[si][li]]
            if abs(q[:,1].max()-q[:,1].min())>1e-6: continue
            yy=float(q[0][1])
            if yy<=y0+1e-6: continue
            dz=float(q[:,2].max()-q[:,2].min())
            if dz<=0.0601 and ((q[:,2].min()>=1.4379 and q[:,2].max()<=1.5001) or (q[:,2].min()>=2.4059 and q[:,2].max()<=2.4681)):
                continue   # 0.05600 rail band on the stairwell boundary: a barrier, not a ceiling
            bl_=bary(q,x,z)
            if bl_ is None or min(bl_)<=1e-9: continue
            if best is None or yy<best[0]: best=(yy,OFF[si]+li,float(nrm(q)[1]))
    return best

c=json.load(open(COLL)); key=[k for k in c][0]; d=c[key]
fails=[]; checks=0

# ---- the site ledger (section 3 of the brief). One row per site, keyed by the frozen H1B id.
# (id, class, family, pattern). The pattern matches the check name the gate emits; ids are assigned
# once and never reused, and a site keeps its id when its name or its family moves.
# REMOVED sites are source data, not dead code with a comment: the accounting below fails if a
# removed site emits a case, so the removing list is enforced rather than remembered.
SITE_TABLE=[
 ('H1B-055','REQUIRED','gate identity',r'^module deliverable_scan '),
 ('H1B-056','REQUIRED','gate identity',r'^module gate_boxcen '),
 ('H1B-057','REQUIRED','gate identity',r'^module gate_facecov '),
 ('H1B-058','REQUIRED','gate identity',r'^module gatewrite '),
 ('H1B-054','REQUIRED','gate identity',r'^gate_sha256:'),
 ('H1B-001','REQUIRED','box centroid outward',r'^every collision box has all three'),
 ('H1B-002','REQUIRED','box centroid outward',r'^rail coverage at walker mid height'),
 ('H1B-003','REQUIRED','identity fields',r'^triangle_index_base$'),
 ('H1B-004','REQUIRED','identity fields',r'^walk_harness\.'),
 ('H1B-005','REQUIRED','identity fields',r'^walk_harness carries a mesh sha256'),
 ('H1B-059','REQUIRED','identity fields',r'^premise: clear_path carries none'),
 ('H1B-060','REQUIRED','identity fields',r'^premise: no top-level key ends in _measured_on'),
 ('H1B-006','CONDITIONAL','identity fields',r'^clear_path\.'),
 ('H1B-008','CONDITIONAL','measured_on identity',r'^[A-Za-z0-9_]+\.(mesh|mesh_sha256|mesh_bytes|mesh_triangles|records)$'),
 ('H1B-007','REQUIRED','identity fields',r'^every identity block either carries'),
 ('H1B-009','REQUIRED','measured_on identity',r'^measured_on is present'),
 ('H1B-010','REQUIRED','measured_on identity',r'^the note first sentence'),
 ('H1B-011','REQUIRED','measured_on identity',r'^note per-slot sentence present'),
 ('H1B-012','REQUIRED','measured_on identity',r'^note per-slot counts'),
 ('H1B-013','REQUIRED','measured_on identity',r'^note per-slot sum'),
 ('H1B-014','REQUIRED','measured_on identity',r'^(triangles|records|bytes) .* in \.note'),
 ('H1B-015','REQUIRED','measured_on identity',r'^sha256 in \.note'),
 ('H1B-016','REQUIRED','measured_on identity',r'^the note carries a full 64-hex'),
 ('H1B-017','REQUIRED','measured_on identity',r'^the note carries at least one'),
 ('H1B-018','REQUIRED','headroom_probes',r'^all \d+ headroom rows re-cast'),
 ('H1B-019','REQUIRED','tread_probes',r'^all \d+ tread probes land'),
 ('H1B-061','REQUIRED','file reads against the tree',r'^premise: no audit file_reads entry carries headroom_clearances'),
 ('H1B-062','REQUIRED','file reads against the tree',r'^premise: no audit file_reads entry carries headroom_min'),
 ('H1B-027','REQUIRED','file reads against the tree',r'(^file_reads|^house_5_file_reads|^house_2_and_house_4_file_reads) has entries'),
 ('H1B-021','REQUIRED','file reads against the tree',r'^(file_reads|house_5_file_reads|house_2_and_house_4_file_reads) .* exists$'),
 ('H1B-022','REQUIRED','file reads against the tree',r'^(file_reads|house_5_file_reads|house_2_and_house_4_file_reads) .* sha256$'),
 ('H1B-023','REQUIRED','file reads against the tree',r'^(file_reads|house_5_file_reads|house_2_and_house_4_file_reads) .* bytes$'),
 ('H1B-024','REMOVED','file reads against the tree',r'binary read, no json block'),
 ('H1B-025','CONDITIONAL','file reads against the tree',r'^file_reads .* headroom values'),
 ('H1B-026','CONDITIONAL','file reads against the tree',r'^file_reads .* headroom_min'),
 ('H1B-028','REQUIRED','sha resolution against the tree',r'^every 8-hex sha prefix'),
 ('H1B-029','REQUIRED','sha resolution against the tree',r'^probe_family_bases present'),
 ('H1B-030','REQUIRED','sha resolution against the tree',r'^every probe family in this record schema'),
 ('H1B-031','REQUIRED','sha resolution against the tree',r'^every probe family the gate knows'),
 ('H1B-032','REQUIRED','tread_probes',r'^tread_probes: carries rows'),
 ('H1B-074','REQUIRED','edge_probes',r'^edge_probes: carries rows'),
 ('H1B-075','REQUIRED','headroom_probes',r'^headroom_probes: carries rows'),
 ('H1B-063','ACCOUNTING','gate accounting',r'^gate accounting: the number of checks that ran'),
 ('H1B-064','ACCOUNTING','gate accounting',r'^gate accounting: family counts'),
 ('H1B-065','ACCOUNTING','gate accounting',r'^gate accounting: undeclared families'),
 ('H1B-066','ACCOUNTING','gate accounting',r'^gate accounting: the mapping comparison ran'),
 ('H1B-067','ACCOUNTING','gate accounting',r'^gate accounting: mapping rows equal'),
 ('H1B-068','ACCOUNTING','gate accounting',r'^gate accounting: mapping family-now'),
 ('H1B-069','ACCOUNTING','gate accounting',r'^gate accounting: mapping family-on-baseline'),
 ('H1B-070','ACCOUNTING','gate accounting',r'^gate accounting: mapping reconciles'),
 ('H1B-071','ACCOUNTING','gate accounting',r'^gate accounting: rows flagged moved'),
 ('H1B-072','ACCOUNTING','gate accounting',r'^gate accounting: rows flagged new'),
 ('H1B-073','ACCOUNTING','gate accounting',r'^gate accounting: rows carrying two family labels'),
 ('H1B-033','REQUIRED','probe families',r'declares its own triangle_index_base'),
 ('H1B-034','REQUIRED','probe families',r'id exists and covers the point'),
 ('H1B-035','REQUIRED','probe families',r'every probe clears 0\.001'),
 ('H1B-036','REQUIRED','identity and shas',r'^the filename carries the sha'),
 ('H1B-037','REQUIRED','identity and shas',r'^the version in the filename'),
 ('H1B-038','CONDITIONAL','tally',r'^tally sums to the family'),
 ('H1B-039','REQUIRED','supersedes consistency',r'^the outer \.supersedes and the inner'),
 ('H1B-040','REMOVED','supersedes consistency',r'name the same immediate predecessor sha, and only the (outer|inner) string exists'),
 ('H1B-041','REMOVED','supersedes consistency',r'agree that there is no predecessor string'),
 ('H1B-020','REMOVED','measured_on identity',r'^REMOVED-H1B-020'),
 ('H1B-042','REQUIRED','lineage',r'^the top-level historical_shas'),
 ('H1B-043','REQUIRED','box centroid outward',r'^box centroid outward: \d+ box components'),
 ('H1B-044','REQUIRED','box centroid outward',r'^box centroid outward: the declared global ids'),
 ('H1B-045','REQUIRED','deliverable content',r'^coincident vertex rows'),
 ('H1B-046','CONDITIONAL','deliverable content',r'^face coverage'),
 ('H1B-047','REQUIRED','deliverable content',r'^deliverable content: no [A-Z] '),
 ('H1B-048','REQUIRED','identity and shas',r'^the geometry digest in this record'),
 ('H1B-049','REQUIRED','identity fields',r'^the note declares all three conventions'),
 ('H1B-050','REQUIRED','identity fields',r'^the declared primitive base re-derives'),
 ('H1B-051','REQUIRED','identity fields',r'^every one of the \d+ probe rows names'),
 ('H1B-052','REQUIRED','identity fields',r'^the record states the geometry digest recipe'),
 ('H1B-053','REQUIRED','supersedes consistency',r'^supersedes names an immediate predecessor'),
 ('H1B-076','REQUIRED','supersedes consistency',r'^the predecessor named in supersedes is a declared read'),
 ('H1B-077','REQUIRED','gate identity',r'^the four modules this gate imports are declared in this record'),
]
SITES={}; _SITE_UNMAPPED=[]
def _site_lookup(name):
    for _sid,_cls,_fam,_pat in SITE_TABLE:
        if re.search(_pat,name): return _sid,_cls,_fam
    return None
def _site_note(name):
    _hit=_site_lookup(name)
    if _hit is None:
        _SITE_UNMAPPED.append(name); return
    _sid,_cls,_fam=_hit
    _r=SITES.setdefault(_sid,{'class':_cls,'family':_fam,'cases':0,'names':set()})
    _r['cases']+=1; _r['names'].add(name)

def chk(name,cond,detail=''):
    gatewrite.trace(name)
    gatewrite.bump()
    global checks
    checks+=1
    _site_note(name)
    if not cond: fails.append('%s: %s'%(name,detail))

def acct(sid,name,cond,detail=''):
    '''A site outside chk(). Its guard is true exactly when it fails, so a clean record shows the site
    with zero cases and a violating record shows it with one. It is a site either way: before this,
    eleven statements could fail the gate without any count covering them.'''
    global checks
    if not cond: return
    _sv=(gatewrite.CUR[0],gatewrite.TREE[0])
    gatewrite.fam('gate accounting'); gatewrite.trace(name); gatewrite.bump(); checks+=1
    gatewrite.CUR[0],gatewrite.TREE[0]=_sv
    _r=SITES.setdefault(sid,{'class':'ACCOUNTING','family':'gate accounting','cases':0,'names':set()})
    _r['cases']+=1; _r['names'].add(name)
    fails.append('%s: %s'%(name,detail))

gatewrite.fam('gate identity')
_pin_bad=_pin_failures()
for _n in sorted(_PINS):
    chk('module %s is the pinned bytes'%_n, not any(_x.startswith(_n+' ') for _x in _pin_bad), '; '.join([_x for _x in _pin_bad if _x.startswith(_n+' ')]))
# ---- section 14: the four modules, declared in the record as well as pinned in the gate.
# The pins above hold this gate to four exact files. This site holds the record to the same four files,
# read as they sit on disk beside the gate, so the record says the thing the gate enforces instead of a
# reader having to take the gate's constants as the record's statement.
_gm=d.get('gate_modules') or {}
_badgm=[]
for _n in _PINS:
    _dec=_gm.get(_n) or {}
    try:
        import importlib as _il
        _mf=getattr(_il.import_module(_n),'__file__','')
        _mb=open(_mf,'rb').read()
    except Exception as _e:
        _badgm.append((_n,'unreadable: %s'%_e)); continue
    _ms=hashlib.sha256(_mb).hexdigest()
    if str(_dec.get('sha256') or '')!=_ms or int(_dec.get('bytes') or -1)!=len(_mb):
        _badgm.append((_n,_dec.get('sha256','')[:8],_ms[:8],_dec.get('bytes'),len(_mb)))
chk('the four modules this gate imports are declared in this record with the sha256 and byte size the files on disk have',
    len(_gm)==len(_PINS) and not _badgm,'declared against disk (name, declared sha, disk sha, declared bytes, disk bytes): %s'%_badgm[:4])
# ---- section 3: the digest of the file that ran, against the digest the record declares.
# One side is read from this file as the interpreter opened it; the other is authored in the record.
# Neither is derived from the other, so agreement is evidence and not a tautology.
_GATE_SHA=hashlib.sha256(open(os.path.abspath(__file__),'rb').read()).hexdigest()
print('  gate_sha256 of the file that ran: %s'%_GATE_SHA)
chk('gate_sha256: the digest of the file that ran equals the digest this record declares',
    _GATE_SHA==str(d.get('gate_sha256_declared') or ''),'ran %s, record declares %r'%(_GATE_SHA[:12],str(d.get('gate_sha256_declared') or '')[:12]))
gatewrite.fam('box centroid outward')
_bad_box=[b.get('id') for b in (d.get('boxes') or []) if min((b.get('size') or [0,0,0]))<=0.001]
chk('every collision box has all three dimensions above 0.001',not _bad_box,str(_bad_box[:6]))
_rails=[b for b in (d.get('boxes') or []) if 'rail' in str(b.get('id',''))]
def _cover(zc):
    miss=[]; bx=sorted([b for b in _rails if abs(b['center'][2]-zc)<=b['size'][2]/2+1e-6],key=lambda b:b['center'][0])
    for i in range(len(bx)-1):
        g=bx[i+1]['center'][0]-bx[i+1]['size'][0]/2-(bx[i]['center'][0]+bx[i]['size'][0]/2)
        if g>1e-6: miss.append(('gap',round(float(g),5)))
    for x in np.arange(-2.84,1.25,0.05):
        hit=False
        for b in bx:
            if abs(x-b['center'][0])<=b['size'][0]/2+1e-6 and 0.5<=b['size'][1]: hit=True; break
        if not hit: miss.append(round(float(x),3))
    return miss
_m1=_cover(1.522); _m2=_cover(2.378)
chk('rail coverage at walker mid height, north run',not _m2,str(_m2[:6]))
gatewrite.fam('identity fields')
chk('triangle_index_base',d.get('triangle_index_base')==0,repr(d.get('triangle_index_base')))
gatewrite.fam('identity fields')
w=d['walk_harness']
for k,val in (('mesh',NAME),('mesh_sha256',SHA),('sha256',SHA),('mesh_bytes',BYTES),('bytes',BYTES),
              ('triangles',NTRI),('mesh_triangles',NTRI),('records',NREC),('mesh_vertices',NREC)):
    if k in w: chk('walk_harness.%s'%k,w[k]==val,'%r != %r'%(w[k],val))
chk('walk_harness carries a mesh sha256 and a byte count',
    'mesh_sha256' in w and 'mesh_bytes' in w,
    'walk_harness names no mesh, so its per-key checks had nothing to match')
cp=d['clear_path']
for k,val in (('mesh',NAME),('mesh_sha256',SHA),('mesh_bytes',BYTES),('mesh_triangles',NTRI),('records',NREC)):
    if k in cp: chk('clear_path.%s'%k,cp[k]==val,'%r != %r'%(cp[k],val))
# ---- section 5 premise: H1B-006 is CONDITIONAL because clear_path carries none of the five identity keys.
# The premise is its own site, so a guard nobody asserts cannot become a deleted check with a reason attached.
_IDK=('mesh','mesh_sha256','mesh_bytes','mesh_triangles','records')
chk('premise: clear_path carries none of the five identity keys, so the identity comparison above has nothing to check',
    not any(k in cp for k in _IDK), str([k for k in _IDK if k in cp]))
_nc={x['field'] for x in (d.get('identity_not_carried') or [])}
chk('premise: no top-level key ends in _measured_on, so the per-key identity comparisons over those blocks have nothing to check',
    not any(str(_f).endswith('_measured_on') for _f in d), str([_f for _f in d if str(_f).endswith('_measured_on')]))
_hasident=lambda blk: any(k in blk for k in ('mesh','mesh_sha256','sha256','mesh_bytes','bytes','triangles','mesh_triangles','records','mesh_vertices'))
_un=[]
if not _hasident(w) and 'walk_harness' not in _nc: _un.append('walk_harness')
if not _hasident(cp) and 'clear_path' not in _nc: _un.append('clear_path')
for _f in d:
    if _f.endswith('_measured_on') and isinstance(d[_f],dict) and not _hasident(d[_f]) and _f not in _nc: _un.append(_f)
chk('every identity block either carries a mesh identity or is declared as carrying none',not _un,str(_un))
gatewrite.fam('measured_on identity')
for f in d:
    if f.endswith('_measured_on') and isinstance(d[f],dict):
        blk=d[f]
        for k,val in (('mesh',NAME),('mesh_sha256',SHA),('sha256',SHA),('mesh_bytes',BYTES),('bytes',BYTES),
                      ('triangles',NTRI),('mesh_triangles',NTRI),('records',NREC),('mesh_vertices',NREC)):
            if k in blk: chk('%s.%s'%(f,k),blk[k]==val,'%r != %r'%(blk[k],val))

_NP=len(SIZES)
_pat='Per slot '+('/'.join([r'(\d+)']*_NP))+r'\.\s+(\d+) triangles, '+('\\+'.join([r'(\d+)']*_NP))+r' = (\d+)'
m=re.search(_pat,d['note'])
_mo=d.get('measured_on') if isinstance(d.get('measured_on'),dict) else {}
_mosha=str(_mo.get('mesh_sha256') or '')
_hist={str(x) for x in (d.get('historical_shas') or [])} | {SHA}
chk('measured_on is present, names a full digest, and that digest is this mesh or a declared historical sha',
    bool(_mo) and bool(re.fullmatch(r'[0-9a-f]{64}',_mosha)) and _mosha in _hist,
    'measured_on names %r, which is not in historical_shas and is not this mesh'%(_mosha[:12] or 'nothing'))
_fs=re.split(r'(?<=\.)\s',str(d.get('note') or ''),maxsplit=1)[0]
_fm=re.search(r'(et_house_\d+_int_v\d+[a-z]?-[0-9a-f]{8}\.glb)',_fs)
_fsha=re.search(r'\bsha256 ([0-9a-f]{64})\b',_fs)
chk('the note first sentence names the mesh and the digest that the record pins in mesh and mesh_sha256',
    bool(_fm) and bool(_fsha) and _fm.group(1)==d.get('mesh') and _fsha.group(1)==d.get('mesh_sha256'),
    'sentence names %s / %s, record pins %s / %s'%((_fm.group(1) if _fm else 'no mesh name'),((_fsha.group(1)[:12]) if _fsha else 'no digest'),d.get('mesh'),str(d.get('mesh_sha256'))[:12]))
chk('note per-slot sentence present',m is not None)
if m:
    g=[int(x) for x in m.groups()]
    chk('note per-slot counts',g[:len(SIZES)]==SIZES,'%r != %r'%(g[:len(SIZES)],SIZES))
    chk('note per-slot sum',sum(g[len(SIZES)+1:2*len(SIZES)+1])==g[2*len(SIZES)+1]==NTRI,'%r'%g[len(SIZES)+1:2*len(SIZES)+2])

def walk(o,path=''):
    if isinstance(o,dict):
        for k,v in o.items(): yield from walk(v,path+'.'+k)
    elif isinstance(o,list):
        for i,v in enumerate(o): yield from walk(v,path+'[%d]'%i)
    elif isinstance(o,str): yield path,o
HIST=json.dumps(d.get('history',[]))+json.dumps(d.get('history_note',''))+json.dumps(d.get('headroom_up_only_audit',{}))
STRICT=('.note','.walk_harness','.clear_path','.headroom_probes_measured_on','.tread_probes_measured_on')
exempt=[]
for p,s in walk(d):
    if s in HIST: continue
    if not p.startswith(STRICT):
        for pat in (r'\d+ triangles',r'\d+ records',r'\d+ bytes',r'sha256 [0-9a-f]{64}'):
            for g in re.findall(pat,s): exempt.append((p,g))
        continue
    for pat,val,label in ((r'(\d+) triangles',NTRI,'triangles'),(r'(\d+) records',NREC,'records'),(r'(\d+) bytes',BYTES,'bytes')):
        for g in re.findall(pat,s):
            chk('%s %s in %s'%(label,g,p),int(g)==val,'%s != %d at %s'%(g,val,p))
    for g in re.findall(r'\bsha256 ([0-9a-f]{64})\b',s):
        chk('sha256 in %s'%p,g==SHA,'%s != %s'%(g[:12],SHA[:12]))
# the check above fires once per match, so a note whose digest was truncated reports success by
# finding nothing. This one asserts the trigger is there at all: an identity field with no full
# digest in it is a failure, not a silence.
chk('the note carries a full 64-hex sha256',
    bool(re.search(r'\bsha256 [0-9a-f]{64}\b',str(d.get('note') or ''))),
    'the note holds no full digest')
chk('the note carries at least one triangles, one records and one bytes sentence',
    all(re.search(r'\d+ %s'%w,str(d.get('note') or '')) for w in ('triangles','records','bytes')),
    'the note carries no count sentence of some kind, so the per-match checks above had nothing to match')
gatewrite.fam('measured_on identity')
print('  stamp fields checked strictly: %s'%', '.join(STRICT))
for p,g in exempt:
    print('  not a mesh stamp, not checked against this mesh: %s in %s'%(g,p))

bad=0
for r in (d.get('headroom_probes') or []):
    a=above(r['x'],r['z'],r['from_y'])
    if a is None or abs(a[0]-r['from_y']-r['clearance'])>1e-6 or a[1]!=r['triangle']: bad+=1
gatewrite.fam('headroom_probes')
chk('all %d headroom rows re-cast true'%len(d.get('headroom_probes') or []),bad==0,'%d do not reproduce'%bad)

bad=[]
for r in (d.get('tread_probes') or []):
    si,li=tri(r['triangle']); q=P[T[si][li]]
    ok = abs(nrm(q)[1]-1)<1e-6 and abs(q[:,1].max()-q[:,1].min())<1e-6 and bary(q,r['x'],r['z']) is not None and min(bary(q,r['x'],r['z']))>1e-9 and abs(q[0][1]-r['expect'])<1e-6
    if not ok: bad.append(r.get('row'))
gatewrite.fam('tread_probes')
chk('all %d tread probes land on the triangle they name'%len(d.get('tread_probes') or []),not bad,str(bad))
gatewrite.fam('measured_on identity')

BASES={}  # superseded: every family is 0-based now, checked in the probe-test block below
for k,base in BASES.items():
    rows=d.get(k) or []
    if not rows or k=='headroom_probes': continue
    bad=[]
    for r in rows:
        if 'x' not in r: continue
        exp=r.get('expect',r.get('proved_y',r.get('got')))
        g=cast_top_any(r['x'],r['z'],(exp+1e-6) if exp is not None else None)
        if g is None: bad.append((r.get('label'),'no hit')); continue
        if r.get('reproved_on_this_mesh') is False:
            if abs(g[0]-r['reproved_got'])>1e-6 or g[1]!=r['reproved_triangle']: bad.append((r.get('label'),'flagged row does not match its own record'))
            continue
        if exp is not None and abs(g[0]-exp)>1e-6: bad.append((r.get('label'),'value %r != %r'%(exp,g[0])))
        elif 'triangle' in r and r['triangle']!=g[1]+base: bad.append((r.get('label'),'id %r != %d+%d'%(r['triangle'],g[1],base)))
    chk('%s %d rows reproduce under base %d'%(k,len(rows),base),not bad,str(bad[:5]))

# ---- provenance: every file the text describes is re-read here and must match ----
audit=d.get('headroom_up_only_audit') or {}
def reread(entries,field):
    for e in entries:
        p='/downloads/'+e['path']
        chk('%s %s exists'%(field,e['path']),os.path.exists(p))
        if not os.path.exists(p): continue
        b=open(p,'rb').read()
        chk('%s %s sha256'%(field,e['path']),hashlib.sha256(b).hexdigest()==e['sha256'],'%s != %s'%(hashlib.sha256(b).hexdigest()[:12],e['sha256'][:12]))
        chk('%s %s bytes'%(field,e['path']),len(b)==e['bytes'],'%d != %d'%(len(b),e['bytes']))
        if not p.lower().endswith('.json'):
            # H1B-024 stood here: a row whose condition is the literal True, asserting only that a
            # non-JSON file was read, which the sha256 and byte checks above already establish for the
            # same entry. It cannot fail on any record. Removed in v58i; the id stays in the table as
            # REMOVED so that a case reappearing here fails the ledger instead of passing quietly.
            continue
        d2=json.load(open(p)); c2=d2[list(d2.keys())[0]]
        if 'headroom_clearances' in e:
            vals=[r.get('clearance') for r in c2.get('headroom_probes') or []]
            chk('%s %s headroom values'%(field,e['path']),[round(v,4) for v in vals]==[round(v,4) for v in e['headroom_clearances']],'%r'%(vals,))
        if 'headroom_min' in e:
            chk('%s %s headroom_min'%(field,e['path']),c2.get('headroom_min')==e['headroom_min'],'%r != %r'%(c2.get('headroom_min'),e['headroom_min']))
gatewrite.tree('file reads against the tree')
_afe=audit.get('file_reads') or []
chk('premise: no audit file_reads entry carries headroom_clearances, so that comparison has nothing to check',
    not any('headroom_clearances' in e for e in _afe), str([e.get('path') for e in _afe if 'headroom_clearances' in e]))
chk('premise: no audit file_reads entry carries headroom_min, so that comparison has nothing to check',
    not any('headroom_min' in e for e in _afe), str([e.get('path') for e in _afe if 'headroom_min' in e]))
for fld in ('file_reads','house_5_file_reads','house_2_and_house_4_file_reads'):
    ents=[] if os.environ.get('GATE_HIDE_TREE') else (audit.get(fld) or [])
    chk('%s has entries'%fld,bool(ents) or fld=='house_2_and_house_4_file_reads')
    reread(ents,fld)
gatewrite.tree('sha resolution against the tree')
known={SHA}
for fld in ('file_reads','house_5_file_reads','house_2_and_house_4_file_reads'):
    for x in (audit.get(fld) or []): known.add(x['sha256'])
for x in (d.get('historical_shas') or []): known.add(x if isinstance(x,str) else x.get('sha256',''))
for x in (audit.get('named_not_opened') or []): known.add(x['sha256'])
for x in ((audit.get('declared_filename_suffixes') or {}).get('values') or []): known.add(x)
for x in (audit.get('file_reads') or [])+(audit.get('house_5_file_reads') or [])+(audit.get('house_2_and_house_4_file_reads') or []):
    for tok in re.findall(r'[0-9a-f]{8}',os.path.basename(x['path'])): known.add(tok)
for x in (audit.get('up_only_eleven',{}).get('appears_in_these_files') or []): known.add(x['sha256'])
pref=set(k[:8] for k in known if k)
found=set(re.findall(r'\b([0-9a-f]{8})\b',json.dumps(d)))
chk('every 8-hex sha prefix in this file names a file opened in this build, the mesh, a declared historical sha, or a declared not-opened file',found<=pref,str(sorted(found-pref)))

# ================= three tests on every probe row, min barycentric printed per probe =================
def _barymin(q,x,z):
    a,bb,cc=[(v[0],v[2]) for v in q]
    den=(bb[1]-cc[1])*(a[0]-cc[0])+(cc[0]-bb[0])*(a[1]-cc[1])
    if abs(den)<1e-16: return None
    l1=((bb[1]-cc[1])*(x-cc[0])+(cc[0]-bb[0])*(z-cc[1]))/den
    l2=((cc[1]-a[1])*(x-cc[0])+(a[0]-cc[0])*(z-cc[1]))/den
    return (l1,l2,1-l1-l2)
if 'tri' not in globals():
    def tri(g0):
        _s=0
        for _si,_tt in enumerate(T):
            if g0<_s+len(_tt): return _si,g0-_s
            _s+=len(_tt)
        raise IndexError(g0)
_bases=d.get('probe_family_bases') or {}
chk('probe_family_bases present and every family 0-based',bool(_bases) and all(v==0 for v in _bases.values()),repr(_bases))
_fams=('tread_probes','edge_probes','stair_surface_probes','stair_row_endpoint_probes','headroom_probes')
_insc=[str(x) for x in (d.get('probe_families_in_schema') or [])]
_nosc={x['family']:x.get('reason','') for x in (d.get('probe_families_not_in_schema') or [])}
chk('every probe family in this record schema carries rows and declares its own base',
    bool(_insc) and all((d.get(f) or []) and f in _bases for f in _insc),
    'empty or base-less: %s'%[f for f in _insc if not (d.get(f) or []) or f not in _bases])
chk('every probe family the gate knows is either in this schema or excluded with a written reason',
    all((f in _insc) or (f in _nosc and _nosc[f].strip()) for f in _fams),
    str([f for f in _fams if f not in _insc and not (f in _nosc and _nosc[f].strip())]))
for _fam in _fams:
    gatewrite.fam(_fam)
    _rows=d.get(_fam) or []
    if _fam in ('tread_probes','edge_probes','headroom_probes'):
        # H1B-032 as delivered was one site whose guard never ran on a healthy record: a must-fail
        # guard for a family that carries no rows. Under two-sided accounting a site that emits
        # nothing on a healthy record fails the gate it belongs to, so it is three sites, one per
        # family, each carrying one case here and each able to raise.
        chk('%s: carries rows, so its must-fail guard has something to guard'%_fam,bool(_rows),'the family carries no rows at all')
    if not _rows:
        continue
    chk('%s declares its own triangle_index_base'%_fam,_fam in _bases,'missing from probe_family_bases')
    _base=_bases.get(_fam,0)
    _bad=[];_bnd=[];_print=[]
    for _r in _rows:
        _nm=_r.get('row') or _r.get('label') or _r.get('what') or '?'
        _tid=_r.get('triangle')
        if 'x' not in _r or _tid is None:
            if _r.get('point_probe') is False: _bnd.append((_nm,'declared not a point probe'))
            elif (_r.get('boundary_test') or {}).get('is_boundary'): _bnd.append((_nm,'no id, declared boundary'))
            else: _bad.append((_nm,'no triangle id'))
            continue
        _g=_tid-_base
        _mb=None
        if 0<=_g<NTRI:
            _si,_li=tri(_g); _q=P[T[_si][_li]]
            _b=_barymin(_q,_r['x'],_r['z'])
            _mb=None if _b is None else min(_b)
        chk('%s %s: id exists and covers the point at its stated height'%(_fam,_nm),_mb is not None and _mb>=-1e-9,'id %s min bary %s'%(_tid,_mb))
        _print.append((_nm,_tid,_mb))
        if _mb is None: _bad.append((_nm,'no containment'))
        elif _mb<0.001:
            if (_r.get('boundary_test') or {}).get('is_boundary'): _bnd.append((_nm,round(_mb,6)))
            else: _bad.append((_nm,round(_mb,6)))
    chk('%s: every probe clears 0.001 or declares a boundary test (%d boundary rows)'%(_fam,len(_bnd)),not _bad,str(_bad[:6]))
    print('  %s: %d rows, min barycentric per probe:'%(_fam,len(_rows)))
    for _nm,_tid,_mb in _print:
        print('     %-46s tri %-6s min bary %s'%(_nm,_tid,('%.6f'%_mb) if _mb is not None else 'none'))
    for _nm,_mb in _bnd: print('     boundary: %-38s min bary %s'%(_nm,_mb))


import re as _re, os as _os
gatewrite.fam('identity and shas')
_bn=_os.path.basename(sys.argv[1]); _mm=_re.search(r'-([0-9a-f]{8})\.json$',_bn)
_b=None
for _x in (locals().get('c'),locals().get('d')):
    if isinstance(_x,dict) and 'mesh_sha256' in _x: _b=_x; break
_msh=(_b or {}).get('mesh_sha256','')
_vm=_re.search(r'et_house_1_int_(v[0-9]+[a-z]?)-[0-9a-f]{8}\.json$',_bn)
# two independent facts, two checks: one chk joining them cannot say which one failed
chk('the filename carries the sha of the mesh this collider names',
    bool(_mm) and bool(_msh) and _mm.group(1)==_msh[:8],
    '%s carries %s, the record names mesh %s'%(_bn,(_mm.group(1) if _mm else 'no sha'),(_msh[:8] or 'no mesh sha')))
chk('the version in the filename is the version the record declares',
    bool(_vm) and _vm.group(1)==d.get('collider_version'),
    'filename version %s vs collider_version %r'%((_vm.group(1) if _vm else 'none'),d.get('collider_version')))
gatewrite.fam('tally')
# a tally that does not sum to its family is a failure, not a rounding
for _k in [x for x in d if x.endswith('_measured_on')]:
    _b=d[_k]
    if not isinstance(_b,dict) or 'reproved' not in _b: continue
    _famv=_k[:-len('_measured_on')]; _rows=d.get(_famv) or []
    chk('tally sums to the family %s'%_famv, (_b.get('reproved') or 0)+(_b.get('not_reproved') or 0)==len(_rows),
        '%s + %s != %d rows'%(_b.get('reproved'),_b.get('not_reproved'),len(_rows)))

import gatewrite
# ---- outer and inner supersedes must name the same immediate predecessor (added 2026-12-09)
import re as _re2
_doc2=json.load(open(COLL)); _k2=[k for k in _doc2][0]
_out=_doc2.get('supersedes') or ''; _inn=(_doc2[_k2].get('supersedes') or '')
def _pred(s):
    m=_re2.search(r'sha256\s+([0-9a-f]{8,64})',s)
    if m: return m.group(1)[:8]
    m=_re2.search(r'v\d+-([0-9a-f]{8})\.(?:json|glb)',s)
    return m.group(1) if m else None
_po=_pred(_out); _pi=_pred(_inn)
gatewrite.fam('supersedes consistency')
if _out and _inn:
    chk('the outer .supersedes and the inner %s.supersedes name the same immediate predecessor sha'%_k2,
        _po is not None and _po==_pi,'outer %s vs inner %s'%(_po,_pi))
elif _out or _inn:
    chk('the outer .supersedes and the inner %s.supersedes name the same immediate predecessor sha, and only the %s string exists'%(_k2,'outer' if _out else 'inner'),
        True,'outer %s vs inner %s'%(_po,_pi))
else:
    chk('the outer .supersedes and the inner %s.supersedes agree that there is no predecessor string'%_k2,True)
# ---- section 10: the predecessor named in supersedes must be a declared read, and the declared read
# must be the file on disk. H1B-039 compares the two copies of the pointer and H1B-053 checks that it is
# well formed; neither can fail on a well-formed pointer to a predecessor that is not delivered. This one
# reads the predecessor itself. It does not widen the audit reread loop above, which reads what the audit
# says it read.
_tfr=list(_doc2.get('file_reads') or [])+list(d.get('file_reads') or [])
_m76=_re2.search(r'(et_house_1_int_v\d+[a-z]?-[0-9a-f]{8}\.json)\s+sha256\s+([0-9a-f]{64})',_out or _inn)
_pn76=_m76.group(1) if _m76 else None; _ps76=_m76.group(2) if _m76 else None
_e76=[e for e in _tfr if str(e.get('path','')).endswith(_pn76)] if _pn76 else []
_d76=None; _p76=None
for _e in _e76:
    # the record uses two path conventions: the top-level file_reads carries /downloads/... and the
    # audit lists carry the path relative to it. Normalise to one so the site reads the file either way.
    _p76='/downloads/'+str(_e.get('path','')).replace('/downloads/','',1).lstrip('/')
    if os.path.exists(_p76):
        _d76=hashlib.sha256(open(_p76,'rb').read()).hexdigest(); break
chk('the predecessor named in supersedes is a declared read in this file, and that read is the file on disk',
    bool(_pn76) and bool(_e76) and _d76 is not None and _d76==_ps76 and str(_e76[0].get('sha256') or '')==_ps76,
    'supersedes names %s sha256 %s; file_reads carries %d entries for it; on disk %s'%(_pn76,(_ps76 or 'none')[:12],len(_e76),('absent' if _d76 is None else _d76[:12])))
# ---- the two copies of the lineage list must be the same list (added 2026-12-09)
gatewrite.fam('lineage')
_tl=_doc2.get('historical_shas') or []
_bl=d.get('historical_shas') or []
_tj=[json.dumps(x,sort_keys=True) for x in _tl]; _bj=[json.dumps(x,sort_keys=True) for x in _bl]
_diff=next((_i for _i,(_x,_y) in enumerate(zip(_tj,_bj)) if _x!=_y), None)
chk('the top-level historical_shas and the body historical_shas carry the same entries, in the same order, with the same words',
    _tj==_bj,'top level carries %d entries, the body carries %d, first differing index %s'%(len(_tj),len(_bj),_diff))
# ---- every convex box component in every primitive, outward test against the component centroid (added 2026-12-09)
import gate_boxcen as _bc
_doc3=json.load(open(COLL)); _k3=[k for k in _doc3][0]
_decl=(_doc3[_k3].get('box_centroid_outward') or {})
gatewrite.fam('box centroid outward')
_rb=_bc.run(MESH)
_got=sorted((x['prim'],x['triangle']) for x in _rb['inward'])
_gotg=sorted(x['global'] for x in _rb['inward'])
_want=sorted((int(e['prim'])-1,int(e['local'])) for e in (_decl.get('inward') or []))
for _g in (d.get('coincident_boundary_groups') or []):
    _want=sorted(set(_want)|{(int(_g['prim'])-1,int(_l)) for _l in _g['locals']})

_wantg=sorted(int(e.get('global',e.get('global_'))) for e in (_decl.get('inward') or []))
for _g in (d.get('coincident_boundary_groups') or []):
    _wantg=sorted(set(_wantg)|{int(_x) for _x in _g['globals']})
chk('box centroid outward: %d box components tested over %d primitives, %d two-sided triangles, and the inward triangles are exactly the declared set'%(_rb['n_boxes'],_rb['prims'],_rb['two_sided']),
    _got==_want,'found %d inward, declared %d; undeclared %s; declared but not found %s'%(len(_got),len(_want),sorted(set(_got)-set(_want))[:10],sorted(set(_want)-set(_got))[:10]))
chk('box centroid outward: the declared global ids agree with the prim-local ids',_gotg==_wantg,'%s'%sorted(set(_gotg)^set(_wantg))[:10])
# ---- coincident vertex rows: a row sitting on a corner another row already occupies must carry identical position bytes
gatewrite.fam('deliverable content')
_cv=[]
for _pi,_pr in enumerate(js['meshes'][0]['primitives'],1):
    _a=js['accessors'][_pr['attributes']['POSITION']]; _bv=js['bufferViews'][_a['bufferView']]
    _o=_bv.get('byteOffset',0)+_a.get('byteOffset',0)
    _pp=reg(_pr['attributes']['POSITION'])
    _g={}
    for _r in range(len(_pp)):
        _g.setdefault(tuple(np.round(_pp[_r].astype(float),6)),[]).append(_r)
    for _k,_v in _g.items():
        if len(_v)<2: continue
        if len({bytes(bn[_o+_r*12:_o+_r*12+12]) for _r in _v})>1: _cv.append({'prim':_pi,'rows':_v})
_decl_cv=[{'prim':int(e['prim']),'rows':[int(x) for x in e['rows']]} for e in (d.get('coincident_rows_exempt') or [])]
chk('coincident vertex rows: every row that sits on a corner another row already occupies carries identical position bytes, and the exceptions are exactly the declared set',
    _cv==_decl_cv,'found %d, declared %d; found %s; declared %s'%(len(_cv),len(_decl_cv),_cv[:4],_decl_cv[:4]))
# ---- face coverage: every face in the declared inversion set must be closed from the side it faces
gatewrite.fam('deliverable content')
import gate_facecov as _gfc
_fc=_gfc.run(MESH,[{'prim':int(e['prim']),'local':int(e['local'])} for e in (_decl.get('inward') or [])])
_short=[x for x in _fc if not (isinstance(x[2],float) and x[2]>=99.9)]
chk('face coverage: every face in the declared inversion set is fully covered from the side it faces, %d faces sampled'%len(_fc),
    not _short,'below full: %s'%(_short[:8],))
# ---- deliverable content: nothing naming how our work is organised, no first person, no clock time (added 2026-12-09)
import deliverable_scan as _ds
_doc4=json.load(open(COLL)); _k4=[k for k in _doc4][0]
gatewrite.fam('deliverable content')
_hits=_ds.scan(_doc4)
for _cls in _ds.CLASSES:
    _h=[x for x in _hits if x['cls']==_cls]
    chk('deliverable content: no %s anywhere in the %d string fields of this file'%(_cls,_ds.nfields(_doc4)),not _h,
        str([(x['field'],x['token']) for x in _h[:6]]))
gatewrite.fam('identity and shas')
# the digest is recomputed here from the mesh bytes with this file's own parser, not with the
# module that wrote the number, so the check does not inherit the writer's assumptions
import struct as _st, hashlib as _hl
_gb=open(MESH,'rb').read()
_jl=_st.unpack('<I',_gb[12:16])[0]; _gjs=json.loads(_gb[20:20+_jl]); _goff=20+_jl
_gbl=_st.unpack('<I',_gb[_goff:_goff+4])[0]; _gbin=_gb[_goff+8:_goff+8+_gbl]
def _acc_bytes(i):
    _a=_gjs['accessors'][i]; _bv=_gjs['bufferViews'][_a['bufferView']]
    _o=_bv.get('byteOffset',0)+_a.get('byteOffset',0)
    _n=_a['count']*{'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[_a['type']]*{5126:4,5123:2,5125:4,5121:1,5122:2}[_a['componentType']]
    return _gbin[_o:_o+_n]
_h=_hl.sha256()
for _pr in _gjs['meshes'][0]['primitives']:
    for _blk in (_acc_bytes(_pr['attributes']['POSITION']),_acc_bytes(_pr['indices'])):
        _h.update(_st.pack('<Q',len(_blk))); _h.update(_blk)
_gsha=_h.hexdigest()
_bt=d.get('geometry_sha256')
_got=_bt[0] if isinstance(_bt,list) and _bt else None
_mog=((_mo.get('geometry_sha256') or [None])[0] if isinstance(_mo.get('geometry_sha256'),list) else None)
chk('the geometry digest in this record is the digest of this mesh bytes, and measured_on carries the same one',
    _got==_gsha and _mog==_gsha,'record %s, measured_on %s, mesh %s'%(str(_got)[:12],str(_mog)[:12],_gsha[:12]))
_tricount=[len(js['meshes'][0]['primitives'][_j]['indices'] and range(0)) for _j in range(0)]
_tricount=[]
for _pr in js['meshes'][0]['primitives']:
    _tricount.append(js['accessors'][_pr['indices']]['count']//3)
gatewrite.fam('identity fields')
_note=str(d.get('note') or '')
_base=1 if re.search(r'primitive numbers in this record are one-based',_note) else (0 if re.search(r'primitive numbers in this record are zero-based',_note) else None)
_trl=bool(re.search(r'local and global triangle indices are zero-based',_note))
_trl1=bool(re.search(r'local and global triangle indices are one-based',_note))
chk('the note declares all three conventions: the primitive base, and the base of the local and global triangle indices',_base is not None and (_trl or _trl1),
    'the note does not state the primitive base and the triangle index bases, so a reader cannot place an id in any of the three spaces')
_rows_per=[]
for _pr in js['meshes'][0]['primitives']:
    _rows_per.append(js['accessors'][_pr['attributes']['POSITION']]['count'])
_starts=[sum(_rows_per[:_i]) for _i in range(len(_rows_per))]
_ok=True; _why=''
for _e in (d.get('coincident_rows_exempt') or []):
    if _base is None: _ok=False; _why='no declared base'; break
    _i=int(_e['prim'])-_base
    if not (0<=_i<len(_rows_per)): _ok=False; _why='prim %s out of range under the declared base'%_e['prim']; break
    _bad=[r for r in _e['rows'] if not (0<=int(r)<_rows_per[_i])]
    if _bad: _ok=False; _why='row ids %s do not exist in primitive %s, which carries rows 0..%d under the declared base'%(_bad[:4],_e['prim'],_rows_per[_i]-1); break
for _g in (d.get('coincident_boundary_groups') or []):
    if _base is None: _ok=False; _why='no declared base'; break
    _i=int(_g['prim'])-_base
    if not (0<=_i<len(_rows_per)): _ok=False; _why='group prim %s out of range under the declared base'%_g['prim']; break
    _toff=sum(len(js['meshes'][0]['primitives'][_j]['indices'] and acc_idx_counts[_j]) for _j in range(_i)) if False else sum(_tricount[:_i])
    _wantg=[_toff+int(_l) for _l in _g['locals']]
    if _wantg!=[int(x) for x in _g['globals']]: _ok=False; _why='group globals %s do not equal offset %d plus locals %s under the declared base'%(_g['globals'],_toff,_g['locals']); break
if _trl1 and _ok: _ok=False; _why='the note declares the local and global triangle indices one-based, and every probe row re-cast above resolved under the zero-based reading'
chk('the declared primitive base re-derives the row set and the triangle globals the record names, and the declared triangle index base agrees with the re-casts above',_ok,_why)
gatewrite.fam('identity fields')
_rows_all=[(f,r) for f in _insc for r in (d.get(f) or [])]
_badmesh=[(f,r.get('row'),r.get('reproved_on_mesh')) for f,r in _rows_all if r.get('reproved_on_mesh')!=NAME]
chk('every one of the %d probe rows names this mesh as the mesh it was reproved on, and keeps the mesh it was first measured on'%len(_rows_all),
    not _badmesh and all(r.get('first_measured_on_mesh') for f,r in _rows_all),
    str(_badmesh[:4]) if _badmesh else str([(f,r.get('row')) for f,r in _rows_all if not r.get('first_measured_on_mesh')][:4]))
_rcp=d.get('geometry_sha256_recipe') or {}
chk('the record states the geometry digest recipe in words: length-prefixed blocks, POSITION then indices, primitives in file order',
    bool(_rcp) and 'little-endian unsigned 64-bit' in str(_rcp.get('framing')) and 'POSITION before indices' in str(_rcp.get('order')) and 'sha256' in str(_rcp.get('result')),
    'the recipe block is missing or does not state the framing and the order')
gatewrite.fam('supersedes consistency')
_sup=str(d.get('supersedes') or '')
chk('supersedes names an immediate predecessor collider with a full digest',
    bool(re.search(r'et_house_1_int_v\d+[a-z]?-[0-9a-f]{8}\.json sha256 [0-9a-f]{64}',_sup)),
    'the record carries no predecessor sentence naming a full collider digest')
gatewrite.fam('declared count')
# The declared count is compared by equality, per family as well as in total: every family the
# record declares must run exactly that many checks, and every family the gate counted must be
# declared, so no family can be checked by nobody. The requirement is stated here in the gate's own
# voice and does not refer to any record outside this file. The declaration is authored in the body
# next to gate_checks_declared and never derived from the record it counts: a record that loses
# three checks must fail against a number it did not lose.
# NOTE ON THE UNIT: this gate counts each execution of a check, so a loop over N cases contributes
# N. The agreed unit is the check site, with cases reported separately, and this gate changes to
# match in the unit cut. Until then the count this gate reports is not the count the record will
# declare.
_decln=d.get('gate_checks_declared')
# a record declares the floor of checks its own schema requires. Fewer than that is a check
# that went quiet and fails. More is the gate having gained a check since the record was cut,
# which must not force a record edit, or every gate improvement re-cuts every record.
acct('H1B-063','gate accounting: the number of checks that ran equals the number this record declares',checks!=_decln,'%d ran, %s declared'%(checks,_decln))
_fd=d.get('gate_check_families_declared') or {}
_ran=collections.Counter(gatewrite.FAM); _ran.update(gatewrite.TFAM)
_BOOK='declared count'
if _fd:
    # asserted without incrementing the check counter: the family map is a property of the whole
    # run, and the declared total stays the number of substantive checks this record requires.
    for _fn,_fv in sorted(_fd.items()):
        acct('H1B-064','gate accounting: family counts equal this record declaration',_ran.get(_fn,0)!=int(_fv),'family %s ran %d checks, this record declares %d for it'%(_fn,_ran.get(_fn,0),int(_fv)))
    _und=[_n for _n in _ran if _n!=_BOOK and _n not in _fd]
    acct('H1B-065','gate accounting: undeclared families',bool(_und),'families that ran but are not declared in this record: %s'%sorted(_und))
    gatewrite.FAM.pop(_BOOK,None); gatewrite.TFAM.pop(_BOOK,None)
# ---- the mapping must agree with this record, family by family (added 2026-12-09)
# A mapping written beside a record drifted from it once already: it documented ten family moves
# while the record carried none. An absent subject is not a pass, so a run with no mapping path
# fails rather than skipping, unless the run is explicitly marked as not a deliverable.
_map=os.environ.get('GATE_MAP'); _basep=os.environ.get('GATE_BASE')
if not _map or not _basep:
    if os.environ.get('GATE_NOMAP')=='1':
        print('  mapping comparison not run: GATE_NOMAP=1 marks this run as not a deliverable')
    else:
        acct('H1B-066','gate accounting: the mapping comparison ran',True,'GATE_MAP and GATE_BASE must both name a file, because a family attribution that nothing compares to its own documentation is a number with a label on it')
else:
    _rows=[]
    for _ln in open(_map):
        if _ln.startswith('| ') and _ln[2:3].isdigit():
            _p=[_x.strip() for _x in _ln.strip().strip('|').split('|')]
            _rows.append((int(_p[0]),_p[1],_p[2],_p[3],_p[4]))
    NEWCELL='not on v58a'
    _nowc=collections.Counter(); _basec=collections.Counter(); _newc=collections.Counter(); _flag=0; _flagnew=0
    _in=collections.Counter(); _out=collections.Counter()
    for _n,_nm,_fa,_fn,_mv in _rows:
        _nowc[_fn]+=1
        if _mv=='yes': _flag+=1
        if _mv=='new': _flagnew+=1
        if _fa==NEWCELL:
            _newc[_fn]+=1
        else:
            _basec[_fa]+=1
            if _fa!=_fn:
                _out[_fa]+=1; _in[_fn]+=1
    # the accounting family reports on the run, not on the record: a baseline run that fails carries
    # accounting cases a healthy record does not, so it is declared separately and kept out of the map.
    _rows=[_r for _r in _rows if _r[3]!='gate accounting' and _r[2]!='gate accounting']
    _ndiff=sum(1 for _r in _rows if _r[2]!=NEWCELL and _r[2]!=_r[3])
    _nnew=sum(1 for _r in _rows if _r[2]==NEWCELL)
    _mran=collections.Counter(gatewrite.FAM); _mran.update(gatewrite.TFAM); _mran.pop('gate accounting',None)
    acct('H1B-067','gate accounting: mapping rows equal the checks the gate counted',len(_rows)!=sum(_mran.values()),'the mapping carries %d rows and the gate counted %d checks'%(len(_rows),sum(_mran.values())))
    _badnow=[(f,_nowc.get(f,0),_mran.get(f,0)) for f in sorted(set(_nowc)|set(_mran)) if _nowc.get(f,0)!=_mran.get(f,0)]
    acct('H1B-068','gate accounting: mapping family-now agrees with the record',bool(_badnow),'family, mapping, record: %s'%_badnow)
    _bdoc=json.load(open(_basep)); _bg=(_bdoc[list(_bdoc.keys())[0]].get('gate_result') or {})
    _bcf=dict(_bg.get('check_families') or {}); _bcf.update(_bg.get('check_families_tree') or {}); _bcf.pop('gate accounting',None)
    _badbase=[(f,_basec.get(f,0),_bcf.get(f,0)) for f in sorted(set(_basec)|set(_bcf)) if _basec.get(f,0)!=_bcf.get(f,0)]
    acct('H1B-069','gate accounting: mapping family-on-baseline agrees with the baseline',bool(_badbase),'family, mapping, baseline: %s'%_badbase)
    _recon=[(f,_bcf.get(f,0)+_in.get(f,0)-_out.get(f,0)+_newc.get(f,0),_mran.get(f,0)) for f in sorted(set(_bcf)|set(_mran)) if _bcf.get(f,0)+_in.get(f,0)-_out.get(f,0)+_newc.get(f,0)!=_mran.get(f,0)]
    acct('H1B-070','gate accounting: mapping reconciles the baseline to this record',bool(_recon),'family, baseline plus moved in minus moved out plus new, record: %s'%_recon)
    acct('H1B-071','gate accounting: rows flagged moved equal rows with two baseline labels',_flag!=_ndiff,'%d flagged, %d differ'%(_flag,_ndiff))
    acct('H1B-072','gate accounting: rows flagged new equal rows with no baseline label',_flagnew!=_nnew,'%d flagged, %d unlabelled'%(_flagnew,_nnew))
    acct('H1B-073','gate accounting: rows carrying two family labels equal the moves in and out',_ndiff!=sum(_in.values()) or _ndiff!=sum(_out.values()),'%d differ, %d in, %d out'%(_ndiff,sum(_in.values()),sum(_out.values())))
    print('  mapping compared: %d rows, %d moved, %d new, families now %s'%(len(_rows),_ndiff,_nnew,dict(sorted(_mran.items()))))

# ---- the ledger's own accounting. Two-sided: a REQUIRED site that emitted no case is a check
# that went quiet, and a REMOVED site that emitted a case is code the removing list says is gone.
_CLS={_a:_b for _a,_b,_c,_d in SITE_TABLE}; _FAM={_a:_c for _a,_b,_c,_d in SITE_TABLE}
_sites=len(SITE_TABLE)
_cases=sum(_r['cases'] for _i,_r in SITES.items() if _r['class']!='ACCOUNTING')
_acct_cases=sum(_r['cases'] for _i,_r in SITES.items() if _r['class']=='ACCOUNTING')
_byc=collections.Counter(_CLS.values())
if _SITE_UNMAPPED:
    fails.append('checks that carry no site identity: %s'%sorted(set(_SITE_UNMAPPED)))
_req_zero=sorted(_i for _i in _CLS if _CLS[_i]=='REQUIRED' and _i not in SITES)
if _req_zero:
    fails.append('REQUIRED sites that emitted no case: %s'%_req_zero)
_rem_ran=sorted(_i for _i in SITES if _CLS.get(_i)=='REMOVED')
if _rem_ran:
    fails.append('sites on the removing list that emitted cases: %s'%[(i,SITES[i]['cases']) for i in _rem_ran])
_cond_zero=sorted(_i for _i in _CLS if _CLS[_i] in ('CONDITIONAL','ACCOUNTING') and _i not in SITES)
_lp=os.environ.get('GATE_LEDGER')
if _lp:
    _L=['# the site ledger: every site the gate carries, its class, its family and its cases on this record','',
        'Generated by the gate from the table it ran, so the cases column is measured, not declared. A site with zero cases is still a site: CONDITIONAL means its guard is false on this record, ACCOUNTING means it fires only when the run itself is in violation.','',
        '| id | class | family | cases | name on this run |','|---|---|---|---|---|']
    for _sid,_cls,_fam,_pat in SITE_TABLE:
        _r=SITES.get(_sid); _n=sorted(_r['names'])[0] if _r else ''
        _L.append('| %s | %s | %s | %d | %s |'%(_sid,_cls,_fam,(_r['cases'] if _r else 0),_n.replace('|','/')))
    open(_lp,'w').write('\n'.join(_L)+'\n')
    print('  LEDGER written to %s (%d rows)'%(_lp,len(SITE_TABLE)))
print('  LEDGER %d sites, %d record cases, %d accounting cases, %d REQUIRED %d CONDITIONAL %d REMOVED %d ACCOUNTING; zero-case sites %s'%(_sites,_cases,_acct_cases,_byc['REQUIRED'],_byc['CONDITIONAL'],_byc['REMOVED'],_byc['ACCOUNTING'],_cond_zero))
_sd=d.get('gate_sites_declared'); _cd=d.get('gate_cases_declared')
if _sd is not None and int(_sd)!=_sites:
    fails.append('the record declares %s sites and the gate carries %d'%(_sd,_sites))
if _cd is not None and int(_cd)!=_cases:
    fails.append('the record declares %s cases and the gate ran %d'%(_cd,_cases))
_w=gatewrite.write(COLL,os.path.basename(__file__),checks,len(fails) if not isinstance(fails,int) else fails,MESH)
if (fails if isinstance(fails,int) else len(fails)):
    print('GATE %s on %s: %d checks, %d failures'%(os.path.basename(COLL),NAME,checks,(fails if isinstance(fails,int) else len(fails))))
else:
    _c,_f,_sha,_n=gatewrite.read_back(COLL)
    print('GATE %s on %s: %d checks, %d failures, read back from the file (%d B, %s)'%(os.path.basename(COLL),NAME,_c,_f,_n,_sha[:12]))
for f in fails: print('  FAIL',f)
sys.exit(1 if fails else 0)
