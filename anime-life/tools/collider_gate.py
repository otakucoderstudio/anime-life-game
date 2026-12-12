"""Gate a collider file against the mesh it names, with the mesh's own structure read out of the GLB.

The check this replaces walked five primitives in three places, because the H1 mesh it was written for had five. A
six-primitive mesh is not that mesh: v40 puts 442 triangles in prim 5 behind its own POSITION accessor, so a loader
that stops at prim 4 cannot reach triangle ids 1089..1530 at all, and every probe on them fails for a reason that has
nothing to do with the mesh. A gate that cannot see prim 6 passes because it did not look. So:

  * the primitive count, each primitive's triangle count and the triangle-id band it owns are READ FROM THE FILE and
    printed, never written into this script;
  * triangle ids are the file-order concatenation of every primitive's index triples, which is the space the collider
    files use, and each primitive's triangles are resolved against that primitive's own vertex table, so primitives
    that share one POSITION accessor and primitives that do not are both handled;
  * every probe row is recast on the bytes: id exists, the named triangle covers the probe's x and z in plan, the
    triangle's plane at that x and z is the row's value, and the face points the way the row needs it to;
  * the declared triangle_index_base is not believed: the whole recast runs at base 0 and at base 1 and the wrong base
    has to fail. A base that no row disagrees with is not evidence for the base;
  * the check count is counted at run time and printed at the end. It is never carried from an earlier run or from the
    file's own gate_result, which describes whoever wrote that file, not this run.

    python3 tools/collider_gate.py --glb=MESH.glb --json=COLLIDER.json [--normal-deg=15] [--slack-y=0.002]
                                   [--plan-slack=0.001] [--quiet-rows]

Exit 1 on any failure, 2 on a refusal (no declared base, unreadable file).
"""
import hashlib
import json
import math
import struct
import sys


# ---------------------------------------------------------------- GLB reading


def parse_glb(path):
    b = open(path, 'rb').read()
    ln = struct.unpack('<I', b[12:16])[0]
    j = json.loads(b[20:20 + ln])
    bin0 = b[20 + ln + 8:]
    return j, bin0, b


def accessor_bytes(j, bin0, i):
    """The accessor's own bytes, de-interleaved if the bufferView carries a stride."""
    a = j['accessors'][i]
    bv = j['bufferViews'][a['bufferView']]
    comp = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
    size = {5126: 4, 5125: 4, 5123: 2, 5121: 1}[a['componentType']]
    off = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
    stride = bv.get('byteStride') or comp * size
    if stride == comp * size:
        return bin0[off:off + a['count'] * comp * size]
    return b''.join(bin0[off + k * stride:off + k * stride + comp * size] for k in range(a['count']))


def accessor_values(j, bin0, i):
    a = j['accessors'][i]
    bv = j['bufferViews'][a['bufferView']]
    comp = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
    fmt = {5126: 'f', 5125: 'I', 5123: 'H', 5121: 'B'}[a['componentType']]
    size = {'f': 4, 'I': 4, 'H': 2, 'B': 1}[fmt]
    off = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
    stride = bv.get('byteStride') or comp * size
    return [struct.unpack_from('<' + fmt * comp, bin0, off + k * stride) for k in range(a['count'])]


def load_mesh(path):
    """(gltf, bin, raw, prims, tris). prims[i] carries the primitive's triangle count and the id band it owns;
    tris[id] is (vertex table, (a, b, c)) in file order, resolved against the primitive's own table."""
    j, bin0, raw = parse_glb(path)
    mats = [m.get('name', '?') for m in j.get('materials', [])]
    prims = []
    tris = []
    for mi, m in enumerate(j['meshes']):
        for pi, pr in enumerate(m['primitives']):
            P = accessor_values(j, bin0, pr['attributes']['POSITION'])
            if 'indices' in pr:
                idx = [t[0] for t in accessor_values(j, bin0, pr['indices'])]
            else:
                idx = list(range(len(P)))
            lo = len(tris)
            for k in range(0, len(idx) - 2, 3):
                tris.append((P, (idx[k], idx[k + 1], idx[k + 2])))
            mat = pr.get('material')
            name = mats[mat] if mat is not None and mat < len(mats) else '-'
            ds = bool(j['materials'][mat].get('doubleSided', False)) if mat is not None and mat < len(mats) else None
            prims.append({'mesh': mi, 'prim': pi, 'ntris': len(tris) - lo, 'ids': (lo, len(tris) - 1),
                          'material': name, 'doubleSided': ds, 'npos': len(P),
                          'pos_acc': pr['attributes']['POSITION'], 'idx_acc': pr.get('indices')})
    return j, bin0, raw, prims, tris


def geometry_sha256(j, bin0):
    """The method the collider files document: per primitive in file order, the POSITION accessor bytes then the index
    accessor bytes, each block prefixed with its length as a little-endian u64."""
    h = hashlib.sha256()
    for m in j['meshes']:
        for pr in m['primitives']:
            P = accessor_bytes(j, bin0, pr['attributes']['POSITION'])
            I = accessor_bytes(j, bin0, pr['indices']) if 'indices' in pr else b''
            h.update(struct.pack('<Q', len(P)))
            h.update(P)
            h.update(struct.pack('<Q', len(I)))
            h.update(I)
    return h.hexdigest()


# ---------------------------------------------------------------- triangle maths


def normal_of(P, t):
    a, b, c = P[t[0]], P[t[1]], P[t[2]]
    u = (b[0] - a[0], b[1] - a[1], b[2] - a[2])
    v = (c[0] - a[0], c[1] - a[1], c[2] - a[2])
    n = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
    L = (n[0] ** 2 + n[1] ** 2 + n[2] ** 2) ** 0.5
    return (0.0, 0.0, 0.0) if L == 0 else (n[0] / L, n[1] / L, n[2] / L)


def height_at(P, t, x, z):
    """(inside, plane height at x and z, min barycentric coordinate)."""
    a, b, c = P[t[0]], P[t[1]], P[t[2]]
    d1 = (b[0] - a[0]) * (z - a[2]) - (b[2] - a[2]) * (x - a[0])
    d2 = (c[0] - b[0]) * (z - b[2]) - (c[2] - b[2]) * (x - b[0])
    d3 = (a[0] - c[0]) * (z - c[2]) - (a[2] - c[2]) * (x - c[0])
    inside = not (((d1 < 0) or (d2 < 0) or (d3 < 0)) and ((d1 > 0) or (d2 > 0) or (d3 > 0)))
    det = (b[2] - c[2]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[2] - c[2])
    if abs(det) < 1e-12:
        return inside, None, 0.0
    l1 = ((b[2] - c[2]) * (x - c[0]) + (c[0] - b[0]) * (z - c[2])) / det
    l2 = ((c[2] - a[2]) * (x - c[0]) + (a[0] - c[0]) * (z - c[2])) / det
    l3 = 1.0 - l1 - l2
    return inside, l1 * a[1] + l2 * b[1] + l3 * c[1], min(l1, l2, l3)


def plan_dist(P, t, x, z):
    best = 1e9
    pts = [(P[i][0], P[i][2]) for i in t]
    for k in range(3):
        ax, az = pts[k]
        bx, bz = pts[(k + 1) % 3]
        dx, dz = bx - ax, bz - az
        L2 = dx * dx + dz * dz
        s = 0.0 if L2 == 0 else max(0.0, min(1.0, ((x - ax) * dx + (z - az) * dz) / L2))
        px, pz = ax + s * dx, az + s * dz
        d = ((x - px) ** 2 + (z - pz) ** 2) ** 0.5
        if d < best:
            best = d
    return best


def raycast(tris, o, d):
    """Nearest triangle along the ray o + t*d, t > 1e-9: (t, id, point). Moller-Trumbore, no backface culling."""
    best = None
    for ti, (P, t) in enumerate(tris):
        a, b, c = P[t[0]], P[t[1]], P[t[2]]
        e1 = (b[0] - a[0], b[1] - a[1], b[2] - a[2])
        e2 = (c[0] - a[0], c[1] - a[1], c[2] - a[2])
        h = (d[1] * e2[2] - d[2] * e2[1], d[2] * e2[0] - d[0] * e2[2], d[0] * e2[1] - d[1] * e2[0])
        det = e1[0] * h[0] + e1[1] * h[1] + e1[2] * h[2]
        if abs(det) < 1e-12:
            continue
        inv = 1.0 / det
        s = (o[0] - a[0], o[1] - a[1], o[2] - a[2])
        u = (s[0] * h[0] + s[1] * h[1] + s[2] * h[2]) * inv
        if u < -1e-9 or u > 1.0 + 1e-9:
            continue
        q = (s[1] * e1[2] - s[2] * e1[1], s[2] * e1[0] - s[0] * e1[2], s[0] * e1[1] - s[1] * e1[0])
        v = (d[0] * q[0] + d[1] * q[1] + d[2] * q[2]) * inv
        if v < -1e-9 or u + v > 1.0 + 1e-9:
            continue
        tt = (e2[0] * q[0] + e2[1] * q[1] + e2[2] * q[2]) * inv
        if tt <= 1e-9:
            continue
        if best is None or tt < best[0]:
            best = (tt, ti, (o[0] + d[0] * tt, o[1] + d[1] * tt, o[2] + d[2] * tt))
    return best


# The headroom rows state a rule in their own note: the 0.05600-deep bands on the stairwell boundary are skipped,
# because a guard rail's cap 0.94400 above the floor is a barrier and not a ceiling. Implemented as what a plate is: a
# plate is a SOLID with an underside and a top, and both of its faces are skipped together. A ceiling slab's underside
# has no partner inside that depth (the H1 floor plate is 0.12000 thick), so the rule cannot swallow a real ceiling.
# Every skip is printed with both heights and both triangle ids, so a reader can see what the rule removed.
#
# A PLATE IS A SOLID, NOT A PLANE, and that is the whole of this rule. The first version paired a downward face with
# the NEXT face above it that pointed the other way, so a plate whose underside carries two coincident faces at the
# same height paired with itself and left its top standing. House 1's rail cap has a -y face and a +y face both at
# 4.32400 and its top at 4.38000: the probe under the rail at (x -2.46935, z 2.42000) had its underside pair with its
# own coincident twin, and the cast then met the TOP of the same rail and reported a 1.0000 m ceiling over a rail.
# Pair the underside with the HIGHEST upward face inside the depth window and drop everything in between.
#
# TWO CLASSES THIS STILL DOES NOT CATCH, named here so the next person does not rebuild the blind spot: a rail whose
# faces are not horizontal is invisible to a vertical cast at all, and anything not thin in y is not a plate by this
# rule however much of a barrier it is.
RAIL_BAND_MAX_DEPTH = 0.0600


def upcast_all(tris, x, z, y0, horiz_cos):
    """Every horizontal face above y0 at x and z, lowest first: [(height, id, normal), ...]."""
    hits = []
    for ti, (P, t) in enumerate(tris):
        n = normal_of(P, t)
        if abs(n[1]) < horiz_cos:
            continue
        inside, h, _ = height_at(P, t, x, z)
        if h is None or not inside or h <= y0 + 1e-4:
            continue
        hits.append((h, ti, n))
    hits.sort(key=lambda r: r[0])
    return hits


def skip_thin_bands(hits, slack):
    """(kept, skipped): drop every face of a plate at most RAIL_BAND_MAX_DEPTH thick, underside through top."""
    gone = set()
    skipped = []
    n = len(hits)
    for i in range(n):
        if i in gone:
            continue
        h = hits[i]
        if h[2][1] > 0:
            continue  # a plate is entered from its underside
        top = None
        for j in range(i + 1, n):
            if hits[j][0] - h[0] > RAIL_BAND_MAX_DEPTH + slack:
                break
            if j in gone or hits[j][2][1] <= 0:
                continue
            top = j  # the highest upward face inside the window, not the nearest one
        if top is None:
            continue
        for k in range(i, top + 1):
            gone.add(k)
        skipped.append((h[0], h[1], hits[top][0], hits[top][1]))
    kept = [h for i, h in enumerate(hits) if i not in gone]
    return kept, skipped


def upcast(tris, x, z, y0, horiz_cos):
    """First horizontal face above y0 at x and z: (height, id, normal). Horizontal is |n.y| at or over horiz_cos."""
    best = None
    for ti, (P, t) in enumerate(tris):
        n = normal_of(P, t)
        if abs(n[1]) < horiz_cos:
            continue
        inside, h, _ = height_at(P, t, x, z)
        # the face the row starts on is not the face above it. 0.1 mm, because a float32 vertex at 1.82 reads 1.82000005
        # and a 1e-9 exclusion would report the floor the probe stands on as its own ceiling.
        if h is None or not inside or h <= y0 + 1e-4:
            continue
        if best is None or h < best[0]:
            best = (h, ti, n)
    return best


# ---------------------------------------------------------------- the gate


class Gate:
    def __init__(self, quiet_rows=False):
        self.checks = 0
        self.fails = 0
        self.quiet = quiet_rows
        self.families = {}

    def check(self, family, ok, line):
        self.checks += 1
        f = self.families.setdefault(family, [0, 0])
        f[0] += 1
        if not ok:
            f[1] += 1
            self.fails += 1
        if not ok or not self.quiet:
            print('%s %-26s %s' % ('PASS' if ok else 'FAIL', family, line))
        elif ok and not self.quiet:
            pass
        return ok


def main():
    glb = jf = None
    normal_deg = 15.0
    slack_y = 0.002
    plan_slack = 0.001
    quiet = False
    for a in sys.argv[1:]:
        if a.startswith('--glb='):
            glb = a[6:]
        elif a.startswith('--json='):
            jf = a[7:]
        elif a.startswith('--normal-deg='):
            normal_deg = float(a[13:])
        elif a.startswith('--slack-y='):
            slack_y = float(a[10:])
        elif a.startswith('--plan-slack='):
            plan_slack = float(a[13:])
        elif a == '--quiet-rows':
            quiet = True
    if not glb or not jf:
        print(__doc__)
        return 2

    doc = json.load(open(jf))
    rooms = [k for k, v in doc.items() if isinstance(v, dict) and 'mesh_sha256' in v]
    if len(rooms) != 1:
        print('REFUSED: %s has %d room-shaped top-level keys (%s), expected exactly one: %s'
              % (jf.split('/')[-1], len(rooms), ', '.join(rooms) or 'none', list(doc.keys())))
        return 2
    room = rooms[0]
    d = doc[room]
    others = [k for k in doc if k != room]
    if others:
        print('note: %s also carries %s at the top level, which this gate does not judge' % (jf.split('/')[-1], ', '.join(others)))

    j, bin0, raw, prims, tris = load_mesh(glb)
    sha = hashlib.sha256(raw).hexdigest()
    g = Gate(quiet)

    print('GATE %s room %s' % (jf.split('/')[-1], room))
    print('mesh %s: %d bytes, sha256 %s' % (glb.split('/')[-1], len(raw), sha))
    print('primitives %d, read from the file:' % len(prims))
    for p in prims:
        print('  prim %d (mesh %d): %4d triangles, ids %d..%d, %d vertices, POSITION accessor %d, indices %s, material %s, doubleSided %s'
              % (p['prim'], p['mesh'], p['ntris'], p['ids'][0], p['ids'][1], p['npos'], p['pos_acc'], p['idx_acc'], p['material'], p['doubleSided']))
    print('triangle id space: 0..%d (%d ids)' % (len(tris) - 1, len(tris)))

    # -- mesh identity, against the bytes
    g.check('mesh', str(d.get('mesh_sha256', '')) == sha, 'mesh_sha256 declared %s, bytes %s' % (str(d.get('mesh_sha256', ''))[:16], sha[:16]))
    g.check('mesh', int(d.get('mesh_bytes', -1)) == len(raw), 'mesh_bytes declared %s, bytes %d' % (d.get('mesh_bytes'), len(raw)))
    g.check('mesh', int(d.get('mesh_triangles', -1)) == len(tris), 'mesh_triangles declared %s, file %d' % (d.get('mesh_triangles'), len(tris)))
    gs = geometry_sha256(j, bin0)
    gdecl = d.get('geometry_sha256', '')
    gfirst = str(gdecl[0]) if isinstance(gdecl, list) and gdecl else str(gdecl)
    g.check('mesh', gfirst == gs, 'geometry_sha256 declared %s, recomputed %s' % (gfirst[:16], gs[:16]))
    if isinstance(gdecl, list) and len(gdecl) >= 2:
        # the list form also declares the structure: primitive count, then per primitive [POSITION bytes, index bytes],
        # then the file size. Each of those is recomputable from the file, so each is a check and not a decoration.
        g.check('mesh', int(gdecl[1]) == len(prims), 'geometry_sha256 declares %s primitives, file has %d' % (gdecl[1], len(prims)))
        pairs = gdecl[2] if len(gdecl) > 2 else []
        if isinstance(pairs, list) and len(pairs) == len(prims):
            bad = []
            for i, pr in enumerate(prims):
                P = accessor_bytes(j, bin0, pr['pos_acc'])
                I = accessor_bytes(j, bin0, pr['idx_acc']) if pr['idx_acc'] is not None else b''
                if [int(pairs[i][0]), int(pairs[i][1])] != [len(P), len(I)]:
                    bad.append((i, pairs[i], [len(P), len(I)]))
            g.check('mesh', not bad, 'geometry_sha256 per-primitive byte pairs match the file: %s' % ('yes' if not bad else bad))
        else:
            g.check('mesh', False, 'geometry_sha256 declares %d byte pairs for %d primitives' % (len(pairs) if isinstance(pairs, list) else -1, len(prims)))
        if len(gdecl) > 3:
            g.check('mesh', int(gdecl[3]) == len(raw), 'geometry_sha256 declares file size %s, file is %d' % (gdecl[3], len(raw)))
    g.check('mesh', sum(p['ntris'] for p in prims) == len(tris), 'primitive triangle counts sum to the id space: %d' % len(tris))
    measured = [k for k in d if k == 'measured_on' or k.endswith('_measured_on')]
    for k in measured:
        blk = d[k]
        # A MEASUREMENT ON THE SAME GEOMETRY IS A MEASUREMENT ON THIS MESH. House 5's rows (none today, but its
        # record keeps the block) were measured before a colour pass that changed the file's bytes and left every
        # triangle where it was; the block says so, and its geometry_sha256 is the one this file recomputes. Refusing
        # that is refusing a true statement about the geometry because the file was repainted. So the file hash is
        # accepted, and so is a block whose geometry_sha256 matches this file's own recomputed value. Anything else
        # is still a failure, which is what catches a record naming a mesh that is not here at all.
        _dg = (gdecl[0] if isinstance(gdecl, list) and gdecl else (gdecl if isinstance(gdecl, str) else ''))
        geo_ok = bool(blk.get('geometry_sha256')) and str(blk.get('geometry_sha256')) == str(_dg)
        if geo_ok and str(blk.get('mesh_sha256', '')) != sha:
            # A TOLERANCE THAT PASSES QUIETLY IS INDISTINGUISHABLE FROM A CHECK THAT NEVER RAN. Say on the check
            # itself that the file differs and why it is still accepted, so a later reader never has to guess
            # whether this measurement was taken on these bytes or on the ones before the repaint.
            print('NOTE measured_on    %s names %s sha256 %s, geometry_sha256 %s matches this file, accepted: the '
                  'measurement is on this geometry in an earlier file'
                  % (k, str(blk.get('mesh', '?'))[:34], str(blk.get('mesh_sha256', ''))[:16], str(blk.get('geometry_sha256'))[:16]))
        g.check('measured_on', str(blk.get('mesh_sha256', '')) == sha or geo_ok,
                '%s names mesh %s sha256 %s%s' % (k, str(blk.get('mesh', '?'))[:34], str(blk.get('mesh_sha256', ''))[:16],
                                                 ' (a different file, same geometry %s)' % str(blk.get('geometry_sha256'))[:12] if geo_ok and str(blk.get('mesh_sha256', '')) != sha else ''))
    if not measured:
        g.check('measured_on', False, 'no *_measured_on block in the file, so nothing says which mesh its rows came from')

    # -- the base is proved, not read
    if d.get('triangle_index_base') is None:
        print('REFUSED: %s declares no triangle_index_base, so its triangle ids have no declared origin' % jf.split('/')[-1])
        return 2
    declared_base = int(d['triangle_index_base'])
    cos_lim = math.cos(math.radians(normal_deg))

    def run_family(rows, family, value_key, kind, base):
        """Recast one probe family at one base. Returns (checks, fails, first failures)."""
        checks = fails = 0
        lines = []
        for r in rows:
            if 'from' in r and 'dir' in r:
                # an axis cast, not a point probe: it asserts which face a ray meets and where
                o = tuple(float(v) for v in r['from'])
                dv = tuple(float(v) for v in r['dir'])
                L = (dv[0] ** 2 + dv[1] ** 2 + dv[2] ** 2) ** 0.5
                dv = (dv[0] / L, dv[1] / L, dv[2] / L)
                axis = str(r.get('got_axis', 'z'))
                ai = {'x': 0, 'y': 1, 'z': 2}[axis]
                hit = raycast(tris, o, dv)
                checks += 1
                if hit is None:
                    fails += 1
                    lines.append('%s %s: no face on the ray from %s along %s' % (family, r.get('what', '?'), o, dv))
                else:
                    checks += 1
                    if abs(hit[2][ai] - float(r['got'])) > 1e-3:
                        fails += 1
                        lines.append('%s %s: the ray meets %s %.4f, row says %.4f' % (family, r.get('what', '?'), axis, hit[2][ai], float(r['got'])))
                    checks += 1
                    if r.get('triangle') is not None and hit[1] != int(r['triangle']) - base:
                        fails += 1
                        lines.append('%s %s: the ray meets triangle %d, row names %s' % (family, r.get('what', '?'), hit[1], r.get('triangle')))
                    if r.get('hit_point') is not None:
                        hp = tuple(float(v) for v in r['hit_point'])
                        checks += 1
                        if max(abs(hp[k] - hit[2][k]) for k in range(3)) > 1e-3:
                            fails += 1
                            lines.append('%s %s: hit point %s, row says %s' % (family, r.get('what', '?'), hit[2], hp))
                continue
            x, z = float(r['x']), float(r['z'])
            tid = None if r.get('triangle') is None else int(r['triangle']) - base
            tol = float(r.get('tolerance', 0.0) or 0.0)
            tol = min(max(tol, 1e-5), slack_y)
            if kind == 'headroom':
                y0 = float(r['from_y'])
                want = float(r[value_key])
                # HEADROOM IS THE LOWEST HORIZONTAL FACE ABOVE from_y, WHATEVER ITS THICKNESS.
                # The thin-band skip (skip_thin_bands, RAIL_BAND_MAX_DEPTH) belongs to the surface families,
                # where it stops a nosing or a trim strip being mistaken for the surface you stand on. Above a
                # head a 20 mm ceiling plate is the first thing met, not the second: skipping it reports the
                # plate's top and fails a row that names the underside correctly. H4's 17 headroom rows on
                # 1e15f3da failed exactly that way, naming triangles 487 and 488 at 2.900.
                kept = upcast_all(tris, x, z, y0, cos_lim)
                # A ROW THAT SAYS RAIL BANDS ARE EXCLUDED GETS THEM EXCLUDED. The family default above is right for a
                # ceiling (skip nothing, a 20 mm plate above a head is the first thing met), but a guard rail's cap is a
                # barrier, not a ceiling, and a row whose own label excludes rail bands was measured under that rule and
                # then checked without it. H1's north step-off is that case: the cap's underside is 4.3240 (445) with its
                # coincident twin at the same height (867) and its top at 4.3800 (443), 0.0560 apart and inside
                # RAIL_BAND_MAX_DEPTH, so the row's 5.9200 (17) is the first face above once the plate is dropped.
                # Opt-in per row, so no other headroom row changes behaviour.
                if 'rail band' in str(r.get('label', '')).lower():
                    kept, _skipped_rail = skip_thin_bands(kept, slack_y)
                hit = kept[0] if kept else None
                ok_id = tid is not None and 0 <= tid < len(tris)
                checks += 1
                if not ok_id:
                    fails += 1
                    lines.append('%s %s: triangle %s is not in this mesh (ids 0..%d)' % (family, r.get('label', '?'), r.get('triangle'), len(tris) - 1))
                else:
                    n = normal_of(*tris[tid])
                    ok = abs(n[1]) >= cos_lim
                    checks += 1
                    if not ok:
                        fails += 1
                        lines.append('%s %s: triangle %d normal (%.2f, %.2f, %.2f) is not horizontal within %.0f deg' % (family, r.get('label', '?'), tid, n[0], n[1], n[2], normal_deg))
                if hit is None:
                    checks += 1
                    fails += 1
                    lines.append('%s %s: no horizontal face above y %.4f at (%.4f, %.4f)' % (family, r.get('label', '?'), y0, x, z))
                else:
                    checks += 1
                    if abs(hit[0] - want) > tol:
                        fails += 1
                        lines.append('%s %s: first face above y %.4f is %.4f, row says %.4f' % (family, r.get('label', '?'), y0, hit[0], want))
                    checks += 1
                    if ok_id and hit[1] != tid:
                        fails += 1
                        lines.append('%s %s: the first face above is triangle %d, row names %d' % (family, r.get('label', '?'), hit[1], tid))
                if r.get('clearance') is not None:
                    checks += 1
                    if abs((want - y0) - float(r['clearance'])) > tol:
                        fails += 1
                        lines.append('%s %s: clearance %.4f is not first_above - from_y %.4f' % (family, r.get('label', '?'), float(r['clearance']), want - y0))
                continue
            # a surface probe: the named triangle must exist, cover x/z, sit at the row's value, and face up
            want = float(r[value_key])
            ok_id = tid is not None and 0 <= tid < len(tris)
            checks += 1
            if not ok_id:
                fails += 1
                lines.append('%s %s: triangle %s is not in this mesh (ids 0..%d)' % (family, r.get('row', r.get('label', '?')), r.get('triangle'), len(tris) - 1))
                continue
            P, t = tris[tid]
            inside, h, mb = height_at(P, t, x, z)
            checks += 1
            if not inside and plan_dist(P, t, x, z) > plan_slack:
                fails += 1
                lines.append('%s %s: (%.4f, %.4f) is %.3f m outside triangle %d in plan' % (family, r.get('row', r.get('label', '?')), x, z, plan_dist(P, t, x, z), tid))
            checks += 1
            if h is None or abs(h - want) > tol:
                fails += 1
                lines.append('%s %s: triangle %d plane at (%.4f, %.4f) is %s, row says %.4f' % (family, r.get('row', r.get('label', '?')), tid, x, z, ('%.4f' % h) if h is not None else 'undefined', want))
            n = normal_of(P, t)
            checks += 1
            if n[1] < cos_lim:
                fails += 1
                lines.append('%s %s: triangle %d normal (%.2f, %.2f, %.2f) is not +y within %.0f deg' % (family, r.get('row', r.get('label', '?')), tid, n[0], n[1], n[2], normal_deg))
        return checks, fails, lines

    FAMILIES = [('tread_probes', 'expect', 'surface'), ('stair_surface_probes', 'proved_y', 'surface'),
                ('stair_row_endpoint_probes', 'expect', 'surface'), ('edge_probes', 'got', 'surface'),
                ('headroom_probes', 'first_above', 'headroom')]

    print('--- base proof: the same recast at base 0 and at base 1 ---')
    base_fails = {}
    for base in (0, 1):
        tot_c = tot_f = 0
        for fam, key, kind in FAMILIES:
            c, f, _ = run_family(d.get(fam, []), fam, key, kind, base)
            tot_c += c
            tot_f += f
        base_fails[base] = (tot_c, tot_f)
        print('  base %d: %d checks, %d failing rows' % (base, tot_c, tot_f))
    # AN OUT-OF-SCOPE RECORD IS REFUSED, NOT PASSED AND NOT BLAMED. Some interiors declare no probe rows at all
    # because no walk has been designed for them yet: there is nothing to cut rows from, and rows cut now would be
    # invalidated by the next asset revision. The base proof then runs zero checks at both bases and zero checks
    # prove nothing, so this file cannot pass. It is not a failure either: nothing here has been measured and found
    # wrong. The record says so itself in probe_rows_out_of_scope, and that declaration is the only thing that turns
    # the two base-proof checks into an out-of-scope note. Every other check in this file still runs and still fails
    # on its own evidence, so a marker can never hide a mesh, measured_on or level_openings fault.
    oos = d.get('probe_rows_out_of_scope')
    fam_rows = sum(len(d.get(f, []) or []) for f in
                   ('tread_probes', 'stair_surface_probes', 'stair_row_endpoint_probes', 'edge_probes', 'headroom_probes'))
    out_of_scope = isinstance(oos, dict) and fam_rows == 0
    if out_of_scope:
        print('OUT OF SCOPE: this file declares no probe rows and declares itself out of scope for them')
        print('  reason: %s' % oos.get('reason', '(none given)'))
        print('  declared: %s' % oos.get('declared', '(undated)'))
        print('  what would change it: %s' % oos.get('what_would_change_it', '(none given)'))
        print('  not covered by this declaration: %s' % oos.get('not_covered', '(not stated)'))
        print('  The base proof runs zero checks here. Zero checks prove nothing, so this file cannot pass.')
    else:
        g.check('base', base_fails[declared_base][1] == 0,
                'the declared base %d passes every row' % declared_base)
    other = 1 - declared_base
    # A CHECK THAT RUNS ZERO TIMES IS A FAILURE. H4 and H5 both ran 0 checks at base 0 and 0 at base 1, and the
    # discrimination line still reported on them: zero checks cannot tell two bases apart, and a recast that
    # exercises nothing is not evidence. The count itself is now part of what is checked.
    if not out_of_scope:
        if base_fails[declared_base][1] > 0:
            # BASE 0 FAILING 34 AND BASE 1 FAILING 34 IS NOT DISCRIMINATION, IT IS COINCIDENCE. A
            # discrimination line that reads green because the wrong base also failed says nothing about
            # the recast, so when the declared base already fails this reports that it could not be
            # evaluated instead of passing for a reason unrelated to what it claims to check.
            g.check('base', False,
                    'the discrimination check could not be evaluated: the declared base %d already fails %d rows, '
                    'so the wrong base %d failing %d proves nothing about the remap'
                    % (declared_base, base_fails[declared_base][1], other, base_fails[other][1]))
        else:
            g.check('base', base_fails[other][1] > 0,
                    'the wrong base %d fails %d rows, so the recast can tell them apart' % (other, base_fails[other][1]))
        g.check('base', base_fails[0][0] > 0 and base_fails[1][0] > 0,
                'the base proof ran %d checks at base 0 and %d at base 1; a base proof with zero checks proves nothing, '
                'and this file declares no probe rows at all' % (base_fails[0][0], base_fails[1][0]))

    print('--- rows, at the declared base %d ---' % declared_base)
    for fam, key, kind in FAMILIES:
        rows = d.get(fam, [])
        if not rows:
            print('  %s: no rows declared' % fam)
            continue
        c, f, lines = run_family(rows, fam, key, kind, declared_base)
        for line in lines:
            print('FAIL ' + line)
        print('  %-26s rows %3d checks %3d failures %d' % (fam, len(rows), c, f))
        g.checks += c
        g.fails += f
        fcount = g.families.setdefault(fam, [0, 0])
        fcount[0] += c
        fcount[1] += f

    # -- level openings: a declared opening must be open in the mesh at that level
    ops = d.get('level_openings', [])
    levels = [float(v) for v in d.get('levels_slab_top_y', [])]
    ex = d.get('extent_x') or [min(v[0] for P, t in tris for v in [P[i] for i in t]), max(v[0] for P, t in tris for v in [P[i] for i in t])]
    ez = d.get('extent_z') or [min(v[2] for P, t in tris for v in [P[i] for i in t]), max(v[2] for P, t in tris for v in [P[i] for i in t])]
    for o in ops:
        x0, x1 = float(o['x'][0]), float(o['x'][1])
        z0, z1 = float(o['z'][0]), float(o['z'][1])
        y = float(o['y'])
        g.check('level_openings', x0 >= float(ex[0]) - plan_slack and x1 <= float(ex[1]) + plan_slack
                and z0 >= float(ez[0]) - plan_slack and z1 <= float(ez[1]) + plan_slack,
                'level %s opening x %.5f..%.5f z %.5f..%.5f is inside the declared extent x %s..%s z %s..%s'
                % (o.get('level'), x0, x1, z0, z1, ex[0], ex[1], ez[0], ez[1]))
        g.check('level_openings', any(abs(y - lv) <= 1e-4 for lv in levels),
                'level %s opening sits at y %.4f, which is one of the declared levels %s' % (o.get('level'), y, levels))
        cover = []
        for P, t in tris:
            ys = [P[i][1] for i in t]
            if max(ys) > y + 0.01 or min(ys) < y - 0.01:
                continue
            # inset samples: a corner of the rect sits on the boundary of the floor that is left, so a corner sample
            # reports the edge triangle next to the hole as if the floor were still there
            for sx, sz in ((x0 + 0.02, z0 + 0.02), (x1 - 0.02, z0 + 0.02), (x0 + 0.02, z1 - 0.02), (x1 - 0.02, z1 - 0.02),
                           ((x0 + x1) / 2, (z0 + z1) / 2)):
                inside, h, _ = height_at(P, t, sx, sz)
                if inside and h is not None and abs(h - y) <= 0.01:
                    cover.append((sx, sz))
                    break
        g.check('level_openings', not cover,
                'the floor at y %.4f is open over x %.5f..%.5f z %.5f..%.5f%s'
                % (y, x0, x1, z0, z1, '' if not cover else ' - but a triangle sits on it at %s' % (cover[:3],)))
    if not ops and len(levels) > 1:
        print('WARN no level_openings row: nothing in this file declares where its floor is open, so the gate cannot say')
        print('WARN whether the mesh and the shell agree at any level above the ground. House 5 is in this state.')

    # EVERY DECLARED FAMILY MUST HAVE RUN AT LEAST ONE CHECK. A family that runs zero times reads green in a
    # summary that only counts failures, which is the failure mode this rule exists to kill.
    for fam, _k, _kind in FAMILIES:
        declared = len(d.get(fam, []) or [])
        ran = g.families.get(fam, [0, 0])[0]
        if declared and ran == 0:
            g.check('coverage', False, 'family %s declares %d rows but the recast produced 0 checks: an empty result is not a result' % (fam, declared))
        elif not declared:
            print('WARN %-26s no rows declared in this file, so this family is not exercised here' % fam)

    print('--- families ---')
    for fam in sorted(g.families):
        c, f = g.families[fam]
        print('  %-26s checks %4d failures %d' % (fam, c, f))
    verdict = 'FAIL' if g.fails else ('OUT OF SCOPE' if out_of_scope else 'PASS')
    print('GATE RESULT %s: checks %d, failures %d, primitives %d, triangles %d'
          % (verdict, g.checks, g.fails, len(prims), len(tris)))
    if g.fails:
        return 1
    return 2 if out_of_scope else 0


if __name__ == '__main__':
    sys.exit(main())
