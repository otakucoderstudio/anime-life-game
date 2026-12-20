# A ROOM AS A PLAYER SEES IT. Same instrument as the phone shop, for any room: what is in it, what contains the camera, which
# way the keeper faces, and three frames from places a player stands. AL_KIND picks the room.
extends SceneTree

func _shot(p: String) -> void:
	for i: int in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)

func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 100: await process_frame
	var ms = m.mission
	var kind := OS.get_environment("AL_KIND")
	if kind == "": kind = "phone"
	var ret := Vector3(0.0, 0.0, 3.0)
	for d in m.doors:
		if String(d.get("kind", "")) == kind and d.has("ret"):
			ret = Vector3(float(d.ret[0]), float(d.ret[1]), float(d.ret[2])); break
	await m._enter_fade(kind, ret)
	for i: int in 20: await process_frame
	var room: Node3D = m.interior
	var sp: Dictionary = m.interior_specs[kind]
	print("ROOM spec hx=%s hz=%s door_x=%s" % [str(sp.get("hx")), str(sp.get("hz")), str(sp.get("door_x"))])
	print("ROOM spawn=%s keeper_at=%s" % [str(m.player.global_position), str(ms.keepers[kind]["node"].global_position)])
	var kn: Node3D = ms.keepers[kind]["node"]
	print("ROOM keeper yaw=%.2f forward=%s" % [kn.rotation.y, str(-kn.global_transform.basis.z)])
	var origin: Vector3 = room.global_position
	# every mesh in the room, in room-local coordinates, biggest first
	var rows: Array = []
	for n in room.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null: continue
		var ab: AABB = mi.global_transform * mi.get_aabb()
		var c: Vector3 = ab.get_center() - origin
		rows.append({"name": String(mi.name), "c": c, "size": ab.size, "vol": ab.size.x * ab.size.y * ab.size.z})
	rows.sort_custom(func(a, b): return a["vol"] > b["vol"])
	for i in int(min(14, rows.size())):
		var r: Dictionary = rows[i]
		print("ROOM mesh %-24s local_c=(%.1f, %.1f, %.1f) size=(%.1f, %.1f, %.1f)" % [r["name"], r["c"].x, r["c"].y, r["c"].z, r["size"].x, r["size"].y, r["size"].z])
	# which meshes contain the spawn point or the keeper
	var spawn_local: Vector3 = m.player.global_position - origin
	var kp_local: Vector3 = kn.global_position - origin
	for r in rows:
		var half: Vector3 = r["size"] * 0.5
		if (r["c"] - spawn_local).abs().x < half.x and (r["c"] - spawn_local).abs().y < half.y and (r["c"] - spawn_local).abs().z < half.z:
			print("ROOM CONTAINS SPAWN: %s" % r["name"])
		if (r["c"] - kp_local).abs().x < half.x and (r["c"] - kp_local).abs().y < half.y and (r["c"] - kp_local).abs().z < half.z:
			print("ROOM CONTAINS KEEPER: %s" % r["name"])
	# FRAMES. One from where the player lands walking in, one from the middle of the shop, one from beside the counter.
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 68.0
	var spots := [["entry", m.player.global_position, kn.global_position + Vector3(0, 1.4, 0)],
		["middle", origin + Vector3(0.0, 0.0, 1.2), kn.global_position + Vector3(0, 1.4, 0)],
		["counter", origin + Vector3(1.9, 0.0, 0.6), kn.global_position + Vector3(0, 1.3, 0)]]
	for s in spots:
		cam.global_position = s[1] + Vector3(0, 1.55, 0)
		cam.look_at(s[2], Vector3.UP)
		cam.current = true
		await _shot("/tmp/room_%s.png" % s[0])
	print("ROOM %s frames written zones_visible=%s" % [kind, str(m.zones.visible)])
	quit(0)
