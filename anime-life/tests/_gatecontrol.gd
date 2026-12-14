extends Node
# GATE CONTROL, with the real player. For every door in m.doors plus lot plan[0]'s shell trigger put back by hand, teleports
# the player next to it, reads whether the Open prompt shows, presses Open and reports whether the player ends up inside.
# Expected: every shell trigger the gate removed is absent from m.doors; the hand-restored one is offered AND entered.
# KNOWN LIMITS when run in a minimal project: ordinary shop doors are offered but do not enter unless their interior GLBs are
# present (missing assets, not code), and with no ground collider the player sits at y -3.08 at the shell door; the prompt and
# entry still fire, so read that y as a harness artefact.
func _ready():
	var m: Node3D = load("res://world/main.tscn").instantiate()
	add_child(m)
	for i in 10: await get_tree().physics_frame
	print("DBG doors=%d player=%s fly=%s sitting=%s" % [m.doors.size(), str(m.player), str(m.player.fly), str(m.player.sitting)])
	var inst = m.get("district").get_node_or_null("ShellInstaller")
	var e = inst.plan[0]
	var d2: Dictionary = inst.door_for(e)
	print("DBG shell door ",d2, " tower door ", e.door)
	m.doors.append(d2)
	for dr in m.doors:
		var p := Vector3(dr.p[0], 0.0, dr.p[2])
		var ret := Vector3(dr.ret[0], 0.0, dr.ret[2]) if dr.has("ret") else p + Vector3(0,0,3)
		var out := (ret - p); out.y = 0; out = out.normalized()
		m.player.teleport(p + out * 0.9 + Vector3(0, 0.1, 0))
		for i in 30: await get_tree().physics_frame
		var shown: bool = m.player.touch.obtn.visible
		m.player.touch._open = true
		for i in 60: await get_tree().physics_frame
		print("DBG kind=%s offered=%s entered=%s inside=%s" % [String(dr.kind), str(shown), str(String(m.inside_kind) != ""), String(m.inside_kind)])
		if String(m.inside_kind) != "":
			m.exit_interior()
			for i in 10: await get_tree().physics_frame
		m.player.touch._open = false
	get_tree().quit(0)
