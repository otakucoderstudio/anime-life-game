extends SceneTree
# Pavement pass: before/after from the game's own renderer, same three cameras as the street audit, tier pinned,
# day/night frozen, HUD hidden. Also prints the sidewalk mesh size, because this pass is vertex-only work.
var m
var cam: Camera3D
const VIEWS := [
	["eye", Vector3(9.6, 0.35 + 1.55, -8.0), Vector3(9.6, 1.2, -40.0)],
	["pave", Vector3(9.0, 0.35 + 1.55, -14.0), Vector3(9.6, 0.35, -19.0)],
	["kerb", Vector3(5.5, 1.2, -24.0), Vector3(8.5, 0.2, -30.0)],
]
func _initialize():
	var tag := OS.get_environment("AL_TAG")
	if tag == "": tag = "x"
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 14: await process_frame
	root.get_node("Quality").perf_overlay = false
	var dn = m.daynight
	dn.set_process(false); dn.set_physics_process(false)
	dn.hour = 16.0; dn.apply()
	var tch = m.get_node_or_null("Touch")
	if tch != null: tch.visible = false
	m.player.set_process(false); m.player.set_physics_process(false)
	var sw: Node = m.get_node_or_null("District/Sidewalks")
	if sw != null and (sw as MeshInstance3D).mesh != null:
		var mm: Mesh = (sw as MeshInstance3D).mesh
		print("SIDEWALKS verts=", mm.surface_get_array_len(0), " idx=", mm.surface_get_array_index_len(0))
	cam = Camera3D.new(); m.add_child(cam); cam.fov = 65.0; cam.current = true
	for v in VIEWS:
		cam.global_position = v[1]; cam.look_at(v[2], Vector3.UP)
		for k in 10: await process_frame
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png("res://pave_%s_%s.png" % [tag, String(v[0])])
		print("shot ", v[0])
	print("done")
	quit()
