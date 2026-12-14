# H4 ENTRY WALK. Walks the house-4 route from design's own review record, in a room built from the BAKED-OPEN variant.
#
#   xvfb-run -a -s '-screen 0 320x240x24' godot --path anime-life --fixed-fps 60 --disable-render-loop \
#       -s tests/_h4entry.gd
#
# --disable-render-loop IS NOT OPTIONAL (the same finding as tests/_h2route.gd): without it every frame goes through
# llvmpipe and a walk of this length outlives the sandbox's execution window, so the run dies before it prints and the
# next reader blames the physics. --headless is not the substitute either: the dummy renderer leaves
# create_trimesh_collision with nothing to build against, the room gets no colliders, and every walk fails.
#
# WHAT THIS HARNESS IS FOR, AND WHAT IT IS NOT.
# It answers one question: with the front door leaf authored open, does a player walking design's own route samples
# get from the door into the room and along the whole route? It is an ENTRY harness.
#   * THE BAKED-OPEN VARIANT IS A DIAGNOSTIC POSE, NOT A MOVING-LEAF CHECK. Nothing here rotates a node, tweens a leaf
#     or opens a door. A pass says the samples are walkable at the pose baked into this file. It says nothing about the
#     leaf moving, nothing about the closed pose, and nothing about what happens at any other leaf angle.
#   * THE SHIPPING EXIT AND THE INSTALLED RECORD STAY SEPARATE. The room here is built from the variant, so a result
#     from this harness is a result about the variant. The installed record and the shipped mesh are printed beside it,
#     with their own digests, and are not measured by this run. Do not quote one as the other.
#   * NOTHING RUNS UNTIL DESIGN RELEASES AN ENTRY RUN, and any result that is quoted must carry the build digest it was
#     produced on: set H4_BUILD_DIGEST to the build under test and the result line carries it; leave it unset and the
#     harness says out loud that the result is not quotable.
#
# THE TWO DESIGN FILES MUST BE IN THE TREE AND IMPORTED FIRST. This harness does not ship them and does not fetch them.
# Before an authorized run, place design's review record and the baked-open variant where the constants below point
# (or override H4_SPEC / H4_VARIANT), then run the editor once so the .glb gets its .import, exactly like every other
# model in this project. The digests are pinned: a file that is not the byte-for-byte one design released stops the run
# before a single frame is walked, because a walk of the wrong bytes is worse than no walk.
#
# WHAT IT READS. The route comes from the review record's clear_path.route.samples at run time (leg, x, y, z), so this
# tests the record the tree actually carries and needs no numbers pasted in. The room is the variant; everything else -
# collision boxes, walk surfaces, spawn, door trigger - comes from the project's own spec for the house, unchanged.
extends SceneTree

# Design's review record. Override with H4_SPEC.
const SPEC := "res://docs/hotaru/house-4-int/00-et_house_4_int-e456565a.json"
const SPEC_SHA := "4c8096b1cea01d664f581695df5882d452aa5bc19f27ec6d22927632e8d35466"
# Design's baked-open variant, the mesh this walk builds the room from. Override with H4_VARIANT.
const VARIANT := "res://docs/hotaru/house-4-int/02-et_house_4_int_v28_leafsplit_on_shipped_routeclear_door_west-910b30fe.glb"
const VARIANT_SHA := "910b30fe139b2080c1043a218408653dabeffc6a9b7ac65ede930a56f84d5fef"
const VARIANT_BYTES := 84780
# The installed record and the mesh the game ships. Printed, never walked here.
const INSTALLED := "res://data/east_town_v293/et_house_4_int.json"
const KIND := "et_house_4_int"
const SHIPPED_MESH := "res://assets/models/easttown/interiors/et_house_4_int.glb"

const DOOR_Z := -2.2305        # the door plane the route starts on; the entry leg crosses it
const TOL_H := 0.20            # horizontal tolerance to a sample, the value _h2route.gd uses
const TOL_Y := 0.40            # vertical tolerance; this house is one level at y 0.2600
const BUDGET := 9000           # physics frames; the route is 230 samples

func _identity(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null: return "MISSING"
	var n: int = f.get_length()
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	var left := n
	while left > 0:
		var chunk: PackedByteArray = f.get_buffer(mini(left, 65536))
		if chunk.is_empty(): break
		ctx.update(chunk); left -= chunk.size()
	f.close()
	return "%s bytes %d sha256 %s" % [path, n, ctx.finish().hex_encode()]

func _route(spec_path: String) -> Array:
	var f := FileAccess.open(spec_path, FileAccess.READ)
	if f == null:
		print("H4ENTRY cannot open %s" % spec_path); return []
	var d = JSON.parse_string(f.get_as_text())
	if d == null or not (d is Dictionary):
		print("H4ENTRY %s is not JSON" % spec_path); return []
	var room: String = String(d.keys()[0])
	var rt = d[room].get("clear_path", {}).get("route", {})
	var out := []
	for s in rt.get("samples", []):
		out.append(Vector3(float(s["x"]), float(s["y"]), float(s["z"])))
	return out

func _find_btn(n, txt):
	if n is Button and txt in String(n.text): return n
	for k in n.get_children():
		var r = _find_btn(k, txt)
		if r: return r
	return null

func _initialize() -> void:
	var spec_path: String = OS.get_environment("H4_SPEC") if OS.get_environment("H4_SPEC") != "" else SPEC
	var variant: String = OS.get_environment("H4_VARIANT") if OS.get_environment("H4_VARIANT") != "" else VARIANT
	var build: String = OS.get_environment("H4_BUILD_DIGEST")
	print("=== H4 ENTRY WALK - DIAGNOSTIC POSE ===")
	print("H4ENTRY engine %s" % String(Engine.get_version_info().get("string", "?")))
	print("H4ENTRY record  %s" % _identity(spec_path))
	print("H4ENTRY variant %s" % _identity(variant))
	print("H4ENTRY installed record %s" % _identity(INSTALLED))
	print("H4ENTRY shipped mesh   %s" % _identity(SHIPPED_MESH))

	# THE PINNED DIGESTS. Two files that look right can be the wrong bytes; a walk of the wrong bytes is worse than none.
	var si := _identity(spec_path)
	if not si.contains(SPEC_SHA):
		print("H4ENTRY STOP: the record at %s is not design's review record (%s)" % [spec_path, SPEC_SHA.substr(0, 8)])
		quit(2); return
	var vi := _identity(variant)
	if not vi.contains(VARIANT_SHA):
		print("H4ENTRY STOP: the variant at %s is not the baked-open file design released (%s)" % [variant, VARIANT_SHA.substr(0, 8)])
		quit(3); return
	if not vi.contains("bytes %d " % VARIANT_BYTES):
		print("H4ENTRY STOP: the variant is %d bytes, design released %d" % [FileAccess.open(variant, FileAccess.READ).get_length(), VARIANT_BYTES])
		quit(3); return
	if not ResourceLoader.exists(variant):
		print("H4ENTRY STOP: %s is in the tree but not imported - run the editor once before an authorized entry run" % variant)
		quit(4); return

	print("H4ENTRY POSE: this run walks the leaf AS BAKED OPEN. It does not move a leaf and says nothing about the closed pose.")
	var S := _route(spec_path)
	if S.is_empty():
		print("H4ENTRY STOP: the record carries no route samples"); quit(1); return
	print("H4ENTRY route samples %d, first (%.4f, %.4f, %.4f), last (%.4f, %.4f, %.4f)" % [S.size(), S[0].x, S[0].y, S[0].z, S[-1].x, S[-1].y, S[-1].z])

	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 40: await process_frame
	var ff = null
	for ch in m.get_children():
		if ch.has_method("et_specs"): ff = ch
	if ff == null:
		print("H4ENTRY STOP: no far field in the world"); quit(1); return
	ff._et_interior(3)
	var spec: Dictionary = ff.et_specs()[KIND]
	print("H4ENTRY spec would build from %s" % String(spec.get("glb", "?")))
	# THE ONLY OVERRIDE: the room mesh. Collision boxes, walk surfaces, spawn and the door trigger stay the project's.
	spec["glb"] = variant
	print("H4ENTRY room mesh OVERRIDDEN to the variant; every other spec field is the project's own")

	var dr := {}
	for d in ff.et_enter_doors:
		if String(d.kind) == KIND: dr = d; break
	if dr.is_empty():
		print("H4ENTRY STOP: the world offers no door trigger for %s" % KIND); quit(1); return
	var p = m.player
	p.teleport(Vector3(float(dr.ret[0]), 0.1, float(dr.ret[2])))
	for i: int in 20: await process_frame
	var b = _find_btn(root, "Enter")
	if b == null:
		print("H4ENTRY STOP: no Enter button at the door"); quit(1); return
	b.emit_signal("button_down")
	for i: int in 120: await process_frame
	var iv: Node3D = m.interior
	if iv == null:
		print("H4ENTRY STOP: the interior never built"); quit(1); return
	# WHAT THE ROOM ACTUALLY LOADED, AND THE LEAF NODE'S OWN BASIS. A variant that was not the file design released is the
	# one failure this harness cannot see in the walk itself, so the leaf node is printed as it stands in the built room.
	for mi in iv.find_children("*", "MeshInstance3D", true, false):
		if String(mi.name) == "leaf_front":
			print("H4ENTRY leaf_front basis %s origin %s" % [str((mi as MeshInstance3D).transform.basis), str((mi as MeshInstance3D).transform.origin)])

	p.teleport(iv.to_global(S[0]))
	for i: int in 25: await process_frame
	var i_cur := 0
	var maxy := 0.0
	var crossed_door := false
	var frames := 0
	var still := 0
	var last := Vector3.ZERO
	while i_cur < S.size() and frames < BUDGET:
		var aim: Vector3 = S[min(i_cur + 3, S.size() - 1)]
		var g: Vector3 = iv.to_local(p.global_position)
		maxy = maxf(maxy, g.y)
		if g.z > DOOR_Z + 0.30: crossed_door = true
		var dx: float = aim.x - g.x
		var dz: float = aim.z - g.z
		if Vector2(dx, dz).length() > 0.02: p.yaw = atan2(-dx, -dz)
		Input.action_press("ui_up")
		await physics_frame
		frames += 1
		g = iv.to_local(p.global_position)
		var t: Vector3 = S[i_cur]
		if Vector2(t.x - g.x, t.z - g.z).length() < TOL_H and absf(g.y - t.y) < TOL_Y:
			i_cur += 1
			still = 0
		else:
			still = still + 1 if (g - last).length() < 0.001 else 0
			last = g
			if still > 300: break
	Input.action_release("ui_up")
	var f2: Vector3 = iv.to_local(p.global_position)
	var ok: bool = i_cur >= S.size() and crossed_door
	print("H4ENTRY samples=%d/%d frames=%d final=(%.4f,%.4f,%.4f) max_y=%.4f crossed_door=%s %s" % [i_cur, S.size(), frames, f2.x, f2.y, f2.z, maxy, str(crossed_door), "PASS" if ok else "FAIL"])
	print("H4ENTRY this result is about the VARIANT %s at the baked-open pose. It is not a result about the installed record or the shipped mesh." % VARIANT_SHA.substr(0, 8))
	if build == "":
		print("H4ENTRY BUILD NOT PINNED - this result must not be quoted as an authorized entry run")
	else:
		print("H4ENTRY BUILD %s" % build)
	quit(0 if ok else 1)
