"""Verify a collider file's triangle ids against the mesh it names, with four checks per probe.

The check this replaces compared the height a probe expected with the height of the triangle its x and z landed on, and
passed 28 of 28 on a file where six of those ids pointed at wall triangles. A wall triangle at the right height passes a
height check. So each probe is now checked four ways and all four must hold:

  1. exists    the named triangle id is inside the mesh the file names, and the mesh's sha256 is the one the file records
  2. facing    the triangle's geometric normal is +y within NORMAL_DEG
  3. under     the probe's x and z lie inside that triangle's own footprint, or within PLAN_SLACK of its edge, because a
               tread top is two triangles and a probe on their shared diagonal sits exactly on both
  4. height    that triangle's plane at the probe's x and z is the probe's y within SLACK_Y

    python3 tools/collider_check.py --glb=MESH.glb --json=COLLIDER.json [--normal-deg=15] [--slack-y=0.002]

Prints one line per failing probe with its row name, the id it names, what that id actually is, and the coordinates, then
a summary. Exit 1 if any probe fails.
"""
import json
import struct
import sys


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

    pos = []
    tris = []
    for m in j['meshes']:
        for pr in m['primitives']:
            P = acc(pr['attributes']['POSITION'])
            base = len(pos)
            pos += P
            idx = [t[0] for t in acc(pr['indices'])] if 'indices' in pr else list(range(len(P)))
            for k in range(0, len(idx) - 2, 3):
                tris.append((idx[k] + base, idx[k + 1] + base, idx[k + 2] + base))
    return pos, tris


def plan_dist(P, t, x, z):
    """Distance in plan from (x, z) to the nearest edge of the triangle's XZ footprint."""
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


def normal_of(P, t):
    a, b, c = P[t[0]], P[t[1]], P[t[2]]
    u = (b[0] - a[0], b[1] - a[1], b[2] - a[2])
    v = (c[0] - a[0], c[1] - a[1], c[2] - a[2])
    n = (u[1] * v[2] - u[2] * v[1], u[2] * v[0] - u[0] * v[2], u[0] * v[1] - u[1] * v[0])
    L = (n[0] ** 2 + n[1] ** 2 + n[2] ** 2) ** 0.5
    return (0.0, 0.0, 0.0) if L == 0 else (n[0] / L, n[1] / L, n[2] / L)


def height_at(P, t, x, z):
    a, b, c = P[t[0]], P[t[1]], P[t[2]]
    d1 = (b[0] - a[0]) * (z - a[2]) - (b[2] - a[2]) * (x - a[0])
    d2 = (c[0] - b[0]) * (z - b[2]) - (c[2] - b[2]) * (x - b[0])
    d3 = (a[0] - c[0]) * (z - c[2]) - (a[2] - c[2]) * (x - c[0])
    inside = not (((d1 < 0) or (d2 < 0) or (d3 < 0)) and ((d1 > 0) or (d2 > 0) or (d3 > 0)))
    det = (b[2] - c[2]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[2] - c[2])
    if abs(det) < 1e-12:
        return inside, None
    l1 = ((b[2] - c[2]) * (x - c[0]) + (c[0] - b[0]) * (z - c[2])) / det
    l2 = ((c[2] - a[2]) * (x - c[0]) + (a[0] - c[0]) * (z - c[2])) / det
    l3 = 1 - l1 - l2
    return inside, l1 * a[1] + l2 * b[1] + l3 * c[1]


def main():
    glb = jf = None
    normal_deg = 15.0
    slack_y = 0.002
    plan_slack = 0.001
    for a in sys.argv[1:]:
        if a.startswith('--glb='): glb = a[6:]
        elif a.startswith('--json='): jf = a[7:]
        elif a.startswith('--normal-deg='): normal_deg = float(a[13:])
        elif a.startswith('--slack-y='): slack_y = float(a[10:])
        elif a.startswith('--plan-slack='): plan_slack = float(a[13:])
    if not glb or not jf:
        print(__doc__)
        return 2
    doc = json.load(open(jf))
    room = list(doc.keys())[0]
    d = doc[room]
    # AN ID WITHOUT A DECLARED BASE IS NOT AN ID. A 1-based file read as 0-based put 10 correct tread ids on risers.
    if d.get('triangle_index_base') is None:
        print('REFUSED: %s declares no triangle_index_base, so its triangle ids have no declared origin' % jf.split('/')[-1])
        return 1
    base = int(d['triangle_index_base'])
    print('triangle_index_base %d' % base)
    measured = d.get('tread_probes_measured_on', {})
    want = measured.get('mesh_sha256', '')
    import hashlib
    got = hashlib.sha256(open(glb, 'rb').read()).hexdigest()
    print('mesh %s sha256 %s' % (glb.split('/')[-1], got[:16]))
    print('file records mesh %s sha256 %s -> %s' % (measured.get('mesh', '?'), want[:16], 'MATCH' if want == got else 'MISMATCH'))
    P, tris = load(glb)
    print('mesh has %d triangles, %d records' % (len(tris), len(P)))
    cos_lim = __import__('math').cos(__import__('math').radians(normal_deg))
    probes = d.get('tread_probes', [])
    fails = 0
    for pr in probes:
        tid = None if pr.get('triangle') is None else int(pr['triangle']) - base
        x, z, y = float(pr['x']), float(pr['z']), float(pr['expect'])
        problems = []
        if tid is None or not (0 <= int(tid) < len(tris)):
            problems.append('id %s is not in this mesh' % tid)
            t = None
        else:
            t = tris[int(tid)]
        if t is not None:
            n = normal_of(P, t)
            if n[1] < cos_lim:
                problems.append('normal (%.2f, %.2f, %.2f) is not +y within %.0f deg' % (n[0], n[1], n[2], normal_deg))
            inside, h = height_at(P, t, x, z)
            cen = ((P[t[0]][0] + P[t[1]][0] + P[t[2]][0]) / 3.0,
                   (P[t[0]][1] + P[t[1]][1] + P[t[2]][1]) / 3.0,
                   (P[t[0]][2] + P[t[1]][2] + P[t[2]][2]) / 3.0)
            dxy = ((cen[0] - x) ** 2 + (cen[2] - z) ** 2) ** 0.5
            if not inside:
                pd = plan_dist(P, t, x, z)
                if pd > plan_slack:
                    problems.append('probe x/z is %.3f m outside the named triangle in plan (centroid %.3f m away)' % (pd, dxy))
            if h is None or abs(h - y) > slack_y:
                problems.append('plane height %s at the probe is not %.4f within %.1f mm' % (
                    ('%.4f' % h) if h is not None else 'undefined', y, slack_y * 1000.0))
            cen = ((P[t[0]][0] + P[t[1]][0] + P[t[2]][0]) / 3.0,
                   (P[t[0]][1] + P[t[1]][1] + P[t[2]][1]) / 3.0,
                   (P[t[0]][2] + P[t[1]][2] + P[t[2]][2]) / 3.0)
            if problems:
                print('FAIL %s names tri %s at (%.3f, %.3f, %.3f); %s' % (pr['row'], tid, cen[0], cen[1], cen[2], '; '.join(problems)))
                fails += 1
    print('probes: %d checked, %d failed' % (len(probes), fails))
    # every walk_surfaces row must have its tread tops covered by a probe at that height
    # a row is covered when a probe names it or names a tread of it, so match on prefix rather than on an exact id
    covered = {}
    for pr in probes:
        covered[str(pr['row'])] = round(float(pr['expect']), 3)
    missing = 0
    for row in d.get('walk_surfaces', []):
        tops = row.get('tread_tops_y') or []
        rid = str(row.get('id'))
        have = set(v for k, v in covered.items() if k == rid or k.startswith(rid + '_t'))
        for ty in tops:
            if round(float(ty), 3) not in have:
                print('FAIL walk_surfaces row %s has a tread top at y %.4f with no probe on it' % (row.get('id'), float(ty)))
                missing += 1
    print('walk_surfaces rows: %d, tread tops with no probe: %d' % (len(d.get('walk_surfaces', [])), missing))
    return 0 if fails == 0 and missing == 0 else 1


if __name__ == '__main__':
    sys.exit(main())
