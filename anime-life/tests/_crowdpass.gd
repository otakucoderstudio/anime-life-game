# DO TWO RESIDENTS WALK THROUGH EACH OTHER. Runs the street at a fixed hour and counts, per frame, how many pairs of bodies
# are closer than a body width. No avoidance exists in world/pedestrians.gd, so overlapping paths can put two people in
# the same place.
extends SceneTree
const MIN_SEP := 0.60   # a body is about 0.54 m wide; closer than this and they interpenetrate
func _initialize() -> void:
	var q = root.get_node_or_null("Quality")
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 300: await physics_frame
	var ped = m.get_node_or_null("Pedestrians")
	if ped == null: print("PASS no Pedestrians"); quit(1); return
	q.people = 3
	m.daynight.hour = 8.0
	for i: int in 1200:
		m.daynight.hour = 8.0
		await physics_frame
		if ped.peds.size() == 8: break
	print("PASS hour %.2f, live %d, slots %s" % [float(m.daynight.hour), ped.peds.size(), str(ped.slots())])
	var frames := 600
	var worst := 1e9
	var worst_pair := ""
	var hits := 0
	for f in frames:
		m.daynight.hour = 8.0
		await physics_frame
		var ps: Array = ped.peds
		var any := false
		for i in range(ps.size()):
			for j in range(i + 1, ps.size()):
				var a: Node3D = ps[i].node
				var b: Node3D = ps[j].node
				if not a.visible or not b.visible: continue
				var d: float = a.global_position.distance_to(b.global_position)
				if d < worst:
					worst = d
					worst_pair = "slots %d and %d" % [int(ps[i].slot), int(ps[j].slot)]
				if d < MIN_SEP: any = true
		if any: hits += 1
	print("PASS %d of %d frames had a pair closer than %.2f m; closest approach %.3f m (%s)" % [hits, frames, MIN_SEP, worst, worst_pair])
	quit(0)
