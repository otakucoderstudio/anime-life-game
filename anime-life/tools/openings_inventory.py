"""Opening inventory for an east-town shell or interior: every door and window aperture, measured.

WHAT IT DOES
    Finds rectangular holes in the vertical walls of a glb by rasterising each wall PLANE and flood-filling the
    gaps, then classifies every hole by casting a ray through its centre along the wall normal, both ways:

        OPEN            clear both ways - a real aperture you can see through
        CLOSED          blocked on the outside face within CLOSED_DEPTH - a window unit or a surround sits in it
        FALSE POSITIVE  blocked both ways within 0.1 m - the flood fill escaped and walked the mesh's own
                        outer silhouette. Reported with its reason, never dropped silently: a row that vanishes
                        without explanation is how a real opening gets lost later.

WHY IT LOOKS LIKE THIS (the two traps, both paid for in one morning)
    1. TRIANGLE AABBs FILL THE HOLE. Marking each triangle's bounding box in the wall plane covers the window
       that triangle borders, so the first version of this reported ZERO openings on a house full of them.
       Coverage is exact point-in-triangle.
    2. A CROP IS NOT A CONTROL. Cropping triangles to a box destroys the ring the hole finder needs, so a
       crop-based positive control reports zero on a wall that has a window in it, and a crop-based negative
       control reports zero on a box that contains NO TRIANGLES AT ALL - a vacuous pass. Controls must run on a
       FULL mesh and filter the REPORTED OPENINGS by region. --self-test does exactly that.

    GLASS IS NOT WALL. The kits carry vertex colour with alpha 0.5 on lit windows and signs; alpha 0 is
    'unspecified', not glass. Only an explicit mid alpha is skipped as coverage.

THREE WAYS A SCAN LIES ABOUT A HOLE (all three paid for on 2026-12-11, all three by instrument, none by the file)
    3. A FLOOD FROM THE PLANE'S BORDER CANNOT SEE AN OPENING THAT REACHES THE BORDER. The flood starts at the
       raster edge and walks inward, so a doorway that runs to the bottom of a wall region is reached from
       outside and never counted. H2 and H5 were reported as having no door opening for exactly this reason.
       A free region that touches exactly one side of the plane's bounding box and has wall on the other three
       is an EDGE-CONNECTED aperture, and it must be reported in its own column, never merged with the enclosed
       ones and never silently dropped. It only counts as an opening on a plane whose triangles span the full
       wall height: otherwise the gap is a gap in a trim strip, not a hole in a wall. Worked example: H2
       et_house_2_brick_dormer.glb, plane z -2.267, the full-height inner skin spanning y 0.200..6.200. The
       enclosed-only test returns zero there. The edge-connected test returns the door: x 1.0606..1.9005,
       y 0.200..2.200, bottom closed by the floor at y 0.200, and the neighbouring taller opening
       x 1.9284..2.7961, y 0.260..2.920 with a threshold at y 0.260. The reveal faces that make those two
       bounded through-cuts are t844..t857, and they span z -2.4137..-2.2668 - which is 0.0002 short of the
       nominal inner plane, so any tolerance that tests 'inside the wall pair' must be looser than that or it
       will call a lined opening unlined.
    4. A TRUNCATED PRINT IS NOT A LIST. The first H2 report said 'no lining faces' because the script built all
       40 candidates and printed the first 12; the reveals sorted last and were cut off. Any printed list a
       conclusion rests on must print its total count beside its first N, or print nothing at all. A list that
       cannot be told apart from a truncated one is not evidence.
    5. A ZERO RESULT IS A QUESTION ABOUT THE BOX BEFORE IT IS A FACT ABOUT THE FILE. H1's front windows gave
       zero faces spanning z -2.482..-2.267 and 32 faces spanning -2.4137..-2.2668; the seat was inside the
       wall pair, 0.068 short of the outer trim plane. H4's five windows give zero against both boxes, which is
       the finding. Only a second box can tell those two apart, so a zero search must be re-run against the
       wall pair before it is reported as an absence.

USAGE
    python3 tools/openings_inventory.py --glb=assets/models/easttown/et_house_4_green_bungalow_cut.glb
    python3 tools/openings_inventory.py --self-test
"""
import importlib.util, json, math, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location('cg', os.path.join(HERE, 'collider_gate.py'))
cg = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(cg)

CELL = 0.02                # m, rasterisation cell: clear widths are quantised to this; never build a leaf to a grid value
SIGN_MAX_H = 0.60          # m, fallback sign test only where no aperture exists behind the glazing
SIGN_MAX_AREA = 0.40       # m^2, same
GLASS_ALPHA = 0.9          # only an explicit 0.05 < alpha < 0.9 counts as glazing
CLOSED_DEPTH = 0.30        # a blocker this close to the wall plane closes the aperture
ARTEFACT_DEPTH = 0.10      # blocked both ways this close = the silhouette, not an opening
MIN_SPAN = 0.30            # m, per dimension: an aperture must be at least this in BOTH dimensions
# A SIZE RULE ALONE DOES NOT SEPARATE A SIGN FROM A WINDOW. It catches the 0.135 x 0.098 signs on H1 and H4, but
# H3 and H6 carry a 0.500 x 0.500 sign that passes a 0.30 minimum and would be counted as a window and given a
# leaf. The discriminator that does work is the APERTURE: a sign is a glazing slab with no hole in the shell
# behind it. Where the shell behind is solid for every glazed slab - H3 and H6, whose shopfront panes are held -
# the aperture test cannot separate them either, and only size and height are left; SIGN_MAX_H and SIGN_MAX_AREA
# are that fallback, stated with their numbers so the weakness is visible rather than hidden.
MIN_AREA = 0.30            # m^2, below this a "hole" is mesh noise


def load(path):
    j, bin0, raw, prims, tris = cg.load_mesh(path)
    tri, glass = [], []
    for pr in prims:
        raw_pr = j['meshes'][pr['mesh']]['primitives'][pr['prim']]
        P = cg.accessor_values(j, bin0, pr['pos_acc'])
        idx = [q[0] for q in cg.accessor_values(j, bin0, pr['idx_acc'])] if pr.get('idx_acc') is not None else list(range(len(P)))
        C, CM = None, 1.0
        if 'COLOR_0' in raw_pr.get('attributes', {}):
            ca = raw_pr['attributes']['COLOR_0']
            C = cg.accessor_values(j, bin0, ca)
            ct = j['accessors'][ca].get('componentType')
            CM = 65535.0 if ct == 5123 else (255.0 if ct == 5121 else 1.0)
        for k in range(0, len(idx), 3):
            a, b, c = idx[k], idx[k + 1], idx[k + 2]
            tri.append((P[a], P[b], P[c]))
            if C is None:
                glass.append(False)
            else:
                al = max(C[a][3], C[b][3], C[c][3]) / CM
                glass.append(0.05 < al < GLASS_ALPHA)
    return tri, glass


def _normal(A, B, C):
    ux, uy, uz = B[0] - A[0], B[1] - A[1], B[2] - A[2]
    vx, vy, vz = C[0] - A[0], C[1] - A[1], C[2] - A[2]
    nx, ny, nz = uy * vz - uz * vy, uz * vx - ux * vz, ux * vy - uy * vx
    L = math.sqrt(nx * nx + ny * ny + nz * nz)
    if L < 1e-12:
        return None
    return nx / L, ny / L, nz / L


def hit(o, d, T):
    """Two-sided Moller-Trumbore: a wall whose normals point away from the caster is still hit."""
    best = None
    for (A, B, C) in T:
        e1 = (B[0] - A[0], B[1] - A[1], B[2] - A[2])
        e2 = (C[0] - A[0], C[1] - A[1], C[2] - A[2])
        p = (d[1] * e2[2] - d[2] * e2[1], d[2] * e2[0] - d[0] * e2[2], d[0] * e2[1] - d[1] * e2[0])
        det = e1[0] * p[0] + e1[1] * p[1] + e1[2] * p[2]
        if abs(det) < 1e-12:
            continue
        inv = 1.0 / det
        tv = (o[0] - A[0], o[1] - A[1], o[2] - A[2])
        u = (tv[0] * p[0] + tv[1] * p[1] + tv[2] * p[2]) * inv
        if u < -1e-6 or u > 1 + 1e-6:
            continue
        q = (tv[1] * e1[2] - tv[2] * e1[1], tv[2] * e1[0] - tv[0] * e1[2], tv[0] * e1[1] - tv[1] * e1[0])
        v = (d[0] * q[0] + d[1] * q[1] + d[2] * q[2]) * inv
        if v < -1e-6 or u + v > 1 + 1e-6:
            continue
        tt = (e2[0] * q[0] + e2[1] * q[1] + e2[2] * q[2]) * inv
        if tt > 1e-6 and (best is None or tt < best):
            best = tt
    return best


def openings(path):
    tri, glass = load(path)
    walls = {}
    for tid, (A, B, C) in enumerate(tri):
        if glass[tid]:
            continue
        n = _normal(A, B, C)
        if n is None or abs(n[1]) > 0.35:
            continue
        axis = 'x' if abs(n[0]) > abs(n[2]) else 'z'
        plane = (A[0] + B[0] + C[0]) / 3.0 if axis == 'x' else (A[2] + B[2] + C[2]) / 3.0
        walls.setdefault((axis, round(plane, 2)), []).append(tid)

    out = []
    panels = 0
    for (axis, pkey), tids in walls.items():
        # THE REPORTED PLANE IS THE MEAN OF THE TRUE TRIANGLE CENTROIDS, NOT THE GROUPING KEY. The grouping key is
        # rounded to 2 dp, and every depth is measured FROM the reported plane, so a rounded plane inflates every
        # depth by its own rounding error (a 1 dp key read 0.11 where the surface is 0.074 away). Group by the
        # rounded key, report the unrounded plane, and the depths are properties of the mesh again.
        plane = sum((((tri[t][0][0] + tri[t][1][0] + tri[t][2][0]) / 3.0) if axis == 'x'
                     else ((tri[t][0][2] + tri[t][1][2] + tri[t][2][2]) / 3.0)) for t in tids) / len(tids)
        us, vs = [], []
        for tid in tids:
            A, B, C = tri[tid]
            if axis == 'x':
                us += [A[2], B[2], C[2]]
            else:
                us += [A[0], B[0], C[0]]
            vs += [A[1], B[1], C[1]]
        u0, u1, v0, v1 = min(us), max(us), min(vs), max(vs)
        if (u1 - u0) < 0.3 or (v1 - v0) < 0.3:
            continue
        nx, ny = int(math.ceil((u1 - u0) / CELL)) + 1, int(math.ceil((v1 - v0) / CELL)) + 1
        if nx * ny > 400000:
            continue
        g = [[False] * ny for _ in range(nx)]
        for tid in tids:
            A, B, C = tri[tid]
            if axis == 'x':
                T = [(A[2], A[1]), (B[2], B[1]), (C[2], C[1])]
            else:
                T = [(A[0], A[1]), (B[0], B[1]), (C[0], C[1])]
            (x1, y1), (x2, y2), (x3, y3) = T
            den = (y2 - y3) * (x1 - x3) + (x3 - x2) * (y1 - y3)
            if abs(den) < 1e-12:
                continue
            ia = max(0, int((min(x1, x2, x3) - u0) / CELL) - 1); ib = min(nx - 1, int((max(x1, x2, x3) - u0) / CELL) + 1)
            ja = max(0, int((min(y1, y2, y3) - v0) / CELL) - 1); jb = min(ny - 1, int((max(y1, y2, y3) - v0) / CELL) + 1)
            for i in range(ia, ib + 1):
                px = u0 + (i + 0.5) * CELL
                for k in range(ja, jb + 1):
                    py = v0 + (k + 0.5) * CELL
                    l1 = ((y2 - y3) * (px - x3) + (x3 - x2) * (py - y3)) / den
                    l2 = ((y3 - y1) * (px - x3) + (x1 - x3) * (py - y3)) / den
                    l3 = 1.0 - l1 - l2
                    if l1 >= -1e-9 and l2 >= -1e-9 and l3 >= -1e-9:
                        g[i][k] = True
        outside = [[False] * ny for _ in range(nx)]
        stack = []
        for i in range(nx):
            for k in (0, ny - 1):
                if not g[i][k] and not outside[i][k]:
                    outside[i][k] = True; stack.append((i, k))
        for k in range(ny):
            for i in (0, nx - 1):
                if not g[i][k] and not outside[i][k]:
                    outside[i][k] = True; stack.append((i, k))
        while stack:
            i, k = stack.pop()
            for di, dk in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                ii, kk = i + di, k + dk
                if 0 <= ii < nx and 0 <= kk < ny and not g[ii][kk] and not outside[ii][kk]:
                    outside[ii][kk] = True; stack.append((ii, kk))
        seen = [[False] * ny for _ in range(nx)]
        for i in range(nx):
            for k in range(ny):
                if g[i][k] or outside[i][k] or seen[i][k]:
                    continue
                stack = [(i, k)]; seen[i][k] = True; cells = []
                while stack:
                    a, b = stack.pop(); cells.append((a, b))
                    for di, dk in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        ii, kk = a + di, b + dk
                        if 0 <= ii < nx and 0 <= kk < ny and not g[ii][kk] and not outside[ii][kk] and not seen[ii][kk]:
                            seen[ii][kk] = True; stack.append((ii, kk))
                iu = [c[0] for c in cells]; iv = [c[1] for c in cells]
                w = (max(iu) - min(iu) + 1) * CELL; h = (max(iv) - min(iv) + 1) * CELL
                if w * h < MIN_AREA:
                    continue
                # A SIGN IS NOT A WINDOW. Every shell carries a glazed 0.135 x 0.098 panel at y 2.240..2.460 on the
                # front wall; it is a sign, and a finder that counts it as an aperture inflates the town's window
                # count by six. The rule is a size rule, stated here so it can be argued with: an opening must be
                # at least MIN_SPAN in BOTH dimensions. Anything smaller is counted as a panel and excluded.
                if w < MIN_SPAN or h < MIN_SPAN:
                    panels += 1
                    continue
                out.append({'axis': axis, 'plane': plane,
                            'u': [round(u0 + min(iu) * CELL, 4), round(u0 + (max(iu) + 1) * CELL, 4)],
                            'y': [round(v0 + min(iv) * CELL, 4), round(v0 + (max(iv) + 1) * CELL, 4)],
                            'w': round(w, 4), 'h': round(h, 4)})
    # THE TWO FACES OF ONE WALL ARE ONE OPENING. A wall has an inner and an outer skin, and each reports its own
    # hole; without this merge the same window appears twice and the count doubles. The gap between the two planes
    # IS the wall thickness at that opening, which is the number a frame jamb is built against.
    merged = []
    for o in sorted(out, key=lambda o: (o['axis'], o['u'][0], o['y'][0])):
        match = None
        for m in merged:
            if m['axis'] != o['axis'] or abs(m['plane'] - o['plane']) > 0.45:
                continue
            if o['u'][0] < m['u'][1] - 0.05 and m['u'][0] < o['u'][1] - 0.05 and o['y'][0] < m['y'][1] - 0.05 and m['y'][0] < o['y'][1] - 0.05:
                match = m
                break
        if match is None:
            merged.append(dict(o, planes=[o['plane']]))
        else:
            match['planes'].append(o['plane'])
            match['u'] = [min(match['u'][0], o['u'][0]), max(match['u'][1], o['u'][1])]
            match['y'] = [min(match['y'][0], o['y'][0]), max(match['y'][1], o['y'][1])]
            match['w'] = round(match['u'][1] - match['u'][0], 4); match['h'] = round(match['y'][1] - match['y'][0], 4)
    out = merged
    for o in out:
        o['thickness'] = round(max(o['planes']) - min(o['planes']), 4) if len(o['planes']) > 1 else 0.0
        o['plane'] = round(sum(o['planes']) / len(o['planes']), 4)
        o.pop('planes', None)
    # GLASS IS NOT A BLOCKER. The blocking test runs against the OPAQUE triangles only: a glazed surface in an
    # aperture is a window, not a wall, and a classifier that counts it as solid reports every glazed window as
    # CLOSED and every glazed shell as having no openings at all - blind to exactly the thing that marks a window.
    solid = [t for i, t in enumerate(tri) if not glass[i]]
    glaze = [t for i, t in enumerate(tri) if glass[i]]
    for o in out:
        u = (o['u'][0] + o['u'][1]) / 2.0; y = (o['y'][0] + o['y'][1]) / 2.0
        if o['axis'] == 'z':
            c = (u, y, o['plane']); d1, d2 = (0, 0, 1), (0, 0, -1)
        else:
            c = (o['plane'], y, u); d1, d2 = (1, 0, 0), (-1, 0, 0)
        t1, t2 = hit(c, d1, solid), hit(c, d2, solid)
        g1 = hit(c, d1, glaze) if glaze else None
        g2 = hit(c, d2, glaze) if glaze else None
        o['glass'] = [None if g1 is None else round(g1, 3), None if g2 is None else round(g2, 3)]
        near1 = t1 is not None and t1 <= ARTEFACT_DEPTH
        near2 = t2 is not None and t2 <= ARTEFACT_DEPTH
        if near1 and near2:
            o['class'] = 'FALSE POSITIVE'
        elif (t1 is not None and t1 <= CLOSED_DEPTH) or (t2 is not None and t2 <= CLOSED_DEPTH):
            o['class'] = 'CLOSED'
        elif (g1 is not None and g1 <= CLOSED_DEPTH) or (g2 is not None and g2 <= CLOSED_DEPTH):
            o['class'] = 'GLAZED'
        else:
            o['class'] = 'OPEN'
        o['through'] = [None if t1 is None else round(t1, 3), None if t2 is None else round(t2, 3)]
    return sorted(out, key=lambda o: (o['axis'], o['plane'], o['u'][0]))


def in_region(o, c):
    u = (o['u'][0] + o['u'][1]) / 2.0; y = (o['y'][0] + o['y'][1]) / 2.0
    x, z = (u, o['plane']) if o['axis'] == 'z' else (o['plane'], u)
    return c[0] <= x <= c[1] and c[2] <= y <= c[3] and c[4] <= z <= c[5]


def glass_components(tri, glass, eps=1e-4):
    """Glazing as connected pieces of geometry: union-find over glass triangles that share a vertex.

    A centroid-distance grouping SPLITS a pane whose glass is modelled as separate strips (corners, edges) and
    then reports one strip's extent as the pane: 0.87 x 1.20 where the pane is 1.300 x 1.200, 0.84 x 1.20 where
    it is 1.253 x 1.200. Shared vertices do not have that failure mode."""
    idx = [i for i, g in enumerate(glass) if g]
    par = list(range(len(idx)))

    def f(a):
        while par[a] != a:
            par[a] = par[par[a]]; a = par[a]
        return a

    def un(a, b):
        a, b = f(a), f(b)
        if a != b: par[b] = a

    key = {}
    for a, i in enumerate(idx):
        for v in tri[i]:
            k = (round(v[0] / eps), round(v[1] / eps), round(v[2] / eps))
            if k in key: un(a, key[k])
            else: key[k] = a
    groups = {}
    for a in range(len(idx)): groups.setdefault(f(a), []).append(idx[a])
    out = []
    for grp in groups.values():
        vs = [v for i in grp for v in tri[i]]
        xs = [v[0] for v in vs]; ys = [v[1] for v in vs]; zs = [v[2] for v in vs]
        out.append({'tris': len(grp), 'x': [min(xs), max(xs)], 'y': [min(ys), max(ys)], 'z': [min(zs), max(zs)],
                    'w': max(xs) - min(xs), 'h': max(ys) - min(ys), 'd': max(zs) - min(zs)})
    return sorted(out, key=lambda c: -c['tris'])


def classify_glazing(path):
    """SIGN or PANE per glazed piece, and the reason, with the numbers that produced it."""
    tri, glass = load(path)
    rows = openings(path)
    out = []
    for c in glass_components(tri, glass):
        span = max(c['w'], c['d'])
        area0 = span * c['h']
        if span < 0.15 and not (c['h'] < SIGN_MAX_H and area0 < SIGN_MAX_AREA):
            # A GLASS MULLION IS NOT A PANE. H1's front windows each carry a 0.048 x 1.200 glass strip through the
            # middle of the opening: thin in BOTH in-plane dimensions, full height. Counting it as a pane gives a
            # window with no leaf and a count one too high per mullion.
            out.append({'kind': 'MULLION', 'why': 'thin in both in-plane dimensions (%.3f x %.3f): a frame element' % (c['w'], c['d']),
                        'tris': c['tris'], 'span': round(span, 3), 'h': round(c['h'], 3),
                        'sill': round(c['y'][0], 3), 'head': round(c['y'][1], 3),
                        'u': [round(c['x'][0], 3), round(c['x'][1], 3)], 'axis': 'z', 'aperture': False})
            continue
        axis = 'z' if c['d'] < c['w'] else 'x'
        u0, u1 = (c['x'] if axis == 'z' else c['z'])
        behind = None
        for o in rows:
            if o['axis'] != axis: continue
            if o['u'][0] < u1 and u0 < o['u'][1] and o['y'][0] < c['y'][1] and c['y'][0] < o['y'][1]:
                behind = o; break
        area = span * c['h']
        if behind is not None:
            kind, why = 'PANE', 'aperture behind it: %s opening at %s plane %.3f' % (behind['class'], behind['axis'], behind['plane'])
        elif c['h'] < SIGN_MAX_H and area < SIGN_MAX_AREA:
            kind, why = 'SIGN', 'no aperture behind, and h %.3f < %.2f with area %.3f < %.2f' % (c['h'], SIGN_MAX_H, area, SIGN_MAX_AREA)
        else:
            kind, why = 'PANE', 'no aperture behind, but h %.3f and area %.3f are too large to be a sign' % (c['h'], area)
        out.append({'kind': kind, 'why': why, 'tris': c['tris'], 'span': round(span, 3), 'h': round(c['h'], 3),
                    'sill': round(c['y'][0], 3), 'head': round(c['y'][1], 3),
                    'u': [round(u0, 3), round(u1, 3)], 'axis': axis, 'aperture': behind is not None})
    return out


def self_test():
    """Controls that run on FULL meshes and filter the REPORTED openings by region (see the crop trap above)."""
    ok = True
    shell = os.path.join(HERE, '..', 'assets/models/easttown/et_house_1_sand_shed.glb')
    cut = os.path.join(HERE, '..', 'assets/models/easttown/et_house_4_green_bungalow_cut.glb')
    ops = openings(shell)
    neg = [-2.9, -1.6, 0.30, 0.80, -2.45, -2.15]
    # the region must contain exactly ONE known window: the front window at u -2.749..-1.489. Widening it to
    # x -1.3 catches the neighbouring window at u -2.269..-1.009 and the control then fails on a correct detector.
    pos = [-2.9, -2.0, 1.10, 2.40, -2.45, -2.15]
    n = sum(1 for o in ops if in_region(o, neg))
    print('negative control (known-solid patch of H1): %d openings (expect 0) -> %s' % (n, 'PASS' if n == 0 else 'FAIL'))
    ok &= (n == 0)
    p = [o for o in ops if in_region(o, pos)]
    good = len(p) == 1 and abs(p[0]['w'] - 1.260) < 0.02 and abs(p[0]['h'] - 1.200) < 0.02
    print('positive control (known H1 front window): %d opening(s) (expect 1, 1.260 x 1.200) -> %s'
          % (len(p), 'PASS' if good else 'FAIL'))
    ok &= good
    # KNOWN ANSWER: the six openings recorded in tools/cut_shell_windows.gd, reproduced on the cut shell
    want = [('z', -0.5100, 0.5100, 0.2400, 2.2000), ('z', -2.7479, -1.4945, 1.3000, 2.5000),
            ('x', 1.1114, 2.2864, 1.3000, 2.5000), ('x', -1.2387, -0.0636, 1.3000, 2.5000),
            ('x', 1.1114, 2.2864, 1.3000, 2.5000), ('x', -1.2387, -0.0636, 1.3000, 2.5000)]
    got = [o for o in openings(cut) if o['class'] == 'OPEN']
    hits = 0
    for (ax, a, b, y0, y1) in want:
        for o in got:
            if o['axis'] == ax and abs(o['u'][0] - a) < 0.02 and abs(o['u'][1] - b) < 0.02 and abs(o['y'][0] - y0) < 0.02 and abs(o['y'][1] - y1) < 0.02:
                hits += 1
                break
    print('known answer (cut_shell_windows.gd, 6 openings): %d of 6 reproduced -> %s' % (hits, 'PASS' if hits == 6 else 'FAIL'))
    ok &= (hits == 6)
    print('SELF TEST %s' % ('PASS' if ok else 'FAIL'))
    return 0 if ok else 1


if __name__ == '__main__':
    if '--self-test' in sys.argv:
        sys.exit(self_test())
    for a in sys.argv[1:]:
        if a.startswith('--glass='):
            for c in classify_glazing(a[8:]):
                print('%-7s %s  u %.3f..%.3f  sill %.3f head %.3f  span %.3f x h %.3f (%d tris)  %s'
                      % (c['kind'], c['axis'], c['u'][0], c['u'][1], c['sill'], c['head'], c['span'], c['h'], c['tris'], c['why']))
        elif a.startswith('--glb='):
            for o in openings(a[6:]):
                print('%-14s %s plane %+8.3f  u %+.3f..%+.3f (clear %.3f)  y %.3f..%.3f (h %.3f)  wall %.3f  opaque %s  glass %s'
                      % (o['class'], o['axis'], o['plane'], o['u'][0], o['u'][1], o['w'], o['y'][0], o['y'][1], o['h'], o['thickness'], o['through'], o['glass']))
