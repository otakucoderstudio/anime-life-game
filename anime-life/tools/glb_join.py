"""Join two versions of an artist's glb on geometry, not on record order.

Record indices are not stable across her files: a compacted re-ship drops unreferenced records and renumbers the rest, so
any check that compares vertex N in one file with vertex N in another silently compares the wrong things. This joins on
(position, normal) instead, quantised to 1e-5 m and 1e-3 of the normal, and then compares what sits at each match.

    python3 tools/glb_join.py OLD.glb NEW.glb [--quiet]

Prints, in this order:
  records on each side, and how many of them the triangles actually reference
  matched, and unmatched on each side
  how many matched vertices changed RGB, and how many changed alpha
  every alpha mover on its own line, because alpha is where AO=1.0 lands

Exit code 0 when every old vertex found a counterpart, 1 otherwise, so it can gate a re-ship.
"""
import json
import struct
import sys
from collections import defaultdict

POS_Q = 100000.0     # 1e-5 m
NRM_Q = 1000.0       # 1e-3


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
        norm = ct in (5121, 5123)
        out = []
        for k in range(a['count']):
            v = struct.unpack_from('<' + fmt * comp, bin0, off + k * stride)
            if norm:
                d = 255.0 if ct == 5121 else 65535.0
                v = tuple(x / d for x in v)
            out.append(v)
        return out

    # Five primitives share one POSITION accessor in her files, so the vertex table is keyed by accessor and loaded
    # once; walking primitives and appending would count the same records five times.
    tables = {}
    used = set()
    order = []
    for m in j['meshes']:
        for pr in m['primitives']:
            A = pr['attributes']
            pi = A['POSITION']
            if pi not in tables:
                P = acc(pi)
                N = acc(A['NORMAL']) if 'NORMAL' in A else [(0.0, 0.0, 0.0)] * len(P)
                C = acc(A['COLOR_0']) if 'COLOR_0' in A else [(1.0, 1.0, 1.0, 1.0)] * len(P)
                tables[pi] = (P, N, C)
                order.append(pi)
            if 'indices' in pr:
                for t in acc(pr['indices']):
                    used.add((pi, int(t[0])))
    pos, nrm, col = [], [], []
    for pi in order:
        P, N, C = tables[pi]
        pos += P
        nrm += N
        col += C
    return pos, nrm, col, used


def key_of(p, n):
    return (round(p[0] * POS_Q), round(p[1] * POS_Q), round(p[2] * POS_Q),
            round(n[0] * NRM_Q), round(n[1] * NRM_Q), round(n[2] * NRM_Q))


def group(path):
    pos, nrm, col, used = load(path)
    g = defaultdict(list)
    for i in range(len(pos)):
        g[key_of(pos[i], nrm[i])].append((i, col[i]))
    return g, len(pos), len(used)


def main():
    if len(sys.argv) < 3:
        print(__doc__)
        return 2
    old, new = sys.argv[1], sys.argv[2]
    quiet = '--quiet' in sys.argv
    ga, na, ua = group(old)
    gb, nb, ub = group(new)
    print('old %s: %d records, %d referenced' % (old.split('/')[-1], na, ua))
    print('new %s: %d records, %d referenced' % (new.split('/')[-1], nb, ub))
    matched = 0
    unmatched_old = 0
    rgb_moved = 0
    alpha_moved = []
    rgb_examples = []
    for k, rows in ga.items():
        cand = gb.get(k, [])
        if not cand:
            unmatched_old += len(rows)
            continue
        # same geometry can appear more than once (her unreferenced records), so pair them off in order
        for i, (idx, c) in enumerate(rows):
            if i >= len(cand):
                unmatched_old += 1
                continue
            matched += 1
            c2 = cand[i][1]
            if any(abs(c[d] - c2[d]) > 0.002 for d in range(3)):
                rgb_moved += 1
                if len(rgb_examples) < 5:
                    rgb_examples.append((k, c, c2))
            if abs(c[3] - c2[3]) > 0.002:
                alpha_moved.append((k, c[3], c2[3]))
    matched_new = sum(min(len(ga.get(k, [])), len(v)) for k, v in gb.items())
    print('matched %d, unmatched on the old side %d, unmatched on the new side %d' % (matched, unmatched_old, nb - matched_new))
    print('rgb changed on %d matched vertices, alpha changed on %d' % (rgb_moved, len(alpha_moved)))
    if not quiet:
        for k, c, c2 in rgb_examples:
            print('  rgb  at (%.4f, %.4f, %.4f) n(%.2f, %.2f, %.2f): %s -> %s' % (
                k[0] / POS_Q, k[1] / POS_Q, k[2] / POS_Q, k[3] / NRM_Q, k[4] / NRM_Q, k[5] / NRM_Q,
                tuple(round(x, 3) for x in c[:3]), tuple(round(x, 3) for x in c2[:3])))
        for k, a1, a2 in alpha_moved[:40]:
            print('  alpha at (%.4f, %.4f, %.4f) n(%.2f, %.2f, %.2f): %.3f -> %.3f' % (
                k[0] / POS_Q, k[1] / POS_Q, k[2] / POS_Q, k[3] / NRM_Q, k[4] / NRM_Q, k[5] / NRM_Q, a1, a2))
        if len(alpha_moved) > 40:
            print('  ... and %d more alpha movers' % (len(alpha_moved) - 40))
    return 0 if unmatched_old == 0 else 1


if __name__ == '__main__':
    sys.exit(main())
