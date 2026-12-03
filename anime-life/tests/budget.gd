extends SceneTree
# Budget test: loads the district, measures draw calls and triangles at fixed spots, fails (exit 1) when over budget.
# Run: godot --path anime-life -s res://tests/budget.gd   (software renderer is fine, numbers are renderer independent)
# Phone budget (Economy tier, the phone default) is 100 draws / 250k tris. Balanced is an optional higher tier at 130 / 250k, High at 132 / 250k.
const MAX_PRIMS := 250000
func _initialize():
	var m = load("res://world/main.tscn").instantiate()
	root.add_child(m)
	for i in 5: await process_frame
	var spots := {"spawn": Vector3(0, 0.1, 0), "mid": Vector3(0, 0.1, -45), "avenue2": Vector3(0, 0.1, -95), "west": Vector3(-70, 0.1, -60), "alley_x": Vector3(-35, 0.1, 56), "alley_z": Vector3(-45, 0.1, 100), "alley_e": Vector3(35, 0.1, 150), "inf_w": Vector3(-290, 0.1, 40), "inf_w2": Vector3(-290, 0.1, -80), "inf_e": Vector3(-170, 0.1, -20), "inf_e2": Vector3(-170, 0.1, -95),
		"mall": Vector3(146, 0.1, -30), "mall_in": Vector3(146, 0.6, -60), "ave_e": Vector3(200, 0.1, -38.75), "street_e": Vector3(176, 0.1, -110)}
	var fail := false
	var _tier := int(root.get_node("Quality").tier)
	var MAX_DRAWS := 100 if _tier == 0 else (132 if _tier == 2 else 130)   # High 132: the bus-finder label (#130) and the parked car (#133) cost 3 draws; limit raised on Main's instruction (11:04 PM Dec 1)
	for k in spots:
		m.player.global_position = spots[k]
		m.player.set_physics_process(true)
		for i in 6: await process_frame
		var rs := RenderingServer
		var d: int = rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var p: int = rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		var ok := d <= MAX_DRAWS and p <= MAX_PRIMS
		if not ok: fail = true
		print("BUDGET %-8s draws=%d prims=%d %s" % [k, d, p, "OK" if ok else "OVER"])
	quit(1 if fail else 0)
