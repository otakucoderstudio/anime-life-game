"""Whole-mesh winding scan: does each triangle's own face point out of the solid it belongs to?

Culling cannot answer this. A backwards face on the inside of a closed solid changes nothing you can see when it is
culled, so a cull pair passes on a mesh that carries the defect. This reaches those faces by parity instead:

    from a point just off the face, cast a ray along the face's own normal and count the mesh crossings.
    odd  -> the ray starts inside the material: the face points into the solid.  DEFECT
    even -> the ray starts outside: the face points out.                        clean

Shared-vertex neighbours are skipped so a ray does not immediately re-hit the triangle it started from, and the ray
starts 1e-4 m off the surface. Both directions are cast so the report can show whether the face has material behind it
at all (an open shell has neither).

    python3 tools/winding_scan.py FILE.glb [FILE.glb ...]     scan
    python3 tools/winding_scan.py --selftest                  controls: a clean cube and one face reversed
"""
import hashlib
import json
import math
import struct
import sys

EPS = 1e-4


def load(path):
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
                i = (I[3 * t], I[3 * t + 1], I[3 * t + 2])
                a, c, d = V[i[0]], V[i[1]], V[i[2]]
                u = [c[k] - a[k] for k in range(3)]
                v = [d[k] - a[k] for k in range(3)]
                n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]
                L = math.sqrt(sum(q * q for q in n)) or 1.0
                n = [q / L for q in n]
                tris.append(dict(id=base + t, mat=mat, v=(a, c, d), i=i, n=n,
                                 cen=[(a[k] + c[k] + d[k]) / 3.0 for k in range(3)]))
            base += len(I) // 3
    return tris


def hit(o, d, tri):
    """Moller-Trumbore, one-sided off; returns t or None."""
    a, b, c = tri['v']
    e1 = [b[k] - a[k] for k in range(3)]
    e2 = [c[k] - a[k] for k in range(3)]
    p = [d[1] * e2[2] - d[2] * e2[1], d[2] * e2[0] - d[0] * e2[2], d[0] * e2[1] - d[1] * e2[0]]
    det = sum(e1[k] * p[k] for k in range(3))
    if abs(det) < 1e-12:
        return None
    inv = 1.0 / det
    tv = [o[k] - a[k] for k in range(3)]
    u = sum(tv[k] * p[k] for k in range(3)) * inv
    if u < 0.0 or u > 1.0:
        return None
    q = [tv[1] * e1[2] - tv[2] * e1[1], tv[2] * e1[0] - tv[0] * e1[2], tv[0] * e1[1] - tv[1] * e1[0]]
    v = sum(d[k] * q[k] for k in range(3)) * inv
    if v < 0.0 or u + v > 1.0:
        return None
    t = sum(e2[k] * q[k] for k in range(3)) * inv
    return t if t > EPS else None


def cast(tris, tri, sign, skip_ids):
    o = [tri['cen'][k] + tri['n'][k] * EPS * sign for k in range(3)]
    d = [tri['n'][k] * sign for k in range(3)]
    n = 0
    for o2 in tris:
        if o2['id'] in skip_ids:
            continue
        if hit(o, d, o2) is not None:
            n += 1
    return n


def scan(tris, label):
    sha = label
    inward = []
    for tri in tris:
        skip = set()
        for o in tris:
            if o['i'][0] in tri['i'] or o['i'][1] in tri['i'] or o['i'][2] in tri['i']:
                skip.add(o['id'])
        out = cast(tris, tri, +1, skip)
        back = cast(tris, tri, -1, skip)
        if out % 2 == 1:
            inward.append((tri, out, back))
    print('%s  %d triangles, %d pointing into the solid' % (label, len(tris), len(inward)))
    for tri, out, back in inward[:40]:
        print('   tri %4d %-24s centroid (%+.3f %+.3f %+.3f) normal (%+.2f %+.2f %+.2f) out %d back %d'
              % (tri['id'], tri['mat'], tri['cen'][0], tri['cen'][1], tri['cen'][2],
                 tri['n'][0], tri['n'][1], tri['n'][2], out, back))
    if len(inward) > 40:
        print('   ... %d more' % (len(inward) - 40))
    return len(inward)


def cube(reverse_one=False):
    """Unit cube, all faces outward. With reverse_one, the +z face's winding is reversed."""
    P = [(-0.5, -0.5, -0.5), (0.5, -0.5, -0.5), (0.5, 0.5, -0.5), (-0.5, 0.5, -0.5),
         (-0.5, -0.5, 0.5), (0.5, -0.5, 0.5), (0.5, 0.5, 0.5), (-0.5, 0.5, 0.5)]
    F = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    tris, k = [], 0
    for fi, (a, b, c, d) in enumerate(F):
        quad = [(a, b, c), (a, c, d)]
        for t in quad:
            if reverse_one and fi == 1:
                t = (t[0], t[2], t[1])
            vs = [P[t[0]], P[t[1]], P[t[2]]]
            u = [vs[1][m] - vs[0][m] for m in range(3)]
            v = [vs[2][m] - vs[0][m] for m in range(3)]
            n = [u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]]
            L = math.sqrt(sum(q * q for q in n)) or 1.0
            tris.append(dict(id=k, mat='cube', v=tuple(vs), i=t, n=[q / L for q in n],
                             cen=[sum(vs[m][j] for m in range(3)) / 3.0 for j in range(3)]))
            k += 1
    return tris


if __name__ == '__main__':
    args = [a for a in sys.argv[1:] if a != '--selftest']
    if '--selftest' in sys.argv:
        n1 = scan(cube(), 'control 1: clean cube (expect 0)')
        n2 = scan(cube(True), 'control 2: cube with the +z face reversed (expect 2)')
        print('SELFTEST %s' % ('PASS' if (n1 == 0 and n2 == 2) else 'FAIL'))
    for f in args:
        h = hashlib.sha256(open(f, 'rb').read()).hexdigest()
        scan(load(f), '%s  sha256 %s' % (f.split('/')[-1], h[:8]))
