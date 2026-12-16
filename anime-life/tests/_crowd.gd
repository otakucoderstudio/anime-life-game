# HOW MANY BODIES WALK AT 08:00, AND DOES EACH ONE ACTUALLY MOVE ALONG ITS PATH.
#   AL_HOUR=8 xvfb-run -a godot --path . --fixed-fps 60 --disable-render-loop -s tests/_crowd.gd
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var ped = m.get_node_or_null("Pedestrians")
	if ped == null: print("CROWD no Pedestrians"); quit(1); return
	print("CROWD hour %.2f, want() %d, slots %s, live %d" % [float(m.daynight.hour), ped.want(), str(ped.slots()), ped.peds.size()])
	var start := {}
	for p in ped.peds: start[int(p.slot)] = (p.node as Node3D).global_position
	for i: int in 600: await physics_frame
	# A CULLED BODY IS NOT A STUCK BODY. world/pedestrians.gd:283-290 skips every body beyond CULL (55 m from the
	# camera) entirely: not drawn, not posed, not moved. So the honest count is per body: culled, stuck, or walking.
	var stuck := 0
	var culled := 0
	var cam: Camera3D = root.get_viewport().get_camera_3d()
	var eye: Vector3 = cam.global_position if cam != null else Vector3.ZERO
	for p in ped.peds:
		var a: Vector3 = start.get(int(p.slot), Vector3.ZERO)
		var b: Vector3 = (p.node as Node3D).global_position
		var d := a.distance_to(b)
		var far: bool = cam != null and b.distance_to(eye) >= 55.0
		var bad: bool = (not far) and d < 0.5 and not bool(p.leaving)
		if bad: stuck += 1
		if far: culled += 1
		print("CROWD slot %d moved %.2f m, %.1f m from the camera  %s" % [int(p.slot), d, b.distance_to(eye), "CULLED" if far else ("STUCK" if bad else "walking")])
	print("CROWD %d bodies, %d walking, %d stuck, %d culled over 600 frames" % [ped.peds.size(), ped.peds.size() - stuck - culled, stuck, culled])
	quit(0 if stuck == 0 else 2)
