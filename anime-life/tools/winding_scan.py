"""Winding scan: is each triangle wound the same way as the surface it belongs to?

Culling cannot answer this. A backwards face on the inside of a closed solid changes nothing you can see when it is
culled, so a cull pair passes on a mesh that carries the defect.

Two earlier methods do not work on a mesh made of many solids and are recorded here so nobody rebuilds them:

    ray parity from just off the face     counts "inside another solid" as "inward": a tread sitting on a slab is
                                          flagged, and on H1 v21 it reported 314 of 1330, which is noise
    winding number at just off the face   same failure: a point just above a box with a second box stacked on it is
                                          inside the second box, not inside the first

What does work is local and needs no solids: in a consistently wound surface, the two triangles that share an edge walk
that edge in OPPOSITE directions. So key every vertex by position, build the directed half-edges, and ask whether each
one's reverse exists.

    matched        the neighbour across this edge runs the other way: consistent
    duplicated     a second triangle runs this same edge the same way: one of the two is flipped
    boundary       nothing on the other side: an open edge, which a shell legitimately has

A triangle is reported when any of its edges is duplicated. That is the local signature of a flipped face, it does not
care how many solids share the mesh, and it is exact rather than sampled.

    python3 tools/winding_scan.py FILE.glb [FILE.glb ...]
    python3 tools/winding_scan.py --selftest     three controls: clean cube, one face reversed, two abutting boxes
"""
import hashlib
import json
import math
import struct
import sys

QUANT = 1e-4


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
                vs = [tuple(V[I[3 * t + k]]) for k in range(3)]
                tris.append(dict(id=base + t, mat=mat, v=vs, cen=[sum(p[k] for p in vs) / 3.0 for k in range(3)]))
            base += len(I) // 3
    return tris


def key(p):
    return (round(p[0] / QUANT), round(p[1] / QUANT), round(p[2] / QUANT))


def scan(tris, label):
    directed = {}
    for t in tris:
        ks = [key(p) for p in t['v']]
        if len(set(ks)) < 3:
            continue
        for i in range(3):
            directed.setdefault((ks[i], ks[(i + 1) % 3]), []).append(t['id'])
    dup, boundary, matched = {}, 0, 0
    for (a, b), ids in directed.items():
        if (b, a) in directed:
            matched += 1
        elif len(ids) > 1:
            for i in ids:
                dup.setdefault(i, set()).add((a, b))
        else:
            boundary += 1
    suspect = {i: e for i, e in dup.items() if len(e) >= 2}
    print('%s  %d triangles, %d edge pairs matched, %d open edges, %d suspects (2+ duplicated edges), %d seam only'
          % (label, len(tris), matched, boundary, len(suspect), len(dup) - len(suspect)))
    for tid in sorted(suspect)[:25]:
        t = next(x for x in tris if x['id'] == tid)
        print('   tri %4d %-24s centroid (%+.3f %+.3f %+.3f) duplicated edges %d'
              % (tid, t['mat'], t['cen'][0], t['cen'][1], t['cen'][2], len(suspect[tid])))
    return len(suspect)


def box(lo, hi, tag, flip_face=None, base=0):
    P = [(lo[0], lo[1], lo[2]), (hi[0], lo[1], lo[2]), (hi[0], hi[1], lo[2]), (lo[0], hi[1], lo[2]),
         (lo[0], lo[1], hi[2]), (hi[0], lo[1], hi[2]), (hi[0], hi[1], hi[2]), (lo[0], hi[1], hi[2])]
    F = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    out, k = [], base
    for fi, (a, b, c, d) in enumerate(F):
        for tri in ((a, b, c), (a, c, d)):
            if flip_face is not None and fi == flip_face:
                tri = (tri[0], tri[2], tri[1])
            vs = [P[tri[0]], P[tri[1]], P[tri[2]]]
            out.append(dict(id=k, mat=tag, v=vs, cen=[sum(p[m] for p in vs) / 3.0 for m in range(3)]))
            k += 1
    return out, k


if __name__ == '__main__':
    if '--selftest' in sys.argv:
        c1, _ = box((0, 0, 0), (1, 1, 1), 'cube')
        c2, _ = box((0, 0, 0), (1, 1, 1), 'cube-flip', flip_face=1)
        a, k = box((0, 0, 0), (1, 1, 1), 'lower')
        b, _ = box((0, 1, 0), (1, 2, 1), 'upper', base=k)
        n1 = scan(c1, 'control 1: clean cube (expect 0)')
        n2 = scan(c2, 'control 2: one face reversed (expect 2)')
        n3 = scan(a + b, 'control 3: two boxes abutting, both wound out (expect 0)')
        h, k2 = box((0, 0, 0), (2, 2, 2), 'host')
        bur, _ = box((0.5, 0.5, 0.5), (1.5, 1.5, 1.5), 'buried', base=k2)
        n4 = scan(h + bur, 'control 4: a box half buried in another, both wound out (expect 0)')
        print('SELFTEST %s' % ('PASS' if (n1 == 0 and n2 == 2 and n3 == 0 and n4 == 0) else 'FAIL'))
    for f in [x for x in sys.argv[1:] if x != '--selftest']:
        h = hashlib.sha256(open(f, 'rb').read()).hexdigest()
        scan(load(f), '%s  sha256 %s' % (f.split('/')[-1], h[:8]))
