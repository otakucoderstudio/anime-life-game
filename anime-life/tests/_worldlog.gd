# Builds the world and prints its own build log, then quits. No rendering, no simulation: for reading what the
# installer actually built (thresholds, stoops, lots held) without a 60-second frame pass.
#   xvfb-run -a godot --path . --fixed-fps 60 --disable-render-loop -s tests/_worldlog.gd
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 240: await physics_frame
	print("WORLDLOG ready")
	quit(0)
