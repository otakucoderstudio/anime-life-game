extends SceneTree
# A REAL OFFICE LOT, not a directly built room: G2 is tower_g_20m_v1_4, band 20, layout office.
#   xvfb-run -a godot --path . --fixed-fps 60 -s tests/_g2ceil.gd
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 8: await process_frame
	var si = m.find_child("ShellInstaller", true, false)
	if si == null: print("G2CEIL no ShellInstaller"); quit(1); return
	var dr: Dictionary = {}
	var lay := ""
	for e in si.plan:
		if String(e.l.id) != "G2": continue
		lay = String(e.layout)
		dr = si.door_for(e)
		var hz_room: float = float(si.spec_for(e).hz)
		var inner: float = float(e.l.get("_inner_front", float(e.l.cz) - 3.85))
		dr["org"] = [float(e.l.cx), 0.0, inner + hz_room]
		dr["threshold"] = float(e.l.get("_threshold", 0.0))
		dr["floor_out"] = inner - (float(e.l.cz) + float(si._tower_door(String(e.tower)).get("z", -4.15)))
		dr["yaw"] = deg_to_rad(float(e.rot))
	if dr.is_empty(): print("G2CEIL no G2 door"); quit(1); return
	print("G2CEIL lot G2 layout %s" % lay)
	m._enter_seamless(dr)
	for i: int in 2: await process_frame
	var it = m.interior
	if it == null: print("G2CEIL no interior"); quit(1); return
	var lt := ""
	for c in it.get_children():
		if c is OmniLight3D: lt = "omni at local y %.4f" % (c as OmniLight3D).position.y
	print("G2CEIL delivered %s | %s" % [str(it.delivered_room), lt])
	var cam := Camera3D.new()
	cam.global_position = it.to_global(Vector3(0.0, 1.6, -1.0))
	cam.rotation = Vector3(0.0, it.global_rotation.y + PI, 0.0)
	cam.fov = 70
	root.add_child(cam); cam.current = true
	for i: int in 5: await process_frame
	root.get_texture().get_image().save_png(OS.get_environment("SHOT") if OS.get_environment("SHOT") != "" else "/tmp/g2_room.png")
	print("G2CEIL saved %s" % (OS.get_environment("SHOT") if OS.get_environment("SHOT") != "" else "/tmp/g2_room.png"))
	quit(0)
