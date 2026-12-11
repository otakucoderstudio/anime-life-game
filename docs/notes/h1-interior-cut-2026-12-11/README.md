# The v58i cut

The H1 interior collider record for this cut, the gate that reads it, and the four modules the gate
imports, shipped together so the numbers in the record can be re-run by anyone who has the files.

## What is here

| file | what it is |
|---|---|
| `et_house_1_int_v58i-a0241b65.json` | the cut record |
| `et_house_1_int_v58h-9d1d3c6b.json` | the delivered predecessor the record's supersedes names, shipped so the claim can be checked |
| `gate_h1b_v58i.py` | the gate; its sha256 is what the record declares as `gate_sha256_declared` |
| `gatewrite.py`, `gate_boxcen.py`, `gate_facecov.py`, `deliverable_scan.py` | the four modules the gate imports, pinned by sha256 and byte size inside the gate before it touches the record |
| `SITE_LEDGER.md` | every site the gate carries: id, class, family, cases on this record |
| `ATTRIBUTION_MAP.md` | every check this cut runs and where it sat on the baseline |
| `base_v58e.json` | the baseline record, run through the same gate, that the map compares against |
| `V58I_SPEC.md` | why each change is here, what was measured, and what is still open |

The record declares the four modules it depends on (`gate_modules`, sha256 and bytes each), and a site
compares those declarations with the files as they sit on disk. The gate additionally pins the same four
before it runs, so a swapped module stops the run rather than changing its result.

## The numbers

138 checks run, 138 declared, 0 failures. 77 sites: 56 REQUIRED, 6 CONDITIONAL, 4 REMOVED, 11 ACCOUNTING.
138 record cases and 0 accounting cases. Map: 138 rows, 0 moved, 8 new.
Mesh: `a0241b65f40937711a15912b98ebe638cf5ee587470e0971b68a02b0d94d6425`, 173248 B, 1513 triangles.

## Running it

The gate reads the files a record names from `/downloads/` plus the path in the record, so put the
mesh and the two records where those paths resolve, then:

    python3 gate_h1b_v58i.py et_house_1_int_v58i-a0241b65.json <mesh>.glb

That is a gate run: it reports checks, failures and the site ledger line, and writes `gate_result`
into the record. Add `GATE_MAP` and `GATE_BASE` to run the attribution comparison, and
`GATE_NOMAP=1` to mark a run as not a deliverable (the gate says so in its own output).
`GATE_DRYRUN=1` runs without writing.

## What the gate refuses

It refuses before running, with the record untouched, if any of the four modules is not the pinned
bytes, or if the record declares a different `gate_sha256` than the gate it is run with.
