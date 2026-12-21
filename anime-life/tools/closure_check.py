"""Closure check: for every walk surface, is there a closed solid beneath it?

OWNERSHIP AND CLOSURE ARE DIFFERENT QUESTIONS. An earlier version of this file counted a face only when the triangles
on that plane belonged to the bound being censused, so a face lying on the same plane but owned by a neighbouring solid
read as missing: walk2_t7 in H1 came back open when triangles 1122 and 1123, owned by the block behind it, close the
whole back of the last tread. The question is whether the plane is closed, not who owns the face on it, so the census
tests the plane against every triangle in the mesh and asks whether they cover the face rectangle.

A walk row describes a surface. Nothing in the spec asserts that the solid under that surface is closed, and that is the
gap the landing support box fell through: its top is named by walk1, its near wall at z -0.3 was never modelled, and no
check we own looks at whether the block under a named surface has six faces.

For each tread, landing and arrival row: take the geometry under the row's footprint, bound it, and census the six faces
of that bound. A face counts only when triangles lie on the plane AND their normals point out of the bound.

    python3 tools/closure_check.py SPEC.json MESH.glb [SPEC.json MESH.glb ...]

This is a check, not a blocker. A tread block sits on the flight and its underside is open by design; what matters is
that the report says which face is missing and how big the gap is, per row, so the author can answer for each one.
"""
import hashlib
import json
import math
import struct
import sys

TOL = 0.02
DEPTH = {'tread': 0.32, 'landing': 1.70, 'arrival': 0.40}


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


def _in_tri(px, py, tri2):
    (ax, ay), (bx, by), (cx, cy) = tri2
    d1 = (px - bx) * (ay - by) - (ax - bx) * (py - by)
    d2 = (px - cx) * (by - cy) - (bx - cx) * (py - cy)
    d3 = (px - ax) * (cy - ay) - (cx - ax) * (py - ay)
    neg = d1 < 0 or d2 < 0 or d3 < 0
    pos = d1 > 0 or d2 > 0 or d3 > 0
    return not (neg and pos)


def faces(tris, lo, hi, alltris):
    """Is each of the six planes closed? Any triangle in the mesh may close it, whatever solid owns it."""
    out = {}
    for axis in range(3):
        o1, o2 = [a for a in range(3) if a != axis]
        for side, plane in (('lo', lo[axis]), ('hi', hi[axis])):
            sign = 1.0 if side == 'hi' else -1.0
            sel = [t for t in alltris
                   if all(abs(p[axis] - plane) < TOL for p in t['v']) and t['n'][axis] * sign > 0.5]
            covered = 0
            total = 0
            for i in range(1, 8):
                for k in range(1, 8):
                    px = lo[o1] + (hi[o1] - lo[o1]) * i / 8.0
                    py = lo[o2] + (hi[o2] - lo[o2]) * k / 8.0
                    total += 1
                    for t in sel:
                        tri2 = [(p[o1], p[o2]) for p in t['v']]
                        if _in_tri(px, py, tri2):
                            covered += 1
                            break
            out['xyz'[axis] + ('min' if side == 'lo' else 'max')] = (covered, total, plane)
    return out


def run(spec_path, mesh_path):
    spec = json.load(open(spec_path))
    spec = spec[list(spec.keys())[0]]
    tris = load_glb(mesh_path)
    sha = hashlib.sha256(open(mesh_path, 'rb').read()).hexdigest()
    print('%s  sha256 %s  %d triangles' % (mesh_path.split('/')[-1], sha[:8], len(tris)))
    # THE ROWS ARE NOT ALWAYS CALLED walk_surfaces. H1's spec carries her authored tread_table - fifteen rectangles with
    # y, x range and z range - and no walk_surfaces key at all, so this check used to iterate nothing and print
    # "0 walk rows OPEN", which reads as closed and is the same defect as a patch that proves a patch. Rows are built
    # from tread_table when walk_surfaces is absent, the count is printed, and a run with no rows at all exits 2 so an
    # empty answer cannot be mistaken for a clean one.
    rows = spec.get('walk_surfaces') or []
    built = False
    if not rows and spec.get('tread_table'):
        for i, t in enumerate(spec['tread_table']):
            x0, x1 = float(t['x'][0]), float(t['x'][1])
            z0, z1 = float(t['z'][0]), float(t['z'][1])
            kind = t.get('what') if t.get('what') in DEPTH else 'tread'
            rows.append({'id': 'tread_table_%02d' % (i + 1), 'kind': kind,
                         'top': [(x0 + x1) / 2.0, float(t['y']), max(z0, z1)],
                         'bottom': [(x0 + x1) / 2.0, float(t['y']), min(z0, z1)],
                         'width': abs(x1 - x0)})
        built = True
    print('   rows %d%s' % (len(rows), '  (built from tread_table: this file declares no walk_surfaces)' if built else ''))
    if not rows:
        print('   NO ROWS - closure is UNPROVEN for this file, not closed')
        return 2
    bad = 0
    for w in rows:
        kind = w.get('kind')
        if kind not in DEPTH:
            continue
        top = w['top']
        width = w.get('width', 0.9)
        xs = [top[0] - width / 2.0, top[0] + width / 2.0]
        zs = sorted([w['bottom'][2], top[2]])
        ylo = top[1] - DEPTH[kind]
        inside = [t for t in tris
                  if t['bb'][0][0] >= xs[0] - TOL and t['bb'][1][0] <= xs[1] + TOL
                  and t['bb'][0][2] >= zs[0] - TOL and t['bb'][1][2] <= zs[1] + TOL
                  and t['bb'][0][1] >= ylo - TOL and t['bb'][1][1] <= top[1] + TOL]
        if not inside:
            print('   %-24s NO GEOMETRY under the surface (x %.2f..%.2f z %.2f..%.2f)' % (w['id'], xs[0], xs[1], zs[0], zs[1]))
            bad += 1
            continue
        lo = [min(t['bb'][0][i] for t in inside) for i in range(3)]
        hi = [max(t['bb'][1][i] for t in inside) for i in range(3)]
        f = faces(inside, lo, hi, tris)
        missing = [k for k, (cov, tot, _) in f.items() if cov < tot]
        levels = spec.get('levels_slab_top_y') or [0.0]
        below = [y for y in levels if y <= top[1] + TOL]
        level = max(below) if below else 0.0
        if hi[1] - lo[1] < 0.06 or len(inside) < 6:
            print('   NOT-A-SOLID %-20s %3d tris  bound x %.2f..%.2f y %.2f..%.2f z %.2f..%.2f  a flat patch, census does not apply'
                  % (w['id'], len(inside), lo[0], hi[0], lo[1], hi[1], lo[2], hi[2]))
            continue
        legit = set()
        if 'ymin' in missing and lo[1] <= level + 0.06:
            legit.add('ymin')
        real = [k for k in missing if k not in legit]
        if real:
            bad += 1
            tag = 'OPEN       '
        elif legit:
            tag = 'LEGITIMATE '
        else:
            tag = 'CLOSED     '
        note = (' (ymin sits on the floor at y %.2f)' % level) if legit else ''
        print('   %s %-24s %3d tris  bound x %.2f..%.2f y %.2f..%.2f z %.2f..%.2f  missing %s%s'
              % (tag, w['id'], len(inside), lo[0], hi[0], lo[1], hi[1], lo[2], hi[2], ','.join(missing) or '-', note))
        for k in real:
            axis = 'xyz'.index(k[0])
            o1, o2 = [a for a in range(3) if a != axis]
            print('        gap on %s: %s %.2f..%.2f, %s %.2f..%.2f'
                  % (k, 'xyz'[o1], lo[o1], hi[o1], 'xyz'[o2], lo[o2], hi[o2]))
    print('   %d walk rows OPEN' % bad)
    return bad


if __name__ == '__main__':
    a = sys.argv[1:]
    for i in range(0, len(a) - 1, 2):
        run(a[i], a[i + 1])
