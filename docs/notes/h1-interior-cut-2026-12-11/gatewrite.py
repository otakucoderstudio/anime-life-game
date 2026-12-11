import json,time,hashlib,os,collections,sys
FAM=collections.Counter(); TFAM=collections.Counter(); CUR=['file-level']; TREE=[False]
def fam(name):
    CUR[0]=name; TREE[0]=False
def tree(name='tree'):
    CUR[0]=name; TREE[0]=True
def trace(name):
    if os.environ.get('GATE_TRACE'): print('TRACE\t%s\t%s'%(CUR[0],name))
def bump():
    # attribution is the last fam() or tree() call, never a variable that happens to be in scope:
    # a caller-frame _fam outlives its block and silently relabels every later check
    (TFAM if TREE[0] else FAM)[CUR[0]]+=1
def strip(coll):
    '''Remove any gate_result block before a run starts, so a run that dies leaves no stale green block.'''
    if os.environ.get('GATE_DRYRUN'): return
    try:
        d=json.load(open(coll),object_pairs_hook=collections.OrderedDict); c=d[list(d.keys())[0]]
        if 'gate_result' in c:
            del c['gate_result']; json.dump(d,open(coll,'w'),indent=1)
    except Exception: pass
def write(coll,gate,checks,failures,mesh):
    _s=sum(FAM.values())+sum(TFAM.values())
    print('SPLIT checks_about_the_file %d, checks_about_the_tree %d, total %d, checks run %d, failures %d'%(
        sum(FAM.values()),sum(TFAM.values()),_s,checks,failures if isinstance(failures,int) else len(failures)))
    if _s!=checks:
        strip(coll)
        raise SystemExit('REFUSED: the per-family counts sum to %d but the gate ran %d checks; the block was removed rather than left stale'%(_s,checks))
    if os.environ.get('GATE_DRYRUN'):
        print('DRYRUN file',sum(FAM.values()),dict(sorted(FAM.items())))
        print('DRYRUN tree',sum(TFAM.values()),dict(sorted(TFAM.items())),'total',_s,'checks',checks)
        return None
    b=open(mesh,'rb').read()
    d=json.load(open(coll),object_pairs_hook=collections.OrderedDict); c=d[list(d.keys())[0]]
    c['gate_result']=collections.OrderedDict([
        ('gate',gate),('mesh',os.path.basename(mesh)),
        ('mesh_sha256',hashlib.sha256(b).hexdigest()),('mesh_bytes',len(b)),
        ('mesh_triangles',c.get('mesh_triangles')),('geometry_sha256',c.get('geometry_sha256')),
        ('checks',checks),('failures',failures if isinstance(failures,int) else len(failures)),
        ('checks_about_the_file',sum(FAM.values())),('checks_about_the_tree',sum(TFAM.values())),
        ('check_families',collections.OrderedDict(sorted(FAM.items()))),('check_families_tree',collections.OrderedDict(sorted(TFAM.items()))),('check_families_sum',_s),
        ('check_families_sum_to_checks',_s==checks),
        ('ran',time.strftime('%Y-%m-%d %H:%M:%S %Z', time.localtime())+', against these exact bytes'),
        ('note','written by the gate itself as its last action, from the counters it incremented during the run; no number in this block was transcribed by hand. The gate runs after the last edit to every other field, so this number describes the bytes in this file.')])
    json.dump(d,open(coll,'w'),indent=1)
    return coll
def read_back(coll):
    d=json.load(open(coll)); c=d[list(d.keys())[0]]
    g=c['gate_result']; return g['checks'],g['failures'],hashlib.sha256(open(coll,'rb').read()).hexdigest(),os.path.getsize(coll)
