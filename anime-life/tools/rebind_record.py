#!/usr/bin/env python3
"""Rebind an interior record's identity fields to the mesh that actually ships, and say what it will not touch.

WHY THIS EXISTS
  A record carries two different kinds of claim and they must not be confused:
    identity   - which bytes this record describes: mesh name, sha256, bytes, triangles, vertices.
    provenance - what the record was MEASURED against: measured_on.file and measured_on.mesh_sha256.
  Refreshing identity is mechanical and safe. Refreshing provenance is not: it would assert that a record
  measured against v10 describes v50, which is the exact lie the gate exists to catch. So this tool rebinds
  identity and REFUSES to touch provenance, reporting it as a re-measurement instead.

TRAPS
  * A dry run is the default. Nothing is written without --write, and --write prints every field it changed
    together with the value it replaced, so the change can be read back from the log rather than trusted.
  * Triangle and vertex counts are read from the glb's accessors, not from the record and not from a renderer:
    triangles = sum of primitive index counts / 3 (or POSITION count / 3 when unindexed), vertices = sum of
    POSITION accessor counts over the primitives that reference them.
  * The record must have exactly one room-shaped top-level key. Two means the file is not a single room and the
    tool refuses rather than guessing which one it is.

USAGE
  python3 tools/rebind_record.py --glb=assets/models/easttown/interiors/et_house_1_int.glb \
                                 --json=data/east_town_v293/et_house_1_int.json [--write]
"""
import hashlib, json, os, struct, sys

IDENT = ('mesh', 'mesh_sha256', 'mesh_bytes', 'mesh_triangles', 'mesh_vertices')


def glb_facts(path):
    raw = open(path, 'rb').read()
    magic, ver, total = struct.unpack('<III', raw[:12])
    if magic != 0x46546C67:
        raise SystemExit('%s is not a glb' % path)
    ln, kind = struct.unpack('<II', raw[12:20])
    j = json.loads(raw[20:20 + ln])
    tris = verts = 0
    seen = set()
    for mesh in j.get('meshes', []):
        for p in mesh.get('primitives', []):
            pos = p.get('attributes', {}).get('POSITION')
            if pos is not None and pos not in seen:
                seen.add(pos)
                verts += j['accessors'][pos]['count']
            if 'indices' in p:
                tris += j['accessors'][p['indices']]['count'] // 3
            elif pos is not None:
                tris += j['accessors'][pos]['count'] // 3
    return {'sha256': hashlib.sha256(raw).hexdigest(), 'bytes': len(raw), 'triangles': tris, 'vertices': verts}


def main():
    glb = jf = None
    write = False
    for a in sys.argv[1:]:
        if a.startswith('--glb='): glb = a[6:]
        elif a.startswith('--json='): jf = a[7:]
        elif a == '--write': write = True
    if not glb or not jf:
        print(__doc__)
        return 2

    f = glb_facts(glb)
    doc = json.load(open(jf))
    rooms = [k for k, v in doc.items() if isinstance(v, dict) and 'mesh_sha256' in v]
    if len(rooms) != 1:
        print('REFUSED: %s has %d room-shaped keys (%s)' % (os.path.basename(jf), len(rooms), ', '.join(rooms) or 'none'))
        return 2
    key = rooms[0]
    rec = doc[key]

    want = {'mesh_sha256': f['sha256'], 'mesh_bytes': f['bytes'],
            'mesh_triangles': f['triangles'], 'mesh_vertices': f['vertices']}
    print('mesh   %s' % os.path.basename(glb))
    print('       sha256 %s  %d B  %d tris  %d verts' % (f['sha256'][:16] + '...', f['bytes'], f['triangles'], f['vertices']))
    print('record %s  room key %s' % (os.path.basename(jf), key))

    changed = []
    for k in ('mesh_sha256', 'mesh_bytes', 'mesh_triangles', 'mesh_vertices'):
        have = rec.get(k)
        ok = (have == want[k])
        print('  %-16s %-14s %-14s %s' % (k, str(have)[:14], str(want[k])[:14], 'OK' if ok else 'REBIND'))
        if not ok: changed.append((k, have, want[k]))

    mo = rec.get('measured_on') or {}
    prov_ok = mo.get('mesh_sha256') == f['sha256']
    print('  measured_on      %-14s %-14s %s' % (str(mo.get('mesh_sha256'))[:14], f['sha256'][:14],
          'OK' if prov_ok else 'PROVENANCE MISMATCH'))
    if not prov_ok:
        print('    measured_on names %s (%s); this record was measured against that mesh, not this one.'
              % (mo.get('mesh_sha256'), mo.get('file')))
        print('    A rebind does NOT fix this. The record needs re-measuring against the shipping mesh.')

    if not changed:
        print('RESULT: identity already bound to this mesh; nothing to write.')
        return 0 if prov_ok else 1
    if not write:
        print('DRY RUN: %d identity field(s) would change. Nothing written. Pass --write to apply.' % len(changed))
        return 0

    hist = rec.setdefault('historical_shas', [])
    hist.append({'sha256': rec.get('mesh_sha256'), 'what': 'mesh identity before rebind to %s' % f['sha256'][:12],
                 'when': 'rebind_record.py'})
    for k, old, new in changed:
        rec[k] = new
        print('  wrote %-16s %s -> %s' % (k, old, new))
    json.dump(doc, open(jf, 'w'), indent=1)
    print('WROTE %s' % jf)
    return 0 if prov_ok else 1


if __name__ == '__main__':
    sys.exit(main())
