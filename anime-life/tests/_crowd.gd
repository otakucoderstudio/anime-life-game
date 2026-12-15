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
	var stuck := 0
	for p in ped.peds:
		var a: Vector3 = start.get(int(p.slot), Vector3.ZERO)
		var b: Vector3 = (p.node as Node3D).global_position
		var d := a.distance_to(b)
		var bad: bool = d < 0.5 and not bool(p.leaving)
		if bad: stuck += 1
		print("CROWD slot %d %s moved %.2f m  %s" % [int(p.slot), String(p.model) if p.has("model") else "", d, "STUCK" if bad else "walking"])
	print("CROWD %d bodies, %d stuck over 600 frames" % [ped.peds.size(), stuck])
	quit(0 if stuck == 0 else 2)
