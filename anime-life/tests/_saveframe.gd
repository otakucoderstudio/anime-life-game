# A FRAME FROM A FRESH START AND A FRAME FROM A RESUMED ONE, same camera rule: the game's own player camera, standing where
# the save put the player. The point is not a pixel diff - the two states are different on purpose - it is that a resumed
# town looks like the same town and not like a broken load.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 90: await process_frame
	for n in root.find_children("*", "CanvasLayer", true, false): (n as CanvasLayer).visible = false
	for i: int in 10: await process_frame
	await RenderingServer.frame_post_draw
	var tag := OS.get_environment("AL_TAG")
	if tag == "": tag = "state"
	root.get_viewport().get_texture().get_image().save_png("/tmp/save_%s.png" % tag)
	var p: Vector3 = m.player.global_position
	print("SAVEFRAME %s balance=%d hour=%.2f pos=(%.1f, %.1f, %.1f)" % [tag, m.mission.balance, m.daynight.hour, p.x, p.y, p.z])
	quit(0)
