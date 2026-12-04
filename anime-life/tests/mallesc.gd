extends SceneTree
# ride the mall escalators: run_1 carries the player from the ground floor to level 1, and they can stand there.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 10: await process_frame
	var p = m.player
	var mall = m.mall
	var POS: Vector3 = mall.position
	p.teleport(POS + Vector3(4.0, 0.8, 4.3)); p.yaw = -PI / 2.0
	for i in 12: await physics_frame
	var y0: float = p.global_position.y
	var trace := []
	for i in 900:
		await physics_frame
		if i % 150 == 0: trace.append("f%d x%.2f y%.2f" % [i, p.global_position.x - POS.x, p.global_position.y])
		if p.global_position.y > POS.y + 4.4: break
	print("ME ride start y %.2f -> %s" % [y0, str(p.global_position - POS)])
	print("ME trace ", " | ".join(trace))
	var at_top: bool = p.global_position.y > 4.3 and (p.global_position.x - POS.x) > 10.0
	for i in 60: await physics_frame
	var standing: bool = p.global_position.y > 4.3
	print("ME landed y %.2f standing %s" % [p.global_position.y, str(standing)])
	p.teleport(POS + Vector3(4.0, 5.3, -10.4)); p.yaw = -PI / 2.0
	for i in 12: await physics_frame
	var y1: float = p.global_position.y
	for i in 900:
		await physics_frame
		if p.global_position.y > POS.y + 8.5: break
	print("ME run3 %.2f -> y %.2f x %.2f" % [y1, p.global_position.y, p.global_position.x - POS.x])
	var ok: bool = at_top and standing and p.global_position.y > 8.5
	print("ME ", "PASS" if ok else "FAIL")
	quit()
