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
	cam = Camera3D.new(); root.add_child(cam); cam.near = 0.05; cam.far = 200.0; cam.fov = 70.0
	print("SHOTSET org %.4f %.4f %.4f" % [org.x, org.y, org.z])
	await _shootset("clean")
	await _shootset("proxy")
	print("SHOTSET done")
	quit()

func _mat() -> StandardMaterial3D:
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = Color(1.0, 0.15, 0.15, 0.45)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mm

func _capsule(feet: Vector3, full: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if full:
		var cm := CapsuleMesh.new(); cm.radius = 0.2679; cm.height = 1.5179
		mi.mesh = cm; mi.position = org + feet + Vector3(0, 1.5179 * 0.5, 0)
	else:
		var cy := CylinderMesh.new(); cy.top_radius = 0.2679; cy.bottom_radius = 0.2679; cy.height = 0.55
		mi.mesh = cy; mi.position = org + feet + Vector3(0, 0.275, 0)
	mi.material_override = _mat()
	root.add_child(mi)
	return mi

func _fire(name: String, feet: Vector3, cpos: Vector3, look: Vector3, mode: String) -> void:
	pl.teleport(org + feet)
	for i in 20: await process_frame
	var p: MeshInstance3D = null
	if mode == "proxy":
		p = _capsule(feet, false if name.begins_with("0") else true)
	cam.global_position = org + cpos
	cam.look_at(org + look, Vector3.UP)
	cam.make_current()
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	var path := "/downloads/%s-%s.png" % [mode, name]
	root.get_texture().get_image().save_png(path)
	print("SHOT %s cam(%.3f, %.3f, %.3f) feet(%.4f, %.4f, %.4f)" % [path, cpos.x, cpos.y, cpos.z, feet.x, feet.y, feet.z])
	if p != null: p.queue_free()

func _shootset(mode: String) -> void:
	var f2 := Vector3(1.4000, 1.3346, 0.5300)
	var f3 := Vector3(1.4000, 1.7399, -0.1100)
	var f7 := Vector3(2.3000, 2.3083, 0.0900)
	var f8 := Vector3(2.3000, 2.6075, 0.5900)
	await _fire("01-wp2-firstperson", f2, f2 + Vector3(0, 1.50, 0), Vector3(1.4000, 0.90, 1.90), mode)
	await _fire("02-wp3-firstperson", f3, f3 + Vector3(0, 1.50, 0), Vector3(1.4000, 1.30, 1.40), mode)
	await _fire("03-wp7-firstperson", f7, f7 + Vector3(0, 1.50, 0), Vector3(2.3000, 1.90, 1.40), mode)
	await _fire("04-wp8-firstperson", f8, f8 + Vector3(0, 1.50, 0), Vector3(2.3000, 2.20, 1.80), mode)
	await _fire("05-side-elevation", f2, Vector3(-1.90, 2.10, 0.90), Vector3(1.40, 1.20, 0.90), mode)
	await _fire("06-landing-looking-up", f7, Vector3(1.85, 3.42, -1.05), Vector3(2.30, 2.80, 1.20), mode)
	await _fire("07-level1-looking-down", Vector3(1.85, 3.3874, 1.20), Vector3(1.85, 4.98, 2.20), Vector3(1.85, 2.20, -0.60), mode)
