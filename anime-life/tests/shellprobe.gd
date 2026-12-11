extends SceneTree
# SHELL INSTALLATION, checked on the real district: a shell bound to every generated lot, and an entry trigger at each tower's
# modelled doorway. The check that matters is geometric - the trigger has to land on the lot's street edge, where the painted
# door is, not somewhere in the middle of the block.
var m
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 30: await process_frame
	var d = m.district
	var inst = d.get_node_or_null("ShellInstaller")
	print("SHELLPROBE lots=%d doors=%d layouts=%s" % [d.shell_lots.size(), d.shell_doors.size(), str(d.shell_specs.keys())])
	if inst == null: print("SHELLPROBE no installer"); quit(); return
	var on_edge := 0; var measured := 0
	for e in inst.plan:
		if bool(e.door.measured): measured += 1
	for i in inst.plan.size():
		var e = inst.plan[i]
		var dr: Dictionary = d.shell_doors[i]
		var l: Dictionary = e.l
		var px := float(dr.p[0]); var pz := float(dr.p[2])
		var dx: float = minf(absf(px - float(l.x0)), absf(px - float(l.x1)))
		var dz: float = minf(absf(pz - float(l.z0)), absf(pz - float(l.z1)))
		if minf(dx, dz) < 1.2: on_edge += 1
	print("SHELLPROBE doorways measured from the tower mesh: %d of %d" % [measured, inst.plan.size()])
	print("SHELLPROBE triggers within 1.2 m of a lot edge: %d of %d" % [on_edge, inst.plan.size()])
	for i in mini(6, inst.plan.size()):
		var e = inst.plan[i]
		var dr: Dictionary = d.shell_doors[i]
		print("  %s h=%.0f shell=%s pal=%d layout=%s rot=%d door_local=(%.2f,%.2f) face=%d -> world=(%.2f,%.2f) ret=(%.2f,%.2f) asset=%s" % [
			String(e.l.id), float(e.l.height), e.shell, e.palette, e.layout, int(e.rot),
			float(e.door.x), float(e.door.z), int(e.door.face), dr.p[0], dr.p[2], dr.ret[0], dr.ret[2],
			"ready" if bool(e.ready) else "waiting"])
	var bad := 0
	for i in range(1, inst.plan.size()):
		var a = inst.plan[i - 1]; var b = inst.plan[i]
		if String(a.shell) == String(b.shell) and int(a.palette) == int(b.palette) \
				and absf(float(a.l.cx) - float(b.l.cx)) < 22.0 and absf(float(a.l.cz) - float(b.l.cz)) < 22.0: bad += 1
	print("SHELLPROBE adjacent clashes=%d (must be 0)" % bad)
	for k in d.shell_specs: print("  SPEC %s hx=%.1f hz=%.1f shell=%s asset=%s" % [k, d.shell_specs[k].hx, d.shell_specs[k].hz, d.shell_specs[k].shell, d.shell_specs[k].shell_asset])
	print("SHELLPROBE main doors=%d interior_specs=%d" % [m.doors.size(), m.interior_specs.size()])
	quit()
