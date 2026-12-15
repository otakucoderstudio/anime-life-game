# STEADY-STATE FRAME COST on the shipping street: 150 rendered frames after a warm-up, mean and worst.
#   xvfb-run -a godot --path . -s tests/_frame.gd      (rendering ON; this is a frame cost, not a physics cost)
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 90: await process_frame
	var t0 := Time.get_ticks_usec(); var sum := 0.0; var worst := 0.0
	for i: int in 150:
		await process_frame
		var t1 := Time.get_ticks_usec(); var d := float(t1 - t0) / 1000.0; t0 = t1
		sum += d
		if d > worst: worst = d
	print("FRAME mean %.2f ms, worst %.2f ms over 150 frames" % [sum / 150.0, worst])
	quit(0)
