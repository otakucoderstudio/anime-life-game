extends SceneTree
# Freeing the home interior in the middle of the stair climb must give the player's physics back.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 6: await process_frame
	m.enter("home", m.player.global_position)
	for i in 10: await process_frame
	var it = m.interior; var p = m.player
	it._start_climb(p, true, Vector3(-3.8, 0.025, -1.2), Vector3(-3.8, 2.84, 1.34))
	var frozen: bool = not p.is_physics_processing()
	m.exit_interior()
	for i in 4: await process_frame
	var ok: bool = frozen and p.is_physics_processing()
	print("XX climb_free frozen_during=", frozen, " restored=", p.is_physics_processing(), " ", "PASS" if ok else "FAIL")
	quit()
