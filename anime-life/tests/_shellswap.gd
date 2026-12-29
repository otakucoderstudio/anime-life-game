# DOES THE DISTRICT'S SHELL STEP ASIDE WHEN THE PLAYER IS INSIDE? Real path, the game's own trigger, no bypass.
# Counts visible et_shells entries inside and again after stepping out. If the count drops inside, the mechanism
# works there and East Town is the place it does not - which is a different fix from building one.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 20: await process_frame
	var dr: Dictionary = {}
	for d in m.get("doors"):
		var dd := d as Dictionary
		if bool(dd.get("seamless", false)) and String(dd.get("kind", "")) == "office": dr = dd; break
	var p = m.player
	var pp: Array = dr.get("p", [0,0,0])
	var door := Vector3(float(pp[0]), 0.1, float(pp[2]))
	p.teleport(Vector3(door.x, 0.1, door.z - 5.0)); p.yaw = PI
	for i: int in 12: await process_frame
	var vis_out := 0
	for e in m.get("et_shells"):
		if e[0] is GeometryInstance3D and (e[0] as GeometryInstance3D).visible: vis_out += 1
	Input.action_press("ui_up")
	var f := 0
	while f < 150 and m.get("interior") == null:
		await physics_frame
		f += 1
	Input.action_release("ui_up")
	for i: int in 8: await process_frame
	var vis_in := 0
	for e in m.get("et_shells"):
		if e[0] is GeometryInstance3D and (e[0] as GeometryInstance3D).visible: vis_in += 1
	print("SHELLSWAP office: outside visible %d -> inside visible %d (frames %d, inside='%s')" % [vis_out, vis_in, f, str(m.get("inside_kind"))])
	quit()
