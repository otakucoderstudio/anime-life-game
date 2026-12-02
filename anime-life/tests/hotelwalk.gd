extends SceneTree
# H6 hotel collider test: ray down at stair flights and floors, prints PASS/FAIL per check; renders /downloads/ln_<tag>_hN.png via SHOTS-like fixed views
func _initialize():
	var tag := OS.get_environment("TAG"); if tag == "": tag = "x"
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	var p = m.player
	p.teleport(Vector3(99, 1.0, -190)); p.yaw = PI; p.pitch = 0.0
	for i in 20: await physics_frame
	var sh = m.get_node("FarField/SeaHotel") if m.has_node("FarField/SeaHotel") else null
	if sh != null:
		print("HOTEL chunks=", sh.chunks.keys())
		var ss := root.world_3d.direct_space_state
		var org := Vector3(99, 0, -172)
		var fails := 0
		for s in sh.doc.stairs_runs:
			for f in s.flights:
				if f.has("landing"): continue
				var st := Vector3(f.start[0], f.start[1], f.start[2]); var d := Vector3(f.direction[0], f.direction[1], f.direction[2])
				for k in [0.15, 0.5, 0.85]:
					var pt: Vector3 = st + d * (f.steps * s.tread * k)
					var want: float = st.y + f.steps * s.riser * k
					var q := PhysicsRayQueryParameters3D.create(org + Vector3(pt.x, want + 0.6, pt.z), org + Vector3(pt.x, want - 1.5, pt.z))
					var h := ss.intersect_ray(q)
					var gy: float = h.position.y - org.y if h.size() > 0 else -99.0
					var ok: bool = absf(gy - want) < 0.12
					if not ok: fails += 1
					print("STAIR ", s.id, " k=", k, " want=", snappedf(want, 0.01), " got=", snappedf(gy, 0.01), " ", "PASS" if ok else "FAIL")
		for li in sh.doc.levels_slab_top_y.size():
			var y: float = sh.doc.levels_slab_top_y[li]
			var q2 := PhysicsRayQueryParameters3D.create(org + Vector3(6, y + 0.8, 1.0), org + Vector3(6, y - 1.0, 1.0))
			var h2 := ss.intersect_ray(q2); var gy2: float = h2.position.y - org.y if h2.size() > 0 else -99.0
			print("FLOOR L", li, " want=", y, " got=", snappedf(gy2, 0.01), " ", "PASS" if absf(gy2 - y) < 0.1 else "FAIL")
		print("STAIR FAILS=", fails)
	var o := Vector3(99, 0, -172)
	var shots := [["h1", Vector3(99, 1.8, -190), 0.0, 0.0], ["h2", Vector3(115, 2.5, -188), 0.0, 0.0], ["h3", Vector3(82, 2.0, -190), 0.0, 0.0], ["h4", Vector3(99, 1.6, -183), 0.0, 0.0]]
	for s in shots:
		p.teleport(s[1]); p.yaw = PI + deg_to_rad(s[2]) + (0.0 if s[1].x == 99.0 else (0.45 if s[1].x > 99.0 else -0.45)); p.pitch = s[3]
		for i in 4: await physics_frame
		for i in 8: await process_frame
		root.get_viewport().get_texture().get_image().save_png("/downloads/ln_%s_%s.png" % [tag, s[0]])
	quit()
