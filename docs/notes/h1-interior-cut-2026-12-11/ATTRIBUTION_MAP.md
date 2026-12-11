# attribution map: every check this cut runs, and where it sat on the baseline

Baseline: the v58e record run through this same gate, recorded in its own gate_result and named by GATE_BASE. "not on v58a" marks a site that did not exist on the baseline record and could not run there.

The accounting family is not mapped. Its sites report on the run, not on the record: a baseline run that fails carries accounting cases a healthy record does not, so the family is declared separately (gate_sites_declared, gate_cases_declared) and kept out of this table.

| n | check | family on baseline | family now | moved |
|---|---|---|---|---|
| 1 | module deliverable_scan is the pinned bytes | gate identity | gate identity | no |
| 2 | module gate_boxcen is the pinned bytes | gate identity | gate identity | no |
| 3 | module gate_facecov is the pinned bytes | gate identity | gate identity | no |
| 4 | module gatewrite is the pinned bytes | gate identity | gate identity | no |
| 5 | the four modules this gate imports are declared in this record with the sha256 and byte size the files on disk have | gate identity | gate identity | no |
| 6 | gate_sha256: the digest of the file that ran equals the digest this record declares | gate identity | gate identity | no |
| 7 | every collision box has all three dimensions above 0.001 | box centroid outward | box centroid outward | no |
| 8 | rail coverage at walker mid height, north run | box centroid outward | box centroid outward | no |
| 9 | triangle_index_base | identity fields | identity fields | no |
| 10 | walk_harness.mesh | identity fields | identity fields | no |
| 11 | walk_harness.mesh_sha256 | identity fields | identity fields | no |
| 12 | walk_harness.mesh_bytes | identity fields | identity fields | no |
| 13 | walk_harness.triangles | identity fields | identity fields | no |
| 14 | walk_harness carries a mesh sha256 and a byte count | identity fields | identity fields | no |
| 15 | premise: clear_path carries none of the five identity keys, so the identity comparison above has nothing to check | identity fields | identity fields | no |
| 16 | premise: no top-level key ends in _measured_on, so the per-key identity comparisons over those blocks have nothing to check | identity fields | identity fields | no |
| 17 | every identity block either carries a mesh identity or is declared as carrying none | identity fields | identity fields | no |
| 18 | measured_on is present, names a full digest, and that digest is this mesh or a declared historical sha | measured_on identity | measured_on identity | no |
| 19 | the note first sentence names the mesh and the digest that the record pins in mesh and mesh_sha256 | measured_on identity | measured_on identity | no |
| 20 | note per-slot sentence present | measured_on identity | measured_on identity | no |
| 21 | note per-slot counts | not on v58a | measured_on identity | new |
| 22 | note per-slot sum | not on v58a | measured_on identity | new |
| 23 | triangles 1513 in .note | measured_on identity | measured_on identity | no |
| 24 | triangles 1513 in .note | measured_on identity | measured_on identity | no |
| 25 | records 4523 in .note | measured_on identity | measured_on identity | no |
| 26 | bytes 173248 in .note | measured_on identity | measured_on identity | no |
| 27 | sha256 in .note | measured_on identity | measured_on identity | no |
| 28 | the note carries a full 64-hex sha256 | measured_on identity | measured_on identity | no |
| 29 | the note carries at least one triangles, one records and one bytes sentence | measured_on identity | measured_on identity | no |
| 30 | all 19 headroom rows re-cast true | headroom_probes | headroom_probes | no |
| 31 | all 15 tread probes land on the triangle they name | tread_probes | tread_probes | no |
| 32 | premise: no audit file_reads entry carries headroom_clearances, so that comparison has nothing to check | file reads against the tree | file reads against the tree | no |
| 33 | premise: no audit file_reads entry carries headroom_min, so that comparison has nothing to check | file reads against the tree | file reads against the tree | no |
| 34 | file_reads has entries | file reads against the tree | file reads against the tree | no |
| 35 | file_reads east_town/mesh_v300/interiors/et_house_1_int_v50-a0241b65.glb exists | file reads against the tree | file reads against the tree | no |
| 36 | file_reads east_town/mesh_v300/interiors/et_house_1_int_v50-a0241b65.glb sha256 | not on v58a | file reads against the tree | new |
| 37 | file_reads east_town/mesh_v300/interiors/et_house_1_int_v50-a0241b65.glb bytes | not on v58a | file reads against the tree | new |
| 38 | file_reads world/farfield.gd exists | file reads against the tree | file reads against the tree | no |
| 39 | file_reads world/farfield.gd sha256 | not on v58a | file reads against the tree | new |
| 40 | file_reads world/farfield.gd bytes | not on v58a | file reads against the tree | new |
| 41 | house_5_file_reads has entries | file reads against the tree | file reads against the tree | no |
| 42 | house_5_file_reads east_town/mesh_v300/shells/et_house_5_tall_rust-1d05d83b.glb exists | file reads against the tree | file reads against the tree | no |
| 43 | house_5_file_reads east_town/mesh_v300/shells/et_house_5_tall_rust-1d05d83b.glb sha256 | not on v58a | file reads against the tree | new |
| 44 | house_5_file_reads east_town/mesh_v300/shells/et_house_5_tall_rust-1d05d83b.glb bytes | not on v58a | file reads against the tree | new |
| 45 | house_2_and_house_4_file_reads has entries | file reads against the tree | file reads against the tree | no |
| 46 | every 8-hex sha prefix in this file names a file opened in this build, the mesh, a declared historical sha, or a declared not-opened file | sha resolution against the tree | sha resolution against the tree | no |
| 47 | probe_family_bases present and every family 0-based | sha resolution against the tree | sha resolution against the tree | no |
| 48 | every probe family in this record schema carries rows and declares its own base | sha resolution against the tree | sha resolution against the tree | no |
| 49 | every probe family the gate knows is either in this schema or excluded with a written reason | sha resolution against the tree | sha resolution against the tree | no |
| 50 | tread_probes: carries rows, so its must-fail guard has something to guard | tread_probes | tread_probes | no |
| 51 | tread_probes declares its own triangle_index_base | tread_probes | tread_probes | no |
| 52 | tread_probes et_house_1_int_v52_t1: id exists and covers the point at its stated height | tread_probes | tread_probes | no |
| 53 | tread_probes et_house_1_int_v52_t2: id exists and covers the point at its stated height | tread_probes | tread_probes | no |
| 54 | tread_probes et_house_1_int_v52_t3: id exists and covers the point at its stated height | tread_probes | tread_probes | no |
| 55 | tread_probes et_house_1_int_v52_t4: id exists and covers the point at its stated height | tread_probes | tread_probes | no |
| 56 | tread_probes et_house_1_int_v52_t5: id exists and covers the point at its stated height | tread_probes | tread_probes | no |
| 57 | tread_probes et_house_1_int_v52_t6: id exists and covers the point at its stated height | tread_probes | tread_probes | no |
| 58 | tread_probes et_house_1_int_v52_t7: id exists and covers the point at its stated height | tread_probes | tread_probes | no |
| 59 | tread_probes et_house_1_int_v52_t8: id exists and covers the point at its stated height | tread_probes | tread_probes | no |
| 60 | tread_probes et_house_1_int_v52_t9: id exists and covers the point at its stated height | tread_probes | tread_probes | no |
| 61 | tread_probes et_house_1_int_v52_t10: id exists and covers the point at its stated height | tread_probes | tread_probes | no |
| 62 | tread_probes et_house_1_int_v52_t11: id exists and covers the point at its stated height | tread_probes | tread_probes | no |
| 63 | tread_probes et_house_1_int_v52_t12: id exists and covers the point at its stated height | tread_probes | tread_probes | no |
| 64 | tread_probes et_house_1_int_v52_t13: id exists and covers the point at its stated height | tread_probes | tread_probes | no |
| 65 | tread_probes et_house_1_int_v52_t14: id exists and covers the point at its stated height | tread_probes | tread_probes | no |
| 66 | tread_probes et_house_1_int_v52_landing: id exists and covers the point at its stated height | tread_probes | tread_probes | no |
| 67 | tread_probes: every probe clears 0.001 or declares a boundary test (0 boundary rows) | tread_probes | tread_probes | no |
| 68 | edge_probes: carries rows, so its must-fail guard has something to guard | edge_probes | edge_probes | no |
| 69 | edge_probes declares its own triangle_index_base | edge_probes | edge_probes | no |
| 70 | edge_probes tread 1 south edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 71 | edge_probes tread 1 north edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 72 | edge_probes tread 2 south edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 73 | edge_probes tread 2 north edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 74 | edge_probes tread 3 south edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 75 | edge_probes tread 3 north edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 76 | edge_probes tread 4 south edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 77 | edge_probes tread 4 north edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 78 | edge_probes tread 5 south edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 79 | edge_probes tread 5 north edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 80 | edge_probes tread 6 south edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 81 | edge_probes tread 6 north edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 82 | edge_probes tread 7 south edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 83 | edge_probes tread 7 north edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 84 | edge_probes tread 8 south edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 85 | edge_probes tread 8 north edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 86 | edge_probes tread 9 south edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 87 | edge_probes tread 9 north edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 88 | edge_probes tread 10 south edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 89 | edge_probes tread 10 north edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 90 | edge_probes tread 11 south edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 91 | edge_probes tread 11 north edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 92 | edge_probes tread 12 south edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 93 | edge_probes tread 12 north edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 94 | edge_probes tread 13 south edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 95 | edge_probes tread 13 north edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 96 | edge_probes tread 14 south edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 97 | edge_probes tread 14 north edge: id exists and covers the point at its stated height | edge_probes | edge_probes | no |
| 98 | edge_probes: every probe clears 0.001 or declares a boundary test (0 boundary rows) | edge_probes | edge_probes | no |
| 99 | headroom_probes: carries rows, so its must-fail guard has something to guard | headroom_probes | headroom_probes | no |
| 100 | headroom_probes declares its own triangle_index_base | headroom_probes | headroom_probes | no |
| 101 | headroom_probes above tread 1: id exists and covers the point at its stated height | headroom_probes | headroom_probes | no |
| 102 | headroom_probes above tread 2: id exists and covers the point at its stated height | headroom_probes | headroom_probes | no |
| 103 | headroom_probes above tread 3: id exists and covers the point at its stated height | headroom_probes | headroom_probes | no |
| 104 | headroom_probes above tread 4: id exists and covers the point at its stated height | headroom_probes | headroom_probes | no |
| 105 | headroom_probes above tread 5: id exists and covers the point at its stated height | headroom_probes | headroom_probes | no |
| 106 | headroom_probes above tread 6: id exists and covers the point at its stated height | headroom_probes | headroom_probes | no |
| 107 | headroom_probes above tread 7: id exists and covers the point at its stated height | headroom_probes | headroom_probes | no |
| 108 | headroom_probes above tread 8: id exists and covers the point at its stated height | headroom_probes | headroom_probes | no |
| 109 | headroom_probes above tread 9: id exists and covers the point at its stated height | headroom_probes | headroom_probes | no |
| 110 | headroom_probes above tread 10: id exists and covers the point at its stated height | headroom_probes | headroom_probes | no |
| 111 | headroom_probes above tread 11: id exists and covers the point at its stated height | headroom_probes | headroom_probes | no |
| 112 | headroom_probes above tread 12: id exists and covers the point at its stated height | headroom_probes | headroom_probes | no |
| 113 | headroom_probes above tread 13: id exists and covers the point at its stated height | headroom_probes | headroom_probes | no |
| 114 | headroom_probes above tread 14: id exists and covers the point at its stated height | headroom_probes | headroom_probes | no |
| 115 | headroom_probes above landing: id exists and covers the point at its stated height | headroom_probes | headroom_probes | no |
| 116 | headroom_probes above door: id exists and covers the point at its stated height | headroom_probes | headroom_probes | no |
| 117 | headroom_probes ground floor at the entry: id exists and covers the point at its stated height | headroom_probes | headroom_probes | no |
| 118 | headroom_probes north step-off, rail bands excluded: id exists and covers the point at its stated height | headroom_probes | headroom_probes | no |
| 119 | headroom_probes south step-off, rail bands excluded: id exists and covers the point at its stated height | headroom_probes | headroom_probes | no |
| 120 | headroom_probes: every probe clears 0.001 or declares a boundary test (0 boundary rows) | headroom_probes | headroom_probes | no |
| 121 | the filename carries the sha of the mesh this collider names | identity and shas | identity and shas | no |
| 122 | the version in the filename is the version the record declares | identity and shas | identity and shas | no |
| 123 | the outer .supersedes and the inner et_house_1_int.supersedes name the same immediate predecessor sha | supersedes consistency | supersedes consistency | no |
| 124 | the predecessor named in supersedes is a declared read in this file, and that read is the file on disk | supersedes consistency | supersedes consistency | no |
| 125 | the top-level historical_shas and the body historical_shas carry the same entries, in the same order, with the same words | lineage | lineage | no |
| 126 | box centroid outward: 94 box components tested over 6 primitives, 75 two-sided triangles, and the inward triangles are exactly the declared set | box centroid outward | box centroid outward | no |
| 127 | box centroid outward: the declared global ids agree with the prim-local ids | box centroid outward | box centroid outward | no |
| 128 | coincident vertex rows: every row that sits on a corner another row already occupies carries identical position bytes, and the exceptions are exactly the declared set | deliverable content | deliverable content | no |
| 129 | face coverage: every face in the declared inversion set is fully covered from the side it faces, 0 faces sampled | deliverable content | deliverable content | no |
| 130 | deliverable content: no A actor or structure anywhere in the 921 string fields of this file | deliverable content | deliverable content | no |
| 131 | deliverable content: no B first person anywhere in the 921 string fields of this file | deliverable content | deliverable content | no |
| 132 | deliverable content: no C clock time anywhere in the 921 string fields of this file | deliverable content | deliverable content | no |
| 133 | the geometry digest in this record is the digest of this mesh bytes, and measured_on carries the same one | identity and shas | identity and shas | no |
| 134 | the note declares all three conventions: the primitive base, and the base of the local and global triangle indices | identity fields | identity fields | no |
| 135 | the declared primitive base re-derives the row set and the triangle globals the record names, and the declared triangle index base agrees with the re-casts above | identity fields | identity fields | no |
| 136 | every one of the 62 probe rows names this mesh as the mesh it was reproved on, and keeps the mesh it was first measured on | identity fields | identity fields | no |
| 137 | the record states the geometry digest recipe in words: length-prefixed blocks, POSITION then indices, primitives in file order | identity fields | identity fields | no |
| 138 | supersedes names an immediate predecessor collider with a full digest | supersedes consistency | supersedes consistency | no |
