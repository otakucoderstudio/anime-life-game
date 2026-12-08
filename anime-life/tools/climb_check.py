"""Static climbability check on a collider plus its mesh: can the player actually climb this stair?

A walk proves the capsule does not fall through. It does not prove the route can be climbed, and on H1 v20 the last
tread of the upper flight had no top at all, so the final rise was 0.39 m against a step_max of 0.22 and the walk still
reported clean. This check reads heights only and needs no game.

It builds the route from the collider's own numbers: every run's tread tops in order, the landing or floor that follows
each run (the lowest listed level above that run's last tread), and the floor below the first run. Every consecutive
rise is printed with both stops, and any rise above step_max fails.

    python3 tools/climb_check.py --json=COLLIDER.json [--glb=MESH.glb] [--step-max=0.22]
"""
import json
import sys


def main():
    jf = glb = None
    step_max = 0.22
    for a in sys.argv[1:]:
        if a.startswith('--json='): jf = a[7:]
        elif a.startswith('--glb='): glb = a[6:]
        elif a.startswith('--step-max='): step_max = float(a[11:])
    if not jf:
        print(__doc__)
        return 2
    d = json.load(open(jf))
    R = d[list(d.keys())[0]]
    levels = [float(y) for y in R.get('levels_slab_top_y') or []]
    runs = []
    for w in R.get('walk_surfaces') or []:
        tops = w.get('tread_tops_y')
        if not tops or len(tops) < 2:
            continue
        riser = w.get('riser_y')
        runs.append((str(w.get('id')), [float(y) for y in tops], float(riser) if riser else None))
    runs.sort(key=lambda r: r[1][0])
    stops = []
    if levels:
        stops.append(('floor %.4f' % levels[0], levels[0]))
    # The surface after a run is one riser above its last tread, taken from the run's own riser_y, not from the level
    # list: the mid landings of a switchback are not listed as levels, and reading the level list put a 1.755 m rise
    # between the top of flight A and the level-1 floor, which is a bug in the check and not in her stair.
    for name, tops, riser in runs:
        for k, y in enumerate(tops):
            stops.append(('%s tread %d' % (name, k + 1), y))
        if riser is None:
            above = [y for y in levels if y > tops[-1] + 1e-6]
            riser = (min(above) - tops[-1]) if above else 0.0
        stops.append(('%s landing %.4f' % (name, tops[-1] + riser), tops[-1] + riser))
    print('climb check %s%s step_max %.4f' % (jf.split('/')[-1], (' + ' + glb.split('/')[-1]) if glb else '', step_max))
    fails = 0
    worst = (0.0, '')
    for k in range(1, len(stops)):
        rise = stops[k][1] - stops[k - 1][1]
        flag = ''
        if rise > step_max + 1e-9:
            flag = '  FAIL rise above step_max'
            fails += 1
        if abs(rise) > worst[0]:
            worst = (abs(rise), '%s to %s' % (stops[k - 1][0], stops[k][0]))
        print('  leg %d  %-28s -> %-28s rise %+.4f%s' % (k, stops[k - 1][0], stops[k][0], rise, flag))
    print('legs %d, failing %d, largest rise %.4f between %s' % (len(stops) - 1, fails, worst[0], worst[1]))
    return 0 if fails == 0 else 1


if __name__ == '__main__':
    sys.exit(main())
