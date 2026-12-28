# WHERE IS KIT 0'S ROOM, RIGHT NOW, IN A RUNNING WORLD? Prints every interior the world has built and where it stands,
# and says whether the room's own GLB resolves - which is the reason the first version of this probe read nothing.
extends SceneTree
func _initialize() -> void:
	var p := "res://assets/models/easttown/interiors/et_house_1_int.glb"
	print("KIT0ROOM2 ResourceLoader.exists(%s) = %s" % [p, str(ResourceLoader.exists(p))])
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 90: await process_frame
	var found := 0
	for n in m.find_children("*", "", true, false):
		var sc = n.get_script()
		if sc != null and String(sc.resource_path).ends_with("interior.gd"):
			found += 1
			var k := ""
			if "kind" in n: k = String(n.kind)
			print("KIT0ROOM2 interior %s at %s  kind=%s" % [str(n.name), str(n.global_position), k])
	print("KIT0ROOM2 %d interior nodes found" % found)
	if m.has_method("_standing_room"):
		pass
	quit()
