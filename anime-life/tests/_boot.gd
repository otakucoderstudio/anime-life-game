extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 90: await process_frame
	print("BOOT ok, player at ", m.player.global_position)
	quit(0)
