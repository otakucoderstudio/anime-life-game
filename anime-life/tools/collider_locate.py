"""For each tread probe whose named triangle fails, find which triangles in the mesh actually sit under the probe at
the probe's expected height. Answers 'is the id wrong, or is the geometry wrong?' without guessing.

    python3 tools/collider_locate.py --glb=MESH.glb --json=COLLIDER.json
"""
import json
import struct
import sys

sys.path.insert(0, __file__.rsplit('/', 2)[0] + '/tools')
from collider_check import load, normal_of, height_at


def main():
    glb = jf = None
    for a in sys.argv[1:]:
        if a.startswith('--glb='): glb = a[6:]
        elif a.startswith('--json='): jf = a[7:]
    doc = json.load(open(jf))
    d = doc[list(doc.keys())[0]]
    P, tris = load(glb)
    # bucket triangles by rounded centroid so the scan is cheap
    for pr in d.get('tread_probes', []):
        x, z, y = float(pr['x']), float(pr['z']), float(pr['expect'])
        named = int(pr['triangle'])
        n = normal_of(P, tris[named])
        if n[1] > 0.9:
            continue  # this probe already passes the facing check
        hits = []
        for i, t in enumerate(tris):
            nn = normal_of(P, t)
            if nn[1] < 0.9:
                continue
            inside, h = height_at(P, t, x, z)
            if inside and h is not None and abs(h - y) <= 0.002:
                hits.append((i, h))
        print('%s: probe (%.4f, %.4f) expect y %.4f; named tri %d is a face with normal (%.2f, %.2f, %.2f) at y %.4f; '
              'triangles actually under the probe at that height: %s' % (
                  pr['row'], x, z, y, named, n[0], n[1], n[2], P[tris[named][0]][1],
                  ', '.join('%d (y %.4f, offset %+d)' % (i, h, i - named) for i, h in hits) or 'none'))


if __name__ == '__main__':
    main()
