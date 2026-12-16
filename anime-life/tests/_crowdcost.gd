# FRAME COST, RENDERER OUT OF IT. Wall clock around a fixed number of physics frames, 8 bodies against 0, twice each,
# in one process, with the body count settled before each block. Engine-reported TIME_PHYSICS_PROCESS proved unusable
# under --disable-render-loop (it reported 77-209 ms per frame while the same scene rendered at 23 ms a frame), so this
# measures the loop itself and nothing else.
#   xvfb-run -a godot --path . --fixed-fps 60 --disable-render-loop -s tests/_crowdcost.gd
extends SceneTree
const FRAMES := 600
func _settle(q, ped, pick: int, want: int) -> void:
	q.people = pick
	for i: int in 1200:
		await physics_frame
		if ped.peds.size() == want: break
	for i: int in 30: await physics_frame
	print("COST settled pick %d -> %d bodies live" % [pick, ped.peds.size()])
func _block(tag: String, ped) -> Array:
	var t0 := Time.get_ticks_usec()
	for i: int in FRAMES: await physics_frame
	var t1 := Time.get_ticks_usec()
	var ms: float = float(t1 - t0) / 1000.0 / float(FRAMES)
	print("COST %-18s bodies %2d  %.4f ms per physics frame (wall clock, no render loop)" % [tag, ped.peds.size(), ms])
	return [ms, ped.peds.size()]
func _initialize() -> void:
	var q = root.get_node_or_null("Quality")
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i: int in 400: await physics_frame
	var ped = m.get_node_or_null("Pedestrians")
	if ped == null: print("COST no Pedestrians"); quit(1); return
	var p = m.player
	p.teleport(Vector3(0.0, 0.2, -6.0))
	m.daynight.hour = 8.0
	for i: int in 60:
		m.daynight.hour = 8.0
		await physics_frame
	print("COST hour %.2f, want() %d, slots %s" % [float(m.daynight.hour), ped.want(), str(ped.slots())])
	var eight := []; var zero := []
	for round_i in 2:
		await _settle(q, ped, 3, 8)
		eight.append(await _block("8 bodies r%d" % round_i, ped))
		await _settle(q, ped, 0, 0)
		zero.append(await _block("0 bodies r%d" % round_i, ped))
	var e: Array = [eight[0][0], eight[1][0]]; var z: Array = [zero[0][0], zero[1][0]]
	var em: float = (e[0] + e[1]) * 0.5; var zm: float = (z[0] + z[1]) * 0.5
	print("COST SUMMARY 8 bodies %.4f ms (spread %.4f) | 0 bodies %.4f ms (spread %.4f) | delta %.4f ms" % [em, absf(e[0] - e[1]), zm, absf(z[0] - z[1]), em - zm])
	print("COST VERDICT %s" % ("delta inside the run-to-run spread: bodies are not separable at this scale" if absf(em - zm) <= maxf(absf(e[0] - e[1]), absf(z[0] - z[1])) else "delta exceeds the run-to-run spread"))
	quit(0)
