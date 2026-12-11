# Hotaru file ledger

Every file she sends is archived here with its hash the day it arrives. Nothing is discarded, not even a superseded file:
a superseded file is the only positive control we get for a check that is meant to catch what was wrong with it.
One row per file. `authoritative` means this is the file the game and the tests read today.

| received | file | sha256 | bytes | status | note |
| --- | --- | --- | --- | --- | --- |
| 2026-12-08 | 00-et_house_1_int_v10-6fc1174b.glb | 37fc1f8c5ee29b79912ff80bacf6493aa64712f127d5638f251d5eb03e37d5df | 97556 | superseded | |
| 2026-12-08 | 00-et_house_1_int_v10-d8655c52.glb | 51381b8bbacaa6f3cd4297eef991bef71c9d73649321864caee584df29466daa | 97416 | superseded | |
| 2026-12-08 | 00-et_house_1_int_v10-da897d1e.glb | e164e0b2fe32e1cd8dc3b28d8f9ce0e108d63ee2e0f7c0aa236b8a7bbaf54f0a | 97416 | superseded | |
| 2026-12-08 | 00-et_house_1_int_v17-c7f96539.glb | 59a9ae6f146150f41c8c7084eab3ae0ddc014a9117df2e0c04e8d5a348a1793e | 118724 | superseded | |
| 2026-12-08 | 00-et_house_1_int_v18-0514b90a.glb | c917406b865c1fe063b8016260e4c335c46de9c2eda421a0c2ba1e8f4888438c | 132720 | superseded | |
| 2026-12-08 | 00-et_house_1_int_v19-bd02f674.glb | 58c9b8cefbe7e646c4a71d51ef8c2318086b64cfc98d9c540c472545295322d7 | 118640 | held (bake and weld on hold) | |
| 2026-12-08 | 00-et_house_1_int_v3-0fb7fc9c.glb | baff52c86643434c0b15e2b2bec7ca2c65afcc13a3e9a24a0c493ce0ea40bead | 95352 | superseded | |
| 2026-12-08 | 00-et_house_1_int_v3-8044c1b5.glb | 80e65542510546fd71be255e25e36699c02cf31b3003a800350e8e1bbfc38163 | 204492 | superseded | |
| 2026-12-08 | 00-et_house_1_int_v3-b7442851.glb | 09b615bb5d2d9484cf74e517ba9377e54b1cc632d17db747dfa051b67a83e39e | 113796 | superseded | |
| 2026-12-08 | 00-et_house_1_int_v3-cbb2430e.glb | 7b493bbcba2526f9d5f54ccbb20da2f7920bc2e1fa6267f01a691d496c158aee | 113784 | superseded | |
| 2026-12-08 | 00-et_house_1_int_v4-43eb74ae.glb | 55dbdeec5447f48ebbe757231e316c663caae24492d19ce0f8fd9de32ff862c3 | 98764 | superseded | |
| 2026-12-08 | 00-et_house_1_int_v5-15bc4b6e.glb | d5280511d9941973004fcf3efc424dac729425e7c06f49d72ddc85f2cad31c79 | 97924 | superseded | |
| 2026-12-08 | 00-et_house_1_int_v6-a60065c6.glb | 40b96e7dcd17d1f836f5bf1d3f0617fddfe7ce0ceb0dbe8ff407a4ce0b4f003d | 97924 | superseded | |
| 2026-12-08 | 00-et_house_1_int_v7-bf4dd055.glb | 3ac31ac72049093a57abe4d39511c1d1e5aaab87878e8b87b5f711981370f8f0 | 98064 | superseded | |
| 2026-12-08 | 00-et_house_1_int_v8-26961295.glb | fd62d58ae96b9b607ef17f45a25ff7c71e4b490c6294d1d5ef2e5a1229b8d6fa | 96524 | superseded | |
| 2026-12-08 | 00-et_house_2_int_v3-47729f30.glb | bffd35841b68eb932f5f97a075578bfb159eb907024ab2eafd1463b92e28ec1a | 105600 | superseded | |
| 2026-12-08 | 00-et_house_4_int_v13-9f3a4969.glb | 1761a3d8f588c52f203aecc52af1c339b2765707aff0531cba54d7c0cee838fc | 59700 | superseded | |
| 2026-12-08 | 00-et_house_4_int_v16-01ea3d4e.glb | 4696181e4922fd80ee4657a06832dd880793e6e6e2b49e693e3f79ad96760315 | 72700 | authoritative (installed and baked) | |
| 2026-12-08 | 00-et_house_5_int_v15-04ab0e91.glb | fdac91fd86eba0bd4d5df3cb859d521613d5d7f24382833e1aa6187bc85bc6ac | 137412 | superseded | |
| 2026-12-08 | 00-et_house_5_int_v16-959c780c.glb | f65be4df76cafd755050e2406b1fe101dc336e0fa07e251def0076f221d3c813 | 137592 | superseded | |
| 2026-12-08 | 00-et_house_5_int_v18-60104f0d.glb | 31cbabfd6607e9eae6782502f5ee63571c2c19e9330a183f460e982121e815a8 | 131960 | superseded | |
| 2026-12-08 | 00-et_house_5_int_v19-d246ee4f.glb | 4de2c41784428981a9633978dc7a3052e1f57d975fa7e5f9635257ad577f8305 | 131836 | authoritative | |
| 2026-12-08 | 01-et_house_1_int_v17-89f7d19f.json | f2d702eaca89a7489a9693a0a9211d84e05c5492f5f3edbe4949928d593074a3 | 139647 | superseded | |
| 2026-12-08 | 01-et_house_1_int_v3-63529089.json | fa8a139850184242945aa802b7e84bfc75798bcb715a4b1a1f8f671cb8572150 | 53268 | superseded | |
| 2026-12-08 | 01-et_house_1_int_v3-bf62e074.json | e7411cd183504f8d500effc318d439315735c6afdd5596307c12a92738683eb7 | 31792 | superseded | |
| 2026-12-08 | 01-et_house_1_int_v4-9ee9ff47.json | 0964cab43986c2326fbc4d98280e33bcff457c1d002a0407c58866d94e83578d | 59792 | superseded | |
| 2026-12-08 | 01-et_house_1_int_v5-f4cbe1ef.json | 3d486256124e386199fa17e4c0d686ffed9178909b47602d6db823566eef3879 | 68337 | superseded | |
| 2026-12-08 | 01-et_house_1_int_v6-85b88e10.json | 267eb2ca45208527a7727998337fdf45626c3a280624bf1c325ab9ac43bb0141 | 72599 | superseded | |
| 2026-12-08 | 01-et_house_1_int_v7-b04c2430.json | e842d5f2bb992c737b8bbeb4a634c5a954dc6b6ecdfef7a1f82250eb3900f87a | 74779 | superseded | |
| 2026-12-08 | 01-et_house_1_int_v8-3ff5a1d2.json | f029b2d9dea773d947be87ba0fe506dcc2913b8aea48c88000d5bdf39aafb869 | 75463 | superseded | |
| 2026-12-08 | 01-et_house_2_int_v10-02522232.json | f24967d2df3a606b45e82d0bc9dbe0441c0f0d9119752faaf4eb3714f4d891a3 | 135183 | superseded | |
| 2026-12-08 | 01-et_house_2_int_v10-81f53d5f.json | 89658cc1eb688b57735d8d4b05ec86aebc4dc945bf0b0c8dc20824b34ef8aee8 | 129044 | superseded | |
| 2026-12-08 | 01-et_house_2_int_v3-4b087e04.json | 41424279bf7afbd64a56377a04fbe1b257884a2449a73b6c7cfe38af08a876d3 | 43960 | superseded | |
| 2026-12-08 | 01-et_house_2_int_v3-af1eb14a.json | 565a66d4ba3973ed4d060e62fbc03254b5d71766b4d5c6429e1bdba62a2c1e19 | 44247 | superseded | |
| 2026-12-08 | 01-et_house_5_int_v16-21fc8f6d.json | 753dc42947b6793996c44b75db31904b125bf3e12650bf52898ccde2bb84d329 | 132481 | superseded | |
| 2026-12-08 | 01-et_house_5_int_v18-ac627b7f.json | 498d1f14e5d701dd45a11d991bbdd720ff9c1e0b8cd5d6aaf595989498b6975c | 136667 | superseded | |
| 2026-12-08 | 01-et_house_5_int_v19-61e82334.json | 83524fb81c52d8e01f4cab43b913068a683c1afad1dbe751d45dcd7723f8b1d5 | 135531 | authoritative | |
| 2026-12-09 | 00-et_house_1_int_v52-9abd231a-404fa499.json | 098a0c443941eb139861f4cdded37dd59f3eb1ed387e16d715ddbd81997145a8 | 112784 | accepted on the rig, not imported | cut on mesh v45 `9abd231a` 277040 B, which is not the mesh in the tree. Gate 281 checks 0 failures against v45; walk 19/19 at a 0.15 vertical tolerance with every stair leg started from the foot of its own tread; guard STOPPED y_delta -0.0000; door leg 0.33932 walked at (1.7443, 0.4637, 1.4727) against 0.337847 declared. Three declaration defects: `gf` aims at y 0.2600 where the floor is the first tread and the walker ends 0.1457 above it, taking 241 frames against 65 in v50; `land` climbs 0.1945 while typed flat; the door leg snaps up 0.1767 at (1.7251, 0.4441, 1.2650) on a leg the file calls flat |
