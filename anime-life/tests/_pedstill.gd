# A STILL OF THE STREET WITH ITS RESIDENTS, in one drawn frame.
#   AL_HOUR=8 AL_TIER=3 xvfb-run -a godot --path . --fixed-fps 60 -s tests/_pedstill.gd
#
# WHY IT IS SHAPED LIKE THIS. Measured Dec 15, and it is worth not rediscovering the expensive way:
# a drawn frame costs about 4 s in this environment, while a headless --disable-render-loop run builds
# the same world in about 10 s. So a 24-frame settle is roughly 100 s before the world is even built,
# and every earlier attempt at this still was killed at the 100 s limit with the image still in front
# of it. Hence: 8 frames to let the world settle, 2 after the camera is placed, one frame_post_draw,
# save. About 40 s end to end. Fewer settle frames and the district is still being built.
# Two other things that cost time to find: the phone HUD is a set of CanvasLayers and it lands in shot
# unless it is hidden (the loop below), and an invalid cast inside _initialize aborts the script before
# the save with no image and nothing in a filtered log - so nothing here casts what it has not checked.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 8: await process_frame
	var hour := 8.0
	if OS.get_environment("AL_STILL_HOUR") != "": hour = float(OS.get_environment("AL_STILL_HOUR"))
	if m.daynight != null:
		m.daynight.hour = hour
		m.daynight.hour_seconds = 1.0e9   # freeze the clock: a still must not drift between the two frames
		m.daynight.apply()
	var ped = m.get_node_or_null("Pedestrians")
	if ped != null and ped.get("peds") != null: print("PEDSTILL live %d" % ped.peds.size())
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.global_position = Vector3(7.2, 1.58, -2.0)      # on the pavement, eye height, facing down the block
	cam.look_at(Vector3(10.2, 1.05, -20.0), Vector3.UP)
	cam.current = true
	# NO HUD: the touch pad, the quality label and the button row are the phone's UI, not the street.
	for n in root.find_children("*", "CanvasLayer", true, false): (n as CanvasLayer).visible = false
	for i: int in 2: await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	if img == null: print("PEDSTILL no image"); quit(1); return
	var out := "/tmp/ped_still.png"
	if OS.get_environment("AL_STILL_OUT") != "": out = OS.get_environment("AL_STILL_OUT")
	var err := img.save_png(out)
	print("PEDSTILL saved err=%d size=%dx%d path=%s" % [err, img.get_width(), img.get_height(), out])
	quit(0)
