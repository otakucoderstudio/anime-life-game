# WALK INTO THE LOT BUILT IN PLACE, on the shipping scene and the shipping player, with nothing added but input.
#   xvfb-run -a godot --path . --fixed-fps 60 --disable-render-loop -s tests/_seamlesswalk.gd
# The player is put on the street at the lot's own return point and walks at the door. No teleport into the room, no test
# branch, no scene edit: whatever happens here is what a player gets.
extends SceneTree
const LOT := "G2"
const BUDGET := 1200

func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 45: await process_frame
	var dr := {}
	for d in m.doors:
		if String(d.get("lot", "")) == LOT: dr = d; break
	if dr.is_empty(): print("SEAMWALK lot %s has no door trigger" % LOT); quit(1); return
	var p = m.player
	var ret := Vector3(float(dr.ret[0]), 0.1, float(dr.ret[2]))
	var door := Vector3(float(dr.p[0]), 0.0, float(dr.p[2]))
	p.teleport(ret)
	for i: int in 10: await process_frame
	var to_door: Vector3 = (door - ret)
	p.yaw = atan2(-to_door.x, -to_door.z)
	print("SEAMWALK start (%.3f, %.3f, %.3f) door (%.3f, %.3f) threshold %.4f" % [ret.x, ret.y, ret.z, door.x, door.z, float(dr.get("threshold", 0.0))])
	var frames := 0
	var entered_y := -1.0
	Input.action_press("ui_up")
	while frames < BUDGET:
		await physics_frame
		frames += 1
		if frames >= 10 and frames <= 30:
			var lp0: Vector3 = (m.interior.to_local(p.global_position) if m.interior != null else Vector3.ZERO)
			print("SEAMWALK f%02d world (%.4f, %.4f, %.4f) room %s local (%.4f, %.4f, %.4f)" % [frames, p.global_position.x, p.global_position.y, p.global_position.z, ("yes" if m.interior != null else "no "), lp0.x, lp0.y, lp0.z])
		if m.interior != null and entered_y < 0.0:
			entered_y = p.global_position.y
			var lp: Vector3 = m.interior.to_local(p.global_position)
			print("SEAMWALK entered after %d frames at world y %.4f, room-local (%.3f, %.3f, %.3f)" % [frames, entered_y, lp.x, lp.y, lp.z])
			break
	Input.action_release("ui_up")
	if m.interior == null:
		print("SEAMWALK never entered: player at (%.3f, %.3f, %.3f) after %d frames" % [p.global_position.x, p.global_position.y, p.global_position.z, frames])
		quit(2); return
	# keep walking to the middle of the room
	p.yaw = PI
	Input.action_press("ui_up")
	for i: int in 60: await physics_frame
	Input.action_release("ui_up")
	var lp2: Vector3 = m.interior.to_local(p.global_position)
	print("SEAMWALK inside: room-local (%.3f, %.3f, %.3f) on the floor at %.4f" % [lp2.x, lp2.y, lp2.z, lp2.y])
	# and back out
	p.yaw = 0.0
	Input.action_press("ui_up")
	var out := 0
	while out < BUDGET and m.interior != null:
		await physics_frame
		out += 1
	Input.action_release("ui_up")
	print("SEAMWALK exit: %s after %d frames, player (%.3f, %.3f, %.3f)" % [("left the room" if m.interior == null else "STILL INSIDE"), out, p.global_position.x, p.global_position.y, p.global_position.z])
	quit(0 if m.interior == null else 3)
