# THE THREE KITS NOBODY HAS LOOKED AT. The PR says kits 1, 3 and 4 build with floor 0.5000 but were never
# rendered. This renders them, from inside, at the same eye height and the same two metres in.
extends SceneTree
func _shot(p: String) -> void:
	for i: int in 4: await process_frame
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_png(p)
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p = m.player
	var doors: Array = m.get("doors")
	var want := {"et_house_2_int": "seam_kit1.png", "et_house_4_int": "seam_kit3.png", "et_house_5_int": "seam_kit4.png"}
	var done := {}
	for dr in doors:
		var k := String(dr.get("kind", ""))
		if not want.has(k) or done.has(k): continue
		done[k] = true
		var org := Vector3(float(dr.org[0]), 0.0, float(dr.org[2]))
		m.call("_prebuild_seamless", dr)
		m.call("_enter_seamless", dr)
		for i: int in 12: await process_frame
		p.teleport(org + Vector3(0, 0.6, 0.9))
		p.yaw = 0.0
		for i: int in 12: await process_frame
		await _shot("/downloads/" + String(want[k]))
		print("KITROOM %-16s org %s yaw %.4f  inside '%s'  y %.4f  children %d" % [k, str(org), float(dr.yaw), String(m.inside_kind), p.global_position.y, (m.get("interior") as Node).get_child_count()])
		m.call("exit_interior")
		for i: int in 8: await process_frame
	quit(0)
