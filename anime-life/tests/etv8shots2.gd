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
	print("SHOTS2 done")
	quit()

var cam: Camera3D
var prox: MeshInstance3D

func _mat() -> StandardMaterial3D:
	var mm := StandardMaterial3D.new()
	mm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mm.albedo_color = Color(1.0, 0.15, 0.15, 0.45)
	mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mm.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mm

func _proxy(mode: String, feet: Vector3) -> void:
	prox = MeshInstance3D.new()
	var cm := CapsuleMesh.new(); cm.radius = 0.2679; cm.height = 1.5179
	prox.mesh = cm
	prox.position = feet + Vector3(0, 1.5179 * 0.5, 0)
	prox.material_override = _mat()
	root.add_child(prox)

func _shot(n: int, pos: Vector3, look: Vector3) -> void:
	cam.global_position = org + pos
	cam.look_at(org + look, Vector3.UP)
	cam.make_current()
	for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/downloads/shot_%02d.png" % n)
	print("SHOT %d cam(%.4f, %.4f, %.4f)" % [n, pos.x, pos.y, pos.z])

func _shots() -> void:
	cam = Camera3D.new(); root.add_child(cam); cam.near = 0.05; cam.far = 200.0
	var feet2 := Vector3(1.4000, 1.3346, 0.5300)
	var feet3 := Vector3(1.4000, 1.7399, -0.1100)
	pl.teleport(org + feet2); for i in 20: await process_frame
	var cm := CapsuleMesh.new(); cm.radius = 0.2679; cm.height = 1.5179
	var a := MeshInstance3D.new(); a.mesh = cm; a.material_override = _mat(); a.position = org + feet2 + Vector3(0, 1.5179 * 0.5, 0); root.add_child(a)
	var b := MeshInstance3D.new(); b.mesh = cm; b.material_override = _mat(); b.position = org + feet3 + Vector3(0, 1.5179 * 0.5, 0); root.add_child(b)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 2.6
	cam.global_position = org + Vector3(-2.60, 1.60, 0.20)
	cam.look_at(org + Vector3(1.40, 1.60, 0.20), Vector3.UP)
	cam.make_current(); for i in 8: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("/downloads/shot_08.png")
	print("SHOT 8 ortho side elevation")
	a.queue_free(); b.queue_free()
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE; cam.fov = 55.0
	_proxy("full", org + feet2)
	await _shot(9, Vector3(0.55, 2.75, 1.75), Vector3(1.40, 1.20, 0.45))
	prox.queue_free()
