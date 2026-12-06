extends SceneTree
# Light pool decals: does every one land on the surface it belongs to, and does it read as light rather than as a grey disc?
# Two frames from standing eye height, one at the counter, one at a table, plus the decal mesh's own bounds.
# Run: xvfb-run -a -s "-screen 0 1280x720x24" /tmp/Godot_v4.3-stable_linux.x86_64 --path . -s tests/poolshot.gd
const SHOTS := [
	["counter", Vector3(-1.0, 1.43, -0.6), Vector3(-1.0, 1.00, 2.0)],
	["tables", Vector3(-1.6, 1.43, -0.9), Vector3(-1.2, 0.75, -1.6)],
]
var m
var room
var org: Vector3

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	root.get_node("Quality").perf_overlay = false
	m._enter_fade("cafe", Vector3(0, 0.1, 0))
	for i in 30: await process_frame
	room = m.interior
	org = room.global_position
	var pd = room.get_node_or_null("PoolDecals")
	if pd == null:
		print("NO POOL NODE"); quit(); return
	var mi = pd.get_node_or_null("PoolDecals") as MeshInstance3D
	if mi == null:
		print("NO MESH"); quit(); return
	var aabb: AABB = mi.get_aabb()
	print("decal mesh tris=", mi.mesh.surface_get_array_len(0) / 3, " aabb y ", "%.3f" % aabb.position.y, "..", "%.3f" % aabb.end.y,
		" x ", "%.2f" % aabb.position.x, "..", "%.2f" % aabb.end.x, " z ", "%.2f" % aabb.position.z, "..", "%.2f" % aabb.end.z)
	var mat := mi.material_override as StandardMaterial3D
	print("material transparency=", mat.transparency, " cull=", mat.cull_mode, " depth_draw=", mat.depth_draw_mode,
		" alpha=", "%.2f" % mat.albedo_color.a, " tex=", mat.albedo_texture.resource_path if mat.albedo_texture != null else "NULL")
	m.player.set_process(false); m.player.set_physics_process(false)
	var cam := Camera3D.new(); cam.fov = 60.0; room.add_child(cam); cam.current = true
	for s in SHOTS:
		cam.global_position = org + s[1]
		cam.look_at(org + s[2], Vector3.UP)
		for k in 8: await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("res://pool_" + s[0] + ".png")
	print("done")
	quit()
