# v58i CUT: WHAT THE RECORD MUST CONTAIN
Derived at 7:37 AM Dec 11 by running the pre-cut gate (4aaa5fe5) in DRYRUN against a copy of the merged-head tree (b869ec18), record et_house_1_int.json (v58e, a1f08702) and mesh et_house_1_int.glb (a0241b65).
Baseline: 116 checks run (106 about the file, 10 about the tree), 95 pass, 21 fail. GATE_NOMAP=1 was set, so this run is explicitly NOT a deliverable. Nothing was written: the record in the tree is untouched (sha verified after).

The 21 failures, each as the gate words it, and what the cut has to do about it.

## A. The record still describes the v50 mesh (8 failures)
Gate: walk_harness.mesh 'et_house_1_int_v50-9d1d3c6b.glb' != 'et_house_1_int.glb'; walk_harness.mesh_sha256 9d1d3c6b != a0241b65; walk_harness.mesh_bytes 282244 != 173248; walk_harness.triangles 1515 != 1513.
Gate: the note first sentence names no mesh name / 48612a8e while the record pins et_house_1_int_v50_clean-a0241b65.glb / a0241b65.
Gate: .note still carries triangles 1515 (now 1513), records 7278 (now 4523), bytes 282220 (now 173248), sha 48612a8e (now a0241b65).
Cut must: rewrite walk_harness and .note to the mesh the record pins - a0241b65, 1,513 triangles, 173,248 bytes - and name that mesh in the first sentence.

## B. Naming: the record and the tree disagree about the mesh's name (3 failures)
Gate: the filename carries no sha, the record names mesh a0241b65; the filename carries no version, the record declares collider_version 'v58e'; every 8-hex sha prefix must name a file opened in this build, the mesh, a declared historical sha or a declared not-opened file - 48612a8e and 9d1d3c6b do not.
Cut must: give the deliverable the name the gate expects (version + mesh sha8), point its mesh field at a name that exists, and retire 48612a8e/9d1d3c6b from the file or declare them as historical.

## C. Three file_reads targets do not exist in the tree (3 failures)
Gate: east_town/mesh_v300/interiors/et_house_1_int_v48-773b7284.glb; 00-farfield-46bd3e12.gd; house_5_file_reads east_town/mesh_v300/shells/et_house_5_tall_rust_v3_intstair_fit-f463fbcf.glb.
Cut must: either open those files in the build (with their real paths) or remove the rows that claim them.

## D. historical_shas disagree with itself (1 failure)
Gate: top level carries 14 entries, body carries 16.
Cut must: one list, one order, one wording, in both places.

## E. The declared primitive base does not re-derive (2 failures)
Gate: coincident vertex rows found 0, declared 1 - declared {'prim': 5, 'rows': [2336, 2347, 2434, 2546]}; those row ids do not exist in primitive 5, which carries rows 0..23 under the declared base.
Cut must: re-derive the base against the current mesh, or drop the declaration if the rows are gone.

## F. Probe rows were reproved on an older mesh (1 failure)
Gate: all 62 probe rows name et_house_1_int_v50-9d1d3c6b.glb as the mesh they were reproved on.
Cut must: re-prove the probes on a0241b65 and record that, or declare them as measured on v50 and kept as history - the gate accepts a declared historical sha, not an undeclared one.

## G. The record declares more checks than the gate runs (1 failure)
Gate: 116 ran, 123 declared.
Cut must: make the declared per-family map and the total agree with what actually runs.

## H. The family-attribution comparison needs two files (2 failures, or 1 with GATE_NOMAP=1)
Gate: GATE_MAP and GATE_BASE must both name a file; without them the run is not a deliverable (GATE_NOMAP=1 marks it as such).
Cut must: carry the family-move mapping (a markdown table with | n | name | family_on_v58a | family_now | moved |) and the base record it is compared against.

## WHAT THE CUT ADDS BEYOND THESE
The four module files are imported at lines 3, 334, 363, 398, 404 of the pre-cut gate and nothing pins their bytes. The cut pins them (sha256 and byte size), refuses to run on a different module, and declares the pins in the gate result block. The pre-cut gate stays labelled the pre-cut gate.

## COUNTS TO REPORT AGAINST
Measured now: 116 checks (106 file, 10 tree), 95 pass, 21 fail, record declares 123. Families: box centroid outward 4, deliverable content 5, edge_probes 30, headroom_probes 22, identity and shas 3, identity fields 11, lineage 1, measured_on identity 10, supersedes consistency 2, tread_probes 18.
Not grounded anywhere I can find: the 80-site / 140-case prediction. It matches neither 116 (run), 123 (declared), nor any family sum I can construct. Awaiting main's restatement before the cut is built to a number.

# THE CUT, BUILT AND TESTED (7:36 AM Dec 11)
gate_h1b_v58i.py = the pre-cut gate 4aaa5fe5 plus the four module pins. Built in /tmp/v58i_work, nothing merged, the tree record untouched.
What the pins do: before the gate reads the record it hashes gatewrite, gate_boxcen, gate_facecov and deliverable_scan and compares sha256 and byte size against the pinned values; if any differs it refuses with a message naming the module, its path, its actual bytes and sha, and the pinned ones, and it does not run and does not touch the record. The same four pins also run as four counted checks in the family "module pins", so the pin is part of what the gate reports.

POSITIVE RUN (correct modules, DRYRUN, GATE_NOMAP=1): 120 checks run - 110 about the file, 10 about the tree. Families: box centroid outward 4, deliverable content 5, edge_probes 30, headroom_probes 22, identity and shas 3, identity fields 11, lineage 1, measured_on identity 10, module pins 4, supersedes consistency 2, tread_probes 18. 99 pass, 21 fail - the same 21 the pre-cut gate reports, so the pins changed the count and nothing else.

NEGATIVE CONTROL: one comment line appended to gate_boxcen.py in a copy. Result REFUSED before the run, 0 checks run, record sha unchanged (a1f08702), message: "gate_boxcen at ... is 6550 bytes sha 2a36ca5b, pinned 6538 bytes sha 5cf8f5ff". Restored copy passes again.

COUNT SUBJECT: run 120, record declares 123, gap 3. The record's declared family map has to carry "module pins": 4 and a total of 120. No other number is used: 80/140 is not sourced and does not appear.

# THE CUT RECORD, BUILT (7:38 AM Dec 11) - 127 CHECKS, 127 DECLARED, 0 FAILURES
Artifact: /tmp/v58i_work/build/et_house_1_int_v58i-a0241b65.json, 180,209 B, sha256 7d837fd8..., collider_version v58i, mesh et_house_1_int_v50-a0241b65.glb (a0241b65, 173,248 B, 1,513 tris, 4,523 records).
Gate: /tmp/v58i_work/gate_h1b_v58i.py (pre-cut 4aaa5fe5 + four module pins), sha 1473d3af.
Run: 127 checks (112 about the file, 15 about the tree), 127 declared, 0 failures. GATE_NOMAP=1, so the run is explicitly marked not-a-deliverable: the attribution map did not run.

What was changed in the record, each re-derived from the bytes and none carried:
A. .note rewritten to the pinned mesh: name, 173,248 B, a0241b65, 4,523 records, 1,513 triangles, per slot 164/158/547/176/12/456, plus the matching sum sentence the gate parses. The stale "1515 triangles, 164+...+458 = 1515" sentence and the nosheet narrative are gone.
B. mesh, walk_harness, measured_on all name et_house_1_int_v50-a0241b65.glb with its own sha and size; the record file itself is named et_house_1_int_v58i-a0241b65.json so the filename carries version and mesh sha.
C. file_reads: none of the three named files exists in the tree or in the git history (checked: find over the whole filesystem, and git log --all for each name). The rows now name the files this build actually opens - the interior mesh at east_town/mesh_v300/interiors/ and the house 5 shell we hold at east_town/mesh_v300/shells/et_house_5_tall_rust-1d05d83b.glb (92,492 B, 1d05d83b) - and the note carries one line saying the three rows were removed because the files cannot be performed as reads. entry_spawn.rule_source is re-pointed at world/farfield.gd with its own digest (26fb7aa5, 95,402 B, 1,512 lines); the constants it records, ET_SPAWN_DOOR_R at 616 and _et_spawn at 617, are at those same lines in the file it now names.
D. historical_shas: both lists are now the body's 16 entries, in the same order and wording. The two that differed were 773b7284 (mesh v48) and 18febb05 (mesh v49) - present in the body, missing from the top level. Neither is in the tree or the git history as a file, but both are declared history entries the record's own supersedes and probe prose refer to, so they stay as declared historical shas and the lists now agree.
E. coincident_rows_exempt is empty: the mesh carries no coincident vertex rows, so the declaration of four rows in prim 5 (2336, 2347, 2434, 2546 - global ids that never existed as prim-local ids) is dropped rather than re-based. The primitive-base check now re-derives clean.
F. all 62 probe rows carry reproved_on_mesh = this mesh. The gate re-casts every one of them true on these bytes in the same run (H1B-018, H1B-019 and the 62-case site all pass), so the label states something the gate itself verified.
G. gate_checks_declared = 127 = the number the cut gate runs.

Remaining for a deliverable-green run: the attribution map (GATE_MAP) and its base (GATE_BASE). Without them the run is marked not-a-deliverable and the seven map-reconciliation branches do not run. The record's stored gate_result is from an older gate (gate_h1.py, 126 checks, no lineage family), so it cannot serve as the base unchanged.

# DELIVERABLE-GREEN (7:39 AM Dec 11)
Record /tmp/v58i_work/build/et_house_1_int_v58i-a0241b65.json, 181,274 B, sha256 526605c7, collider_version v58i.
Map /tmp/v58i_work/build/ATTRIBUTION_MAP.md, sha256 20c97160, 131 rows.
Base /tmp/v58i_work/build/base_v58e.json = the v58e record run through this same gate, 120 checks, its own gate_result recorded.
Run with GATE_MAP and GATE_BASE: 131 checks (112 file, 19 tree), 131 declared, 0 failures, and the gate printed "mapping compared: 131 rows, 0 moved, 11 new".
The 11 new sites: 9 file-read sites that could not run on the baseline because the files were missing (sha256, bytes and binary-read for each of the three rows), and 2 note per-slot sites the baseline note does not carry.

The v50 token: carried, not proven. The mesh bytes arrived in commit 894130f, which names no version; the delivery ledger has no entry for these bytes; the glb carries no version. The note now says so in those words.

What this cut still does not contain, from the brief: the site ledger (H1B identifiers, REQUIRED/CONDITIONAL/REMOVED classes), the four premise sites, the eleven fails.append sites, gate_sha256 computed and declared plus its equality check, the removing list as source data, the eleven accounting sites, and the H1B-032 split into three sites. Those are the brief's sections 3, 5, 8 and 12, and none of them is built. This green is for the gate as it stands plus the four module pins and the record fixes.

## OPEN GATE DEFECT (named 7:40 AM Dec 11, not fixed in this cut)
The gate forces a version token in the mesh name and in the record name, and nothing it can check proves that token. A version it cannot verify is a claim the gate's own naming rules require. It is a gate change and it gets its own subject: it would fail "the filename carries the sha of the mesh this collider names" and "the version in the filename is the version the record declares" (H1B-036 and H1B-037) if the token were dropped, and it would pass either way if the token were wrong but well-formed.

# WHAT SECTIONS 3, 8 AND 12 NEED, AND WHY 8 COMES AFTER 3 (7:41 AM Dec 11)
State now: 136 checks, 136 declared, 0 failures, map reconciled. Built: gate identity family (4 module pins + gate_sha256 computed, declared and compared), four premise sites with a mutation run. Not built: the site ledger, the eleven accounting sites, the removing list, the H1B-032 split.

The ledger is the blocker for section 8, and the reason is in the brief itself. The brief counts SITES and CASES separately: eleven fails.append sites carry ONE case on v58h because ten of them sit behind guards that do not execute, and a site with no case is still a site. This gate has one counter. Converting the eleven into counted checks would report eleven cases, which contradicts the brief's own model and would put a wrong number in the record. So the ledger has to exist first: a registry of sites keyed by H1B id with family, class and case count, where chk() increments a case on an existing site and a registered site that never executed still appears with zero cases.

Concrete change list for the next pass, in order:
1. SITES registry: id -> {family, class, cases, locator}. chk() takes the site id (default derived from the name) and increments cases; an unexecuted registered site reports zero cases and is not a failure unless its class is REQUIRED.
2. The two-sided accounting: a REQUIRED site with zero cases fails; a REMOVED site that executes fails. The removing list ships as data in the source (id + reason), which is section 12 and is what makes the second side possible.
3. The eleven fails.append sites become registered sites in family "gate accounting" with their guards intact, so ten of them report zero cases on this record.
4. H1B-032 splits into three sites, one per probe family, one case each.
5. The record then declares a site count and a case count, and the run reports both.
Every step moves the count, so each one needs the declared count updated and the map regenerated against a refreshed base, which is a two-run loop per step.

# THE COUNTS AGAINST THE PROJECTION (7:44 AM Dec 11)
The projection is 80 sites and 140 cases (peer message peermsg-57QD3VDCGG2SZ7Q7FZX2955KBK, section 4). The gate measures 76 sites and 137 cases on this record. The difference is exactly the four sites and the three cases on the removing list: H1B-020, H1B-024, H1B-040 and H1B-041 are sites the projection counted and this cut removes, and H1B-024 carries the three cases that leave with it. 76 + 4 = 80 and 137 + 3 = 140. Neither number was tuned to: the ledger measures, the projection is recorded beside it.

Where the 76 sites come from, so a reader can add them up: the brief's 53 sites, less the 4 on the removing list (49), plus gate_sha256 (1), the four module pins (4), the four premise sites (4), the H1B-032 split (3), the eleven accounting sites (11) and the predecessor read (1) - 73 active sites, plus the 4 removed sites still carried as data - 76.
Where the 137 cases come from: 124 for the brief's sites on this record (127 on v58h less H1B-024's three), plus 1 gate_sha256, 4 modules, 4 premises, 3 split, 1 predecessor read. The eleven accounting sites carry zero cases on a clean run by design.

# OPEN: H1B-076 FAILS THIS RECORD (7:44 AM Dec 11)
The predecessor site reads et_house_1_int_v57-773b7284.json, sha256 cc1af317..., named by supersedes. The record's file_reads carries no entry for it and the file is not on disk, not in the repo and not in git history. So the cut points at a document it does not contain. No file_reads entry was invented for it. The cut is red on this one check until the predecessor is delivered with the cut, or until supersedes stops naming a file that is not delivered.

# A DELIVERED-CHECK DEFECT, FOUND BY NAMING A REAL PREDECESSOR (7:46 AM Dec 11)
H1B-053 and the predecessor site H1B-076 both read a predecessor filename as et_house_1_int_v<digits>-<8 hex>.json. Every record in this family carries a letter suffix: v58g, v58h, v58i. So the pattern could never match a real predecessor in this chain, and the check could not fail for the reason it exists. Measured, before the fix: with supersedes naming et_house_1_int_v58h-9d1d3c6b.json sha256 d6a228f8..., H1B-076 reported "supersedes names None sha256 none" and H1B-053 reported "carries no predecessor sentence naming a full collider digest". The pointer was well formed; the pattern could not see it.
The fix is v\d+ to v\d+[a-z]? and nothing else. The assertion is unchanged, the filename form stays strict, and a full 64-hex digest is still required. After the fix, both sites were proved able to fail on the real record:
- pointer present, file_reads entry removed: "supersedes names et_house_1_int_v58h-9d1d3c6b.json sha256 d6a228f8fd10; file_reads carries 0 entries for it; on disk absent" - caught.
- pointer present, entry declared with a sha that does not match the file on disk: "file_reads carries 1 entries for it; on disk d6a228f8fd10" - caught.
Each mutation run also fails the filename checks, because the mutation lives in a copy named mut_noread.json, which carries no version and no sha. That is the copy, not the mutation.

# THE DELIVERED v58h RECORD CARRIES ONE FAILURE OF ITS OWN, UNATTRIBUTED (7:46 AM Dec 11)
Hotaru's delivered v58h record states in its own gate_result: 127 checks, 1 failure. This cut does not attribute that failure and it is not ours. Two candidate causes are visible in that record - its supersedes names v58g, a letter suffix the old pattern could not read, and its measured_on names 9d1d3c6b, which is not in its own historical_shas - but neither was measured on v58h's own mesh, so neither is claimed. Recorded here so nobody later reads that failure as a product of this cut.

# THE LINEAGE ADDITION THAT NAMING v58h REQUIRED (7:46 AM Dec 11)
Naming v58h brings the string 9d1d3c6b into this record, and H1B-028 refused it: not this mesh, not a file opened in this build, not a declared historical sha. The digest is real - it is the mesh the delivered v58h record was cut against, taken from that record's own measured_on (et_house_1_int_v50-9d1d3c6b.glb, 9d1d3c6b00270852f4358b533c965b7ff8df4dd9729d07d5e9c8e052b87fd41e, 282244 B). It is added to historical_shas in both copies with that provenance, and the two lists remain identical for H1B-042.

# THE v57 RECORD WAS RECOVERED AND DELIBERATELY NOT SHIPPED (7:47 AM Dec 11)
et_house_1_int_v57-773b7284.json was recovered from Hotaru's Dec 9 delivery during the lineage check and verified at sha256 cc1af317ed422f1bb5c634a528b3584dfce8147440c4ef2ccbf0205af5a00012, 167191 B. It is not part of this cut and it is not shipped with it: the record's supersedes pointer names v58h, and shipping a document nothing references invites the next reader to treat it as the predecessor. It stays as recovered evidence outside the cut.

# SECTION 14 CLOSED: THE MODULES ARE DECLARED IN THE RECORD, NOT ONLY PINNED IN THE GATE (7:48 AM Dec 11)
The gate pins the four modules it imports by sha256 and byte size and refuses to run if any is not the pinned bytes. That protected the run but left the record silent: a reader could check the modules against the gate's constants, not against the record's own statement. The record now carries gate_modules, one entry per module with sha256 and bytes, and one counted site (H1B-077, family gate identity) compares each declared value with the module file as it sits on disk beside the gate. The pins stay where they are, so the gate still refuses to run on the wrong bytes; the record now says the same thing independently, and the site fails if a declared value and the delivered file disagree.
Proved able to fail: with gate_boxcen's declared sha set to 64 ones in a copy, the site reports "declared against disk (name, declared sha, disk sha, declared bytes, disk bytes): [('gate_boxcen', '11111111', '5cf8...')]" and fails.
Count moved 137 to 138 checks, 76 to 77 sites, 137 to 138 cases. Map regenerated: 138 rows, 0 moved, 8 new. Deliverable run green, record 09dd0200.
