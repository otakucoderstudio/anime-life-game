extends SceneTree
# Every body the game can spawn, through character.gd's own setup, with the walk/run speed each one ends up using.
var m
func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 20: await process_frame
	for id in ["v5", "v3", "female", "ren", "hero", "res_salaryman", "res_shopworker", "res_olderwoman", "res_shopper", "res_student"]:
		var b: Node3D = load("res://actors/character.gd").new()
		m.add_child(b)
		if not b.setup(1.0, id):
			print("AW2 %s SETUP FAIL" % id); continue
		var ca: Dictionary = b.clip_authored
		print("AW2 %s walk=%.4f run=%.4f" % [id, float(ca["walk"]["speed"]), float(ca["run"]["speed"])])
	quit()
