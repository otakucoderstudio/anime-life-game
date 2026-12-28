# WHERE SHOULD THE LEAF TRIGGER BE? Not 3.16 m, which opens it before the player can see it, and not a guess.
# The leaf slides ET_LEAF_SLIDE at 2.0 m/s, so it needs ET_LEAF_SLIDE / 2.0 seconds to clear the opening. The trigger
# has to fire when the player is exactly that much time away from the leaf's plane, plus the capsule radius.
# Walk speed is measured here, not assumed: the player walks on flat ground and the distance is divided by the time.
extends SceneTree
func _initialize() -> void:
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 60: await process_frame
	var p = m.player
	var ff = m.get("far_field")
	var slide: float = float(ff.get("ET_LEAF_SLIDE"))
	var rate := 2.0
	# flat open ground well away from the town, so nothing but the walk is measured
	p.teleport(Vector3(-40.0, 0.1, -60.0)); p.yaw = 0.0
	for i: int in 10: await process_frame
	var z0: float = p.global_position.z
	Input.action_press("ui_up")
	for i: int in 120: await physics_frame
	Input.action_release("ui_up")
	var z1: float = p.global_position.z
	var t := 120.0 / 60.0
	var speed: float = absf(z1 - z0) / t
	var open_s: float = slide / rate
	var cap: float = 0.3 * (1.0 / 1.12)
	print("LEAFREACH slide %.4f m at %.1f m/s -> opens in %.4f s" % [slide, rate, open_s])
	print("LEAFREACH walk speed measured %.4f m/s over %.1f m in %.1f s" % [speed, absf(z1 - z0), t])
	print("LEAFREACH trigger should be %.4f m from the leaf plane (%.4f walk + %.4f capsule)" % [speed * open_s + cap, speed * open_s, cap])
	print("LEAFREACH the current trigger is 3.1623 m (d2 < 10.0), which is %.4f m too far" % [3.1623 - (speed * open_s + cap)])
	quit()
