extends SceneTree
# Far-field check: build stats, walk the player to each district, count draws/prims per spot.
func _initialize() -> void:
	var main = load("res://world/main.tscn").instantiate()
	root.add_child(main)
	await process_frame; await process_frame
	var ff = main.far_field
	print("FAR stats ", ff.stats)
	var spots := {"core": Vector3(0,0.1,0), "hotelA": Vector3(-46,0.1,-150), "hotelB": Vector3(99,0.1,-150), "pier": Vector3(-80,0.1,-184), "ferris": Vector3(286,0.1,-130),
		"oldtown": Vector3(40,0.1,100), "informal": Vector3(-200,0.1,0), "east": Vector3(330,0.1,-60), "corp": Vector3(170,0.1,-100), "prison": Vector3(-50,0.1,172), "military": Vector3(-175,0.1,100), "airport": Vector3(320,0.1,120)}
	for k in spots:
		main.player.global_position = spots[k]
		for i in 6: await process_frame
		await process_frame; await process_frame
		var vp := root.get_viewport()
		print("FAR ", k, " draws=", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)), " prims=", int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)), " y=", snapped(main.player.global_position.y,0.01))
	quit()
