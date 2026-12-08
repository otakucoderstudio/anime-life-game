"""Cross-slot coplanar overlap: triangles from two different material slots lying in the same plane, facing the same way,
and overlapping. That is the geometry that z-fights once the two slots are drawn in different colours, which is exactly
what a recolour exposes.

A pair counts when all of these hold:
  facing      the two normals agree to dot > 0.99
  coplanar    their plane offsets differ by less than COPLANAR_MM (default 0.5 mm)
  overlap     the overlap area exceeds AREA_FLOOR (default 1e-4 m2 = 1 cm2), so a shared edge or a sliver at a seam is
              not reported
  slots       the two triangles belong to different material slots; same-slot coplanar overlap is harmless and is never
              reported

    python3 tools/coplanar_overlap.py FILE.glb [FILE2.glb ...] [--mm=0.5] [--area=0.0001] [--top=8]

Prints per file: triangles, candidate pairs, pairs above the area floor, the slot pairs involved with their counts and
total area, and the largest offenders with their centroid so somebody can point at them in a frame.
"""
import json
import struct
import sys
from collections import defaultdict

NORMAL_DOT = 0.99
SLOT_NAMES = ['mineral', 'timber', 'metal', 'fabric', 'emissive']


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
        ct = a['componentType']
        fmt = {5126: 'f', 5125: 'I', 5123: 'H', 5121: 'B'}[ct]
        size = {'f': 4, 'I': 4, 'H': 2, 'B': 1}[fmt]
        stride = bv.get('byteStride') or comp * size
        return [struct.unpack_from('<' + fmt * comp, bin0, off + k * stride) for k in range(a['count'])]

    tris = []
    for m in j['meshes']:
        for pi, pr in enumerate(m['primitives']):
            A = pr['attributes']
            P = acc(A['POSITION'])
            idx = [t[0] for t in acc(pr['indices'])] if 'indices' in pr else list(range(len(P)))
            for k in range(0, len(idx) - 2, 3):
                tris.append((pi + 1, P[idx[k]], P[idx[k + 1]], P[idx[k + 2]]))
    return tris


def sub(a, b):
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


def dot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def norm(a):
    L = dot(a, a) ** 0.5
    return (a[0] / L, a[1] / L, a[2] / L) if L else (0.0, 0.0, 0.0)


def plane_basis(n):
    up = (0.0, 1.0, 0.0) if abs(n[1]) < 0.9 else (1.0, 0.0, 0.0)
    u = norm(cross(n, up))
    v = norm(cross(n, u))
    return u, v


def clip_area(A2, B2):
    """Area of the intersection of two convex 2D polygons (both counter-clockwise or both clockwise)."""
    def clip(poly, a, b):
        out = []
        for i in range(len(poly)):
            p = poly[i]
            q = poly[(i + 1) % len(poly)]
            dp = (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])
            dq = (b[0] - a[0]) * (q[1] - a[1]) - (b[1] - a[1]) * (q[0] - a[0])
            if dp >= 0:
                out.append(p)
            if (dp >= 0) != (dq >= 0):
                t = dp / (dp - dq)
                out.append((p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t))
        return out
    poly = B2
    for i in range(len(A2)):
        poly = clip(poly, A2[i], A2[(i + 1) % len(A2)])
        if not poly:
            return 0.0
    s = 0.0
    for i in range(len(poly)):
        x1, y1 = poly[i]
        x2, y2 = poly[(i + 1) % len(poly)]
        s += x1 * y2 - x2 * y1
    return abs(s) * 0.5


def analyse(path, mm, area_floor, top):
    tris = load(path)
    prepared = []
    for slot, a, b, c in tris:
        n = norm(cross(sub(b, a), sub(c, a)))
        if n == (0.0, 0.0, 0.0):
            continue
        d = dot(n, a)
        u, v = plane_basis(n)
        poly = [(dot(a, u), dot(a, v)), (dot(b, u), dot(b, v)), (dot(c, u), dot(c, v))]
        prepared.append((slot, n, d, poly, ((a[0] + b[0] + c[0]) / 3.0, (a[1] + b[1] + c[1]) / 3.0, (a[2] + b[2] + c[2]) / 3.0)))
    tol = mm / 1000.0
    buckets = defaultdict(list)
    for i, (slot, n, d, poly, cen) in enumerate(prepared):
        # bucket on the normal only; the plane offset is tested per pair
        key = (round(n[0], 2), round(n[1], 2), round(n[2], 2))
        buckets[key].append(i)
    pairs = 0
    above = []
    slot_pairs = defaultdict(lambda: [0, 0.0])
    for key, ids in buckets.items():
        for x in range(len(ids)):
            for y in range(x + 1, len(ids)):
                i, k = ids[x], ids[y]
                si, ni, di, pi, ci = prepared[i]
                sk, nk, dk, pk, ck = prepared[k]
                if si == sk:
                    continue
                if dot(ni, nk) <= NORMAL_DOT:
                    continue
                if abs(di - dk) > tol:
                    continue
                pairs += 1
                a2 = clip_area(pi, pk)
                if a2 <= area_floor:
                    continue
                above.append((a2, si, sk, ci, ck, abs(di - dk)))
                key2 = tuple(sorted((si, sk)))
                slot_pairs[key2][0] += 1
                slot_pairs[key2][1] += a2
    name = path.split('/')[-1]
    print('== %s: %d triangles, %d cross-slot coplanar candidate pairs, %d above %.4f m2' % (name, len(prepared), pairs, len(above), area_floor))
    total = sum(x[0] for x in above)
    print('   total overlapping area %.6f m2 across %d pairs' % (total, len(above)))
    for (s1, s2), (n, a2) in sorted(slot_pairs.items(), key=lambda kv: -kv[1][1]):
        n1 = SLOT_NAMES[s1 - 1] if s1 <= len(SLOT_NAMES) else str(s1)
        n2 = SLOT_NAMES[s2 - 1] if s2 <= len(SLOT_NAMES) else str(s2)
        print('   slot pair %s / %s: %d pairs, %.6f m2' % (n1, n2, n, a2))
    above.sort(key=lambda x: -x[0])
    for a2, si, sk, ci, ck, dd in above[:top]:
        n1 = SLOT_NAMES[si - 1] if si <= len(SLOT_NAMES) else str(si)
        n2 = SLOT_NAMES[sk - 1] if sk <= len(SLOT_NAMES) else str(sk)
        print('   %.6f m2  %s at (%.3f, %.3f, %.3f) against %s at (%.3f, %.3f, %.3f), planes %.3f mm apart' % (
            a2, n1, ci[0], ci[1], ci[2], n2, ck[0], ck[1], ck[2], dd * 1000.0))
    return len(above), total


def main():
    args = [a for a in sys.argv[1:] if not a.startswith('--')]
    mm = 0.5
    area_floor = 1e-4
    top = 8
    for a in sys.argv[1:]:
        if a.startswith('--mm='): mm = float(a[5:])
        elif a.startswith('--area='): area_floor = float(a[7:])
        elif a.startswith('--top='): top = int(a[6:])
    if not args:
        print(__doc__)
        return 2
    for p in args:
        analyse(p, mm, area_floor, top)
    return 0


if __name__ == '__main__':
    sys.exit(main())
