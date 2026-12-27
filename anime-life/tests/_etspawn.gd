extends SceneTree
# WHAT DOES THE GAME ITSELF SAY ABOUT EACH EAST TOWN HOUSE'S SPAWN AND DOOR? One run, the builder's own lines.
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 12: await process_frame
	quit(0)
