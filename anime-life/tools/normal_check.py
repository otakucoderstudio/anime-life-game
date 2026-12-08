"""Per-vertex normal check: is a stored normal rotated off its face, or reversed against it?

An absolute angle cannot tell those apart, and reversed is what most of them are, so each vertex is classified by the
signed dot between its stored normal and the geometric normal of the triangle it belongs to:

    reversed   dot < -0.5          the normal points through the face
    rotated    angle > 25 degrees and dot > 0   the normal leans off the face but stays on its side
    clean      everything else

    python3 tools/normal_check.py FILE.glb [FILE.glb ...]

Triangle ids are global across the file's primitives in file order, the same space the collider files use.
"""
import hashlib
import json
import math
import struct
import sys

ROT_DEG = 25.0
REV_DOT = -0.5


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

    pos, nrm, tris = [], [], []
    for m in j['meshes']:
        for pr in m['primitives']:
            P = acc(pr['attributes']['POSITION'])
            base = len(pos)
            pos += P
            if 'NORMAL' in pr['attributes']:
                nrm += acc(pr['attributes']['NORMAL'])
            else:
                nrm += [(0.0, 0.0, 0.0)] * len(P)
            idx = [t[0] for t in acc(pr['indices'])] if 'indices' in pr else list(range(len(P)))
            for k in range(0, len(idx) - 2, 3):
                tris.append((idx[k] + base, idx[k + 1] + base, idx[k + 2] + base))
    return pos, nrm, tris


def unit(v):
    L = math.sqrt(v[0] ** 2 + v[1] ** 2 + v[2] ** 2)
    return None if L == 0 else (v[0] / L, v[1] / L, v[2] / L)


def main():
    for path in sys.argv[1:]:
        h = hashlib.sha256(open(path, 'rb').read()).hexdigest()
        pos, nrm, tris = load(path)
        rev_v, rot_v, clean_v = 0, 0, 0
        rev_t, rot_t = [], []
        worst = 0.0
        for ti, t in enumerate(tris):
            a, b, c = pos[t[0]], pos[t[1]], pos[t[2]]
            u = (b[0] - a[0], b[1] - a[1], b[2] - a[2])
            v = (c[0] - a[0], c[1] - a[1], c[2] - a[2])
            g = unit((u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0]))
            if g is None:
                continue
            tri_rev = tri_rot = False
            for vi in t:
                n = unit(nrm[vi])
                if n is None:
                    continue
                d = max(-1.0, min(1.0, n[0] * g[0] + n[1] * g[1] + n[2] * g[2]))
                ang = math.degrees(math.acos(d))
                if d < REV_DOT:
                    rev_v += 1; tri_rev = True
                elif ang > ROT_DEG and d > 0:
                    rot_v += 1; tri_rot = True
                    worst = max(worst, ang)
                else:
                    clean_v += 1
            if tri_rev:
                rev_t.append(ti)
            elif tri_rot:
                rot_t.append(ti)
        print('%s  sha256 %s  %d triangles, %d vertices' % (path.split('/')[-1], h, len(tris), len(pos)))
        print('  vertices: %d reversed (dot < %.1f), %d rotated (angle > %.0f deg, dot > 0), %d clean, worst rotated angle %.2f deg' % (rev_v, REV_DOT, rot_v, ROT_DEG, clean_v, worst))
        print('  triangles carrying a reversed vertex: %d %s' % (len(rev_t), rev_t))
        print('  triangles carrying a rotated vertex:  %d %s' % (len(rot_t), rot_t))
        print('  triangles affected either way: %d' % len(set(rev_t) | set(rot_t)))


if __name__ == '__main__':
    main()
