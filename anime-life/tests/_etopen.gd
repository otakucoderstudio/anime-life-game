# WHICH EAST TOWN HOUSES ARE OPEN, AND WHY NOT. _et_open(kit) needs spawn_proven on the kit's spec. This prints every
# kit's spec and that flag, then the door triggers the game built by itself - the only record of what a player can
# actually enter.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var ff = m.get("far_field")
	var specs: Dictionary = ff.call("et_specs")
	for k in specs:
		var sp: Dictionary = specs[k]
		print("ETOPEN kit '%s' spawn_proven %s  keys %s" % [String(k), str(sp.get("spawn_proven", false)), str(sp.keys())])
	var ed: Array = ff.get("et_enter_doors")
	print("ETOPEN et_enter_doors %d" % ed.size())
	for d in ed:
		var dd := d as Dictionary
		print("ETOPEN   kind '%s' p %s org %s" % [String(dd.get("kind","")), str(dd.get("p","-")), str(dd.get("org","-"))])
	quit()
