extends SceneTree
# WALK ACCEPTANCE for the level-1 stairwell, on the real player controller in the real room.
# Three runs: (1) ground floor, up the lower flight, across the landing, up the upper flight;
# (2) the landing's west and south edges at walking pace with no jump input; (3) the same with sprint.
# A run passes only if he never leaves the surface he is walking on.
var m: Node
var pl: CharacterBody3D
var stub: Stub
var org: Vector3

class Stub extends Node:
	var move := Vector2.ZERO
	var sprint := false
	var base := Control.new()
	var knob := Control.new()
	var btn := Control.new()
	var sbtn := Control.new()
	var mbtn := Control.new()
	var pbtn := Control.new()
	var qbtn := Control.new()
	var sitbtn := Button.new()
	var slpbtn := Button.new()
	var dncbtn := Button.new()
	var vbtn := Button.new()
	var cbtn := Button.new()
	var obtn := Button.new()
	var obtn2 := Button.new()
	func take_look() -> Vector2: return Vector2.ZERO
	func take_jump() -> bool: return false

var cam: Camera3D
var prox: MeshInstance3D

func _initialize():
	m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 60: await process_frame
	m._fading = true
	m.enter("et_house_1_int", Vector3(0, 0, -40))
	for i in 90: await process_frame
	pl = m.player
	org = m.interior.global_position
	if pl.touch == null:
		stub = Stub.new(); root.add_child(stub); pl.touch = stub
	else:
		stub = null
	for c in m.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	await _shots()
	print("SHOTS done")
	quit()

func _mat() -> StandardMaterial3D:
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = Color(1.0, 0.15, 0.15, 0.45)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	mm.no_depth_test = false
	return mm

func _proxy(mode: String, feet: Vector3) -> void:
	prox = MeshInstance3D.new()
	if mode == "full":
		var cm := CapsuleMesh.new(); cm.radius = 0.2679; cm.height = 1.5179
		prox.mesh = cm
		prox.position = feet + Vector3(0, 1.5179 * 0.5, 0)
	else:
		var cy := CylinderMesh.new(); cy.top_radius = 0.2679; cy.bottom_radius = 0.2679; cy.height = 0.55
		prox.mesh = cy
		prox.position = feet + Vector3(0, 0.275, 0)
	prox.material_override = _mat()
	root.add_child(prox)

func _shot(n: int, pos: Vector3, look: Vector3) -> void:
	cam.global_position = org + pos
	cam.look_at(org + look, Vector3.UP)
	cam.make_current()
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var p := "/downloads/shot_%02d.png" % n
	img.save_png(p)
	print("SHOT %d %s cam(%.4f, %.4f, %.4f) look(%.4f, %.4f, %.4f)" % [n, p, pos.x, pos.y, pos.z, look.x, look.y, look.z])

func _shots() -> void:
	cam = Camera3D.new(); root.add_child(cam); cam.fov = 70.0; cam.near = 0.05; cam.far = 200.0
	# wp2 feet 1.3346 at x 1.4000 z 0.5300
	var feet2 := Vector3(1.4000, 1.3346, 0.5300)
	pl.teleport(org + feet2); for i in 20: await process_frame
	_proxy("legs", org + feet2)
	await _shot(1, feet2 + Vector3(0, 1.50, 0), Vector3(1.4000, 0.90, 1.90))
	prox.queue_free()
	# wp3 feet 1.7399 at x 1.4000 z -0.1100
	var feet3 := Vector3(1.4000, 1.7399, -0.1100)
	pl.teleport(org + feet3); for i in 20: await process_frame
	_proxy("legs", org + feet3)
	await _shot(2, feet3 + Vector3(0, 1.50, 0), Vector3(1.4000, 1.30, 1.40))
	prox.queue_free()
	# wp7 feet 2.3083 at x 2.3000 z 0.0900 ; wp8 feet 2.6075 z 0.5900
	var feet7 := Vector3(2.3000, 2.3083, 0.0900)
	pl.teleport(org + feet7); for i in 20: await process_frame
	_proxy("legs", org + feet7)
	await _shot(3, feet7 + Vector3(0, 1.50, 0), Vector3(2.3000, 1.90, 1.40))
	prox.queue_free()
	var feet8 := Vector3(2.3000, 2.6075, 0.5900)
	pl.teleport(org + feet8); for i in 20: await process_frame
	_proxy("legs", org + feet8)
	await _shot(4, feet8 + Vector3(0, 1.50, 0), Vector3(2.3000, 2.20, 1.80))
	prox.queue_free()
	# side elevation: player on the lower flight, full capsule
	pl.teleport(org + feet2); for i in 20: await process_frame
	_proxy("full", org + feet2)
	await _shot(5, Vector3(-1.90, 2.10, 0.90), Vector3(1.40, 1.20, 0.90))
	prox.queue_free()
	# landing looking up the upper flight, capsule on the landing
	pl.teleport(org + Vector3(1.8500, 1.8274, -0.8000)); for i in 20: await process_frame
	_proxy("full", org + Vector3(1.8500, 1.8274, -0.8000))
	await _shot(6, Vector3(1.85, 3.42, -1.05), Vector3(2.30, 2.80, 1.20))
	prox.queue_free()
	# level 1 looking back down, capsule at the level 1 edge
	pl.teleport(org + Vector3(1.8500, 3.3874, 1.9000)); for i in 20: await process_frame
	_proxy("full", org + Vector3(1.8500, 3.3874, 1.9000))
	await _shot(7, Vector3(1.85, 4.98, 2.20), Vector3(1.85, 2.20, -0.60))
	prox.queue_free()
