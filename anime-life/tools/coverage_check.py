"""Coverage check: is every triangle in the mesh attributable to a named row in the spec?

Every other check we run validates the mesh against the spec, so geometry that the spec never names is invisible to all
of them. This walks the other way: take each triangle, try to attribute it to a named thing, and report what is left.

Named things, in the order they are tried:

    box:<id>    one of the spec's boxes rows (centre + size, an axis-aligned box)
    walk:<id>   a tread, landing or arrival row, as the solid that row stands for: the row's footprint and width, from
                the row's own top down to the level's floor
    level:<y>   a horizontal face on a levels_slab_top_y plane
    shell       a vertical face on the footprint boundary (extent_x / extent_z)

Anything else is unattributed and is printed with its bounds and the plane it lies on, clustered so that one solid
prints as one row.

    python3 tools/coverage_check.py SPEC.json MESH.glb [SPEC.json MESH.glb ...]

A row of output is one house: attributed counts by class, then the unattributed clusters. This is a check, not a
blocker: unattributed geometry goes on a list for the mesh's author.
"""
import hashlib
import json
import math
import struct
import sys

TOL = 0.012


def load_glb(path):
    b = open(path, 'rb').read()
    ln = struct.unpack('<I', b[12:16])[0]
    j = json.loads(b[20:20 + ln])
    bin0 = b[20 + ln + 8:]

    def acc(i):
        a = j['accessors'][i]
        bv = j['bufferViews'][a['bufferView']]
        off = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
        comp = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4}[a['type']]
        fmt = {5126: 'f', 5125: 'I', 5123: 'H', 5121: 'B'}[a['componentType']]
        size = {'f': 4, 'I': 4, 'H': 2, 'B': 1}[fmt]
        stride = bv.get('byteStride') or comp * size
        return [struct.unpack_from('<' + fmt * comp, bin0, off + k * stride) for k in range(a['count'])]

    tris, mats = [], [m.get('name') for m in j.get('materials', [])]
    base = 0
    for mesh in j['meshes']:
        for prim in mesh['primitives']:
            V = acc(prim['attributes']['POSITION'])
            I = [x[0] for x in acc(prim['indices'])] if 'indices' in prim else list(range(len(V)))
            mat = mats[prim['material']] if 'material' in prim else ''
            for t in range(len(I) // 3):
                vs = [V[I[3 * t]], V[I[3 * t + 1]], V[I[3 * t + 2]]]
                u = [vs[1][k] - vs[0][k] for k in range(3)]
                v = [vs[2][k] - vs[0][k] for k in range(3)]
                n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]
                L = math.sqrt(sum(q * q for q in n)) or 1.0
                tris.append(dict(id=base + t, mat=mat, v=vs, n=[q / L for q in n],
                                 bb=([min(p[k] for p in vs) for k in range(3)],
                                     [max(p[k] for p in vs) for k in range(3)])))
            base += len(I) // 3
    return tris


def boxes_of(spec):
    out = []
    for b in spec.get('boxes', []):
        c, s = b['center'], b['size']
        out.append((b['id'], [c[k] - s[k] / 2 for k in range(3)], [c[k] + s[k] / 2 for k in range(3)]))
    return out


def walks_of(spec):
    levels = spec.get('levels_slab_top_y') or [0.0]
    out = []
    for w in spec.get('walk_surfaces', []):
        if w.get('kind') not in ('tread', 'landing', 'arrival'):
            continue
        top = w['top']
        width = w.get('width', 0.9)
        zs = sorted([w['bottom'][2], top[2]])
        xs = [top[0] - width / 2.0, top[0] + width / 2.0]
        # the solid stands on the highest level at or below its top, never on a level above it
        below = [y for y in levels if y <= top[1] - 0.01]
        floor = max(below) if below else 0.0
        if w['kind'] == 'tread':
            floor = max(floor, top[1] - 0.32)
        lo = [xs[0], floor, zs[0]]
        hi = [xs[1], top[1] + TOL, zs[1]]
        out.append((w['id'], lo, hi))
    return out


def inside(bb, lo, hi, tol=TOL):
    return all(bb[0][k] >= lo[k] - tol and bb[1][k] <= hi[k] + tol for k in range(3))


def classify(tri, boxes, walks, levels, ext):
    bb = tri['bb']
    for bid, lo, hi in boxes:
        if inside(bb, lo, hi):
            return 'box:' + bid
    for wid, lo, hi in walks:
        if inside(bb, lo, hi):
            return 'walk:' + wid
    for y in levels:
        if abs(tri['n'][1]) > 0.9 and abs(bb[0][1] - y) < 0.03 and abs(bb[1][1] - y) < 0.03:
            return 'level:%.2f' % y
    if ext:
        for k, (a, b) in ((0, ext['x']), (2, ext['z'])):
            for plane in (a, b):
                if all(abs(p[k] - plane) < 0.03 for p in tri['v']):
                    return 'shell'
    return None


def solids(tris, gap=0.02):
    """Union-find over touching bounding boxes, so one object prints as one row whatever planes it is made of."""
    n = len(tris)
    par = list(range(n))

    def find(a):
        while par[a] != a:
            par[a] = par[par[a]]
            a = par[a]
        return a

    def join(a, b):
        ra, rb = find(a), find(b)
        if ra != rb:
            par[rb] = ra

    for i in range(n):
        bi = tris[i]['bb']
        for j in range(i + 1, n):
            bj = tris[j]['bb']
            if all(bi[0][k] - gap <= bj[1][k] and bj[0][k] - gap <= bi[1][k] for k in range(3)):
                join(i, j)
    groups = {}
    for i in range(n):
        groups.setdefault(find(i), []).append(tris[i])
    return sorted(groups.values(), key=lambda g: -len(g))


def run(spec_path, mesh_path):
    spec = json.load(open(spec_path))
    key = list(spec.keys())[0]
    spec = spec[key]
    tris = load_glb(mesh_path)
    sha = hashlib.sha256(open(mesh_path, 'rb').read()).hexdigest()
    boxes, walks = boxes_of(spec), walks_of(spec)
    levels = spec.get('levels_slab_top_y') or []
    ext = {'x': spec['extent_x'], 'z': spec['extent_z']} if 'extent_x' in spec else None
    counts, left = {}, []
    for t in tris:
        c = classify(t, boxes, walks, levels, ext)
        if c is None:
            left.append(t)
        else:
            counts[c.split(':')[0]] = counts.get(c.split(':')[0], 0) + 1
    print('%s  sha256 %s  %d triangles: box %d, walk %d, level %d, shell %d, UNATTRIBUTED %d'
          % (mesh_path.split('/')[-1], sha[:8], len(tris), counts.get('box', 0), counts.get('walk', 0),
             counts.get('level', 0), counts.get('shell', 0), len(left)))
    sol = solids(left)
    print('   %d unattributed solids; the largest %d:' % (len(sol), min(12, len(sol))))
    for g in sol[:12]:
        lo = [min(t['bb'][0][i] for t in g) for i in range(3)]
        hi = [max(t['bb'][1][i] for t in g) for i in range(3)]
        print('   UNATTRIBUTED %3d tris  x %.2f..%.2f  y %.2f..%.2f  z %.2f..%.2f  size %.2f x %.2f x %.2f  mats %s'
              % (len(g), lo[0], hi[0], lo[1], hi[1], lo[2], hi[2], hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2],
                 ','.join(sorted({t['mat'].split('_')[-1] for t in g}))))
    return len(left)


if __name__ == '__main__':
    a = sys.argv[1:]
    for i in range(0, len(a) - 1, 2):
        run(a[i], a[i + 1])
