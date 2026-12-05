extends SceneTree
# Locomotion crossfade check. Walks the hips' world Y frame by frame across each change of locomotion clip and prints
# the worst single-frame step, because the thing that pops when the run takes over from the walk is a position, not a
# pose: the hips sit at a different height in the two clips and an instant switch moves them in one frame.
# Prints LB lines, exits 1 on any failure. Needs a renderer (headless cannot read a mesh surface):
#   xvfb-run -a godot --path . -s tests/locoblend.gd
#
# WHAT THIS GUARDS, and why it is worth a test rather than a comment: the crossfade lives in character.gd's _play(),
# as the blend argument to AnimationPlayer.play(). Nothing visible says it is there, and setting it to 0 changes no
# pose at any single instant - it only removes the travel between two poses. The control is in the PR: with the blend
# at 0 this file reports a 4.3 cm step in one frame on walk->run and fails; with it at 0.15 the same step is 0.5 cm.
const MAX_STEP := 0.010     # metres of hips travel in one frame that counts as a pop
const MODELS := ["hero", "v5", "v3", "female"]
# [name, from speed, to speed]
const TRANSITIONS := [["idle_to_walk", 0.0, 1.2], ["walk_to_run", 1.2, 4.0], ["run_to_walk", 4.0, 1.2], ["walk_to_idle", 1.2, 0.0]]
const SETTLE := 40          # frames held at the first speed before the change
const AFTER := 30           # frames sampled after it
var fails := 0

func chk(name: String, ok: bool, info: String) -> void:
	if not ok: fails += 1
	print("LB ", name, " ", "PASS" if ok else "FAIL", " ", info)

func _initialize():
	for model in MODELS:
		var ch = load("res://actors/character.gd").new()
		root.add_child(ch)
		if not ch.setup(1.0, model):
			chk(model + "_setup", false, "the model did not load")
			ch.queue_free()
			continue
		var sks = ch.find_children("*", "Skeleton3D", true, false)
		if sks.is_empty():
			chk(model + "_skeleton", false, "no Skeleton3D")
			ch.queue_free()
			continue
		var sk: Skeleton3D = sks[0]
		var hips: int = sk.find_bone("hips")
		for t in TRANSITIONS:
			await one(ch, sk, hips, model, t[0], t[1], t[2])
		ch.queue_free()
	print("LB RESULT ", "PASS" if fails == 0 else "FAIL %d" % fails)
	quit(0 if fails == 0 else 1)

func hy(sk: Skeleton3D, hips: int) -> float:
	return (sk.global_transform * sk.get_bone_global_pose(hips).origin).y

func one(ch, sk: Skeleton3D, hips: int, model: String, name: String, a: float, b: float) -> void:
	ch.dancing = ""
	ch.ap.play("idle", 0.0)
	for i in SETTLE:
		ch.animate(a, 1.0 / 60.0)
		await process_frame
	var prev: float = hy(sk, hips)
	var first: float = prev
	print("LB %s %s -1 %.5f" % [model, name, first])   # the frame before the switch, so the curve shows the step
	var worst := 0.0
	var worst_f := -1
	var line := ""
	for i in AFTER:
		ch.animate(b, 1.0 / 60.0)
		await process_frame
		var y: float = hy(sk, hips)
		var d: float = y - prev
		if absf(d) > absf(worst): worst = d; worst_f = i
		line += "LB %s %s %d %.5f\n" % [model, name, i, y]
		prev = y
	print(line.strip_edges(false, true))
	chk("%s_%s" % [model, name], absf(worst) <= MAX_STEP, "worst step %.2f cm in one frame (frame %d), hips %.4f -> %.4f over %d frames" % [worst * 100.0, worst_f, first, prev, AFTER])
