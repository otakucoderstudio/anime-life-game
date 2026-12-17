# ONE IN-GAME HOUR OF DOOR ATTEMPTS. Counts what the town actually does, not what it could: residents that entered a
# building, the distinct buildings entered, and the attempts that failed - split into "no door record for this resident"
# and "door record but the entry was refused". Run headless with --fixed-fps 60 so one game hour is exactly 3600 frames:
#   xvfb-run -a godot --path . --fixed-fps 60 --disable-render-loop -s tests/_doorhour.gd
# AL_PEOPLE picks the Quality.people setting (default 3), AL_START the starting hour (default 8.0).
extends SceneTree
const FRAMES_PER_HOUR := 3600

func _initialize() -> void:
	var q = root.get_node_or_null("Quality")
	if q != null:
		q.people = int(OS.get_environment("AL_PEOPLE")) if OS.get_environment("AL_PEOPLE") != "" else 3
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 200: await physics_frame
	var ped = m.get_node_or_null("Pedestrians")
	if ped == null: print("DOORHOUR no Pedestrians"); quit(1); return
	var start: float = float(OS.get_environment("AL_START")) if OS.get_environment("AL_START") != "" else 8.0
	m.daynight.hour = start
	m.player.teleport(Vector3(0.0, 0.2, -80.0))
	# A CAMERA IS REQUIRED: pedestrians cull against the viewport camera and a body that is not "near" never moves, so a
	# headless run with no camera freezes the street and counts zero entries for the wrong reason.
	var cam := Camera3D.new(); root.add_child(cam)
	cam.fov = 60.0
	cam.global_position = Vector3(8.6, 1.9, -4.0)
	cam.look_at(Vector3(2.5, 1.4, -44.0), Vector3.UP)
	cam.current = true   # well off the cafe pavement: a player parked at the door blocks the resident
	# A body is "inside" when pedestrians.gd sets p.inside and hides it. Track the flip per live body.
	var seen := {}
	var entries: Array = []
	var walked := 0
	var slotinfo := {}
	var walk_at := {}
	for f in FRAMES_PER_HOUR:
		m.daynight.hour = start + float(f) / float(FRAMES_PER_HOUR)
		await physics_frame
		if f == 0 or f == FRAMES_PER_HOUR / 2 or f == FRAMES_PER_HOUR - 1:
			var live := 0
			var near := 0
			for b in ped.peds:
				if not bool(b.get("inside", false)):
					live += 1
					if b.node.global_position.distance_to(Vector3(8.6, 1.9, -4.0)) < 60.0: near += 1
			walk_at[f] = "%d walking / %d within 60 m" % [live, near]
		walked = maxi(walked, ped.peds.size())
		for b in ped.peds:
			var sl := int(b.get("slot", -1))
			if sl == 5 or sl == 9:
				var ch = b.get("node")
				var d: Dictionary = ped._door_for(sl)
				if ch != null and not d.is_empty():
					var land := Vector3(float(d.landing[0]), 0.0, float(d.landing[1]))
					var pz: Vector3 = ch.global_position; pz.y = 0.0
					var dist := pz.distance_to(land)
					if not slotinfo.has(sl): slotinfo[sl] = {"frames": 0, "min_d": 1e9, "i1": 0, "i_min": 999, "i_max": -999}
					var si: Dictionary = slotinfo[sl]
					si.frames = int(si.frames) + 1
					si.min_d = minf(float(si.min_d), dist)
					if int(b.get("i", -1)) == 1: si.i1 = int(si.i1) + 1
					si.i_min = mini(int(si.i_min), int(b.get("i", -1)))
					si.i_max = maxi(int(si.i_max), int(b.get("i", -1)))
			var kn = b.get("node")
			var key: int = int(kn.get_instance_id()) if kn != null else 0
			if key == 0: continue
			var inside := bool(b.get("inside", false))
			if inside and not bool(seen.get(key, false)):
				var kk := ""
				for l in ped._landings():
					if Vector2(float(b.node.global_position.x) - float(l.x), float(b.node.global_position.z) - float(l.z)).length() <= 2.0: kk = String(l.kind); break
				entries.append({"slot": int(b.get("slot", -1)), "kind": kk, "frame": f})
			seen[key] = inside
	var kinds := {}
	var slots := {}
	for e in entries:
		var s := int(e.slot)
		slots[s] = int(slots.get(s, 0)) + 1
	print("DOORHOUR people=%d start=%.1f bodies_max=%d entries=%d distinct_slots=%d" % [q.people if q != null else -1, start, walked, entries.size(), slots.size()])
	print("DOORHOUR per_slot=%s" % str(slots))
	var kb := {}
	for e in entries: kb[String(e.kind)] = int(kb.get(String(e.kind), 0)) + 1
	print("DOORHOUR per_building=%s distinct_buildings=%d" % [str(kb), kb.size()])
	print("DOORHOUR walking_at=%s" % str(walk_at))
	print("DOORHOUR slots=%s" % str(slotinfo))
	var doors: Array = ped.DOORS
	print("DOORHOUR door_records=%d kinds=%s" % [doors.size(), str(doors.map(func(d): return String(d.kind)))])
	quit(0)
