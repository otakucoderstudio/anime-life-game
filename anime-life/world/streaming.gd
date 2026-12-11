extends Node
# District streaming, V2.0 section 5. Each district is a node plus a rectangle in the world; every half second we
# compare the player's position with each rectangle and turn the drawing of a district on or off.
#
# Nothing is freed and nothing stops running: the trains, the traffic, the doors and the saved state of a district
# carry on exactly as they were, only its meshes stop being drawn. That is the first half of streaming and the half
# that costs the phone nothing to undo; freeing a district comes later, once the second district exists.
#
# The keep radius is deliberately generous: the camera sees 600 m and the fog is light, so a tight radius would pop
# buildings in and out in plain sight. On this one-town map most districts are always inside the radius, which is why
# the numbers barely move yet. The point is that the switch exists and is tested, so the first district placed more
# than a few hundred metres away unloads by itself.
var player: Node3D = null
var districts: Array = []      # [{name, node, r: Rect2 (x, z), keep}]
var keep_default := 260.0      # metres: a district whose rectangle is this close is always drawn
var tick := 0.5                # seconds between checks
var hidden := 0                # districts not drawn after the last check
var _t := 0.0

func add(nm: String, node: Node3D, x0: float, z0: float, x1: float, z1: float, keep := -1.0) -> void:
	if node == null: return
	districts.append({"name": nm, "node": node, "r": Rect2(x0, z0, x1 - x0, z1 - z0), "keep": keep if keep > 0.0 else keep_default})

func _process(dt: float) -> void:
	if player == null or districts.is_empty(): return
	_t += dt
	if _t < tick: return
	_t = 0.0
	refresh()

# one pass over the districts; public so a test can force it without waiting
func refresh() -> void:
	if player == null: return
	var p := Vector2(player.global_position.x, player.global_position.z)
	hidden = 0
	for d in districts:
		var r: Rect2 = d.r
		var dx: float = maxf(maxf(r.position.x - p.x, p.x - r.end.x), 0.0)
		var dz: float = maxf(maxf(r.position.y - p.y, p.y - r.end.y), 0.0)
		var dist: float = sqrt(dx * dx + dz * dz)
		var on: bool = dist <= float(d.keep)
		var n: Node3D = d.node
		if n != null and is_instance_valid(n) and n.visible != on: n.visible = on
		if not on: hidden += 1

func state() -> Dictionary:
	var out := []
	for d in districts:
		out.append({"name": d.name, "keep": d.keep, "visible": (d.node as Node3D).visible if is_instance_valid(d.node) else false})
	return {"districts": out, "hidden": hidden, "keep_default": keep_default}

# distance from the player to a district's rectangle, 0 when inside it
func distance_to(nm: String) -> float:
	if player == null: return -1.0
	var p := Vector2(player.global_position.x, player.global_position.z)
	for d in districts:
		if String(d.name) != nm: continue
		var r: Rect2 = d.r
		var dx: float = maxf(maxf(r.position.x - p.x, p.x - r.end.x), 0.0)
		var dz: float = maxf(maxf(r.position.y - p.y, p.y - r.end.y), 0.0)
		return sqrt(dx * dx + dz * dz)
	return -1.0
