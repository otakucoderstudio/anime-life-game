extends SceneTree
# District streaming (V2.0 section 5): a district far from the player stops being drawn, a near one comes back, and
# nothing is freed. Also reports what a tight radius would save, which is what a second district will use.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 8: await process_frame
	var st = root.find_child("Streaming", true, false)
	var p = m.player
	print("XX registered ", st.districts.size(), " default keep ", st.keep_default)
	var rs := RenderingServer
	var spots := {"spawn": Vector3(0, 0.1, 0), "west": Vector3(-70, 0.1, -60), "ave_e": Vector3(200, 0.1, -38.75), "rail_e": Vector3(120, -5.0, 164.9)}
	for k in spots:
		p.global_position = spots[k]
		for i in 4: await process_frame
		st.refresh()
		var d: int = rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		var dist: float = st.distance_to("mall")
		print("XX %-7s mall dist %.0f m  hidden %d  draws %d" % [k, dist, st.hidden, d])
	# what a tighter radius would save at spawn, where the mall is 126 m away and in the frustum
	p.global_position = Vector3(0, 0.1, 0)
	for i in 4: await process_frame
	var base_spawn: int = rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	for d in st.districts: d.keep = 120.0
	for i in 6: await process_frame
	st.refresh()
	for i in 4: await process_frame
	print("XX spawn keep 120: hidden %d, draws %d (was %d)" % [st.hidden, rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), base_spawn])
	root.get_viewport().get_texture().get_image().save_png("/downloads/stream_spawn_tight.png")
	for d in st.districts: d.keep = st.keep_default
	# force a tight radius to prove the switch works and to measure what it saves
	for d in st.districts: d.keep = 90.0
	p.global_position = Vector3(-70, 0.1, -60)
	for i in 6: await process_frame
	st.refresh()
	for i in 4: await process_frame
	var tight_draws: int = rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var hid: int = st.hidden
	var mall_off: bool = not (m.mall as Node3D).visible
	print("XX tight keep 90 at west: hidden %d, mall drawn %s, draws %d" % [hid, str(not mall_off), tight_draws])
	root.get_viewport().get_texture().get_image().save_png("/downloads/stream_west_tight.png")
	# back to the generous default: everything that should be drawn is drawn again
	for d in st.districts: d.keep = st.keep_default
	for i in 6: await process_frame
	st.refresh()
	for i in 4: await process_frame
	var back_draws: int = rs.get_rendering_info(rs.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	print("XX restored: hidden %d, mall drawn %s, draws %d" % [st.hidden, str((m.mall as Node3D).visible), back_draws])
	root.get_viewport().get_texture().get_image().save_png("/downloads/stream_west_default.png")
	var ok: bool = mall_off and hid > 0 and (m.mall as Node3D).visible and st.hidden == 0
	print("XX RESULT ", "PASS" if ok else "FAIL")
	quit()
