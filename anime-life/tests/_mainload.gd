# main.tscn: how long to build, and how long the first frames take after it.
#   xvfb-run -a godot --path . --fixed-fps 60 --disable-render-loop -s tests/_mainload.gd
extends SceneTree
func _initialize() -> void:
	var t := Time.get_ticks_msec()
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	print("MAINLOAD built in %d ms" % (Time.get_ticks_msec() - t))
	var t2 := Time.get_ticks_msec()
	for i in 10:
		await process_frame
		print("MAINLOAD frame %d at %d ms" % [i, Time.get_ticks_msec() - t2])
	print("MAINLOAD 10 frames in %d ms" % (Time.get_ticks_msec() - t2))
	quit()
