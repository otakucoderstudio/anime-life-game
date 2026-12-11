extends Node3D
# Loose objects you can knock over. Before this the project had no RigidBody3D at all: everything in a room was either
# baked into the interior GLB or a static collision box, so nothing could be pushed, tipped or dropped, and an object
# that slid across the floor could not exist.
#
# WHAT IT COSTS ON A PHONE. A prop is one RigidBody3D and one mesh. It spawns asleep and goes back to sleep as soon as
# it settles, so an untouched room costs the physics server nothing; only a prop that has been hit is simulated. The
# props of the room you are in are the only ones that exist, because interiors are built on entry and freed on exit.
# AL_PROPS=0 removes them everywhere: that is the fallback if the X6c cannot afford even a settled body.
#
# DIMENSIONS ARE HOTARU'S, MEASURED FROM THE GLB, AND THEY DO NOT MOVE. Her crate is 40 wide x 30 deep x 18 high cm with
# the origin at the middle of the base; her basket is 28 cm across the top, 21 across the bottom, 40 cm high, the same
# origin convention, 16 sides so it has no facing. Both arrive as one node, one opaque material, a 1024 albedo texture.
# So the collider, the mass and the spawn clearance below are written against those numbers and the placeholder meshes
# in this file are built to them too: the GLB replaces the mesh, not the physics.
#
# WHY THE NUMBERS ARE THESE. Marwan's complaint was an object that slides like it is on ice. Ice is low friction and
# low damping: the thing keeps going. A 6 kg crate with friction 0.7 against the floor, linear damping 1.1 and angular
# damping 2.6 travels about half a metre from a walking kick, tumbles once and stops. The basket is 4 kg with a little
# less friction because it is a thin-walled bin that skids on tile.
#
# WHERE THEY GO, AND WHY NOT ON THE COUNTER. A prop has to be reachable by a walking player, and the player is a capsule
# that stops against the counter face: a can standing on the middle of a counter is 30 cm beyond the capsule's surface
# and can never be touched. So the loose objects sit on the FLOOR, on spots the room's own collision boxes say are
# clear, near the door where the player walks in and will meet them in the first few seconds.
# Hotaru's v1 meshes. Both are one node at identity with the origin at the middle of the base and the footprint centred,
# so they need no scale, rotation or offset on the way in: the collider below was written against these bounds before the
# files arrived and did not change when they did. If a file is missing the primitive built in code stands in, which is
# how this ran before they landed.
const CRATE_GLB := "res://assets/models/props/prop_crate.glb"
const BASKET_GLB := "res://assets/models/props/prop_basket.glb"
const TOON := preload("res://world/toon.gd")
const CRATE_SIZE := Vector3(0.40, 0.18, 0.30)   # x wide, y high, z deep. Origin at the middle of the base.
const CRATE_MASS := 6.0
const BASKET_TOP_R := 0.14                      # 28 cm across the top
const BASKET_BOT_R := 0.105                     # 21 cm across the bottom
const BASKET_H := 0.40
const BASKET_MASS := 4.0
const CRATE_CLEAR := 0.26                       # half the crate's diagonal, for the spawn clearance test
const BASKET_CLEAR := 0.15
# How many loose objects each room gets, per quality tier. Economy is the phone tier: fewest, but not none - an empty
# room is the thing that reads as unfinished.
const COUNT := [2, 3, 5, 5]

var props: Array = []      # [{body, home, still}]
const STILL_V := 0.06      # m/s below which a prop counts as not moving
const STILL_SPIN := 0.35   # rad/s
const STILL_S := 0.7       # and after this long it is put to sleep by hand

# A prop resting on a 5 cm plinth or wedged against another box can sit just above Godot's own sleep threshold and
# never sleep, which would cost the physics server a body for as long as the room is loaded - the opposite of what this
# file promises. This puts a body to sleep once it has been effectively still for STILL_S, whatever the engine thinks.
func _physics_process(dt: float) -> void:
	for p in props:
		var b: RigidBody3D = p.body
		if b == null or not is_instance_valid(b) or b.sleeping: continue
		if b.linear_velocity.length() < STILL_V and b.angular_velocity.length() < STILL_SPIN:
			p.still = float(p.still) + dt
			if float(p.still) >= STILL_S: b.sleeping = true
		else:
			p.still = 0.0

# Called by world/interior.gd once the room's own static boxes exist. `solids` is [{p: Vector3, s: Vector3}] in room
# space, so a prop is placed on floor the room actually has instead of at a guessed height.
func spawn(kind: String, solids: Array, hx: float, hz: float) -> void:
	var q := get_node_or_null("/root/Quality")
	var want: int = COUNT[clampi(int(q.tier) if q != null else 0, 0, COUNT.size() - 1)]
	if OS.get_environment("AL_PROPS") == "0" or want <= 0 or solids.is_empty(): return
	var floor_y := 0.0   # interiors put the floor at y 0 by convention (world/interior.gd)
	# Candidate spots: inside the door and along the sides, where the player walks in and will meet them in seconds.
	var spots: Array = [
		Vector2(-hx * 0.42, -hz * 0.55), Vector2(-hx * 0.6, -hz * 0.2), Vector2(hx * 0.4, -hz * 0.5),
		Vector2(hx * 0.6, -hz * 0.1), Vector2(-hx * 0.15, -hz * 0.7),
	]
	var made := 0
	for sp in spots:
		if made >= want: break
		var x: float = sp.x
		var z: float = sp.y
		# AL_PROP_KIND=crate|basket forces the mix, which is how each mesh gets rendered and checked on its own.
		var force := OS.get_environment("AL_PROP_KIND")
		var basket := (force == "basket") if force != "" else (made % 3 == 2)
		var clear_r: float = BASKET_CLEAR if basket else CRATE_CLEAR
		# The clearance is the prop's own footprint plus a hand's width, so a 40 cm crate is not placed where the
		# 34 cm placeholder used to fit. Re-checked against the room's own boxes on every spawn.
		if not _clear(solids, x, z, clear_r + 0.10): continue
		if basket: _basket(Vector3(x, floor_y + 0.002, z))
		else: _crate(Vector3(x, floor_y + 0.002, z))
		made += 1

# Is this spot free of the room's own furniture? A prop spawned inside a table would be ejected on the first frame,
# which reads as an object that flies off on its own.
func _clear(solids: Array, x: float, z: float, r: float) -> bool:
	for b in solids:
		var s: Vector3 = b.s
		if float(b.p.y) + s.y * 0.5 <= 0.3: continue  # the floor slab is not furniture
		var dx: float = absf(x - float(b.p.x)) - (s.x * 0.5 + r)
		var dz: float = absf(z - float(b.p.z)) - (s.z * 0.5 + r)
		if dx < 0.0 and dz < 0.0: return false
	return true

func _crate(base: Vector3) -> void:
	var b := RigidBody3D.new()
	b.mass = CRATE_MASS
	b.position = base                      # Hotaru's origin: the middle of the base, so the body sits ON the floor
	var pm := PhysicsMaterial.new(); pm.friction = 0.7; pm.bounce = 0.02
	b.physics_material_override = pm
	b.linear_damp = 1.1
	b.angular_damp = 2.6
	b.can_sleep = true
	b.collision_layer = 1
	b.collision_mask = 1
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new()
	sh.size = CRATE_SIZE; cs.shape = sh
	cs.position = Vector3(0, CRATE_SIZE.y * 0.5, 0)   # the shape is centred, the origin is at the base
	b.add_child(cs)
	if ResourceLoader.exists(CRATE_GLB):
		var g: Node3D = load(CRATE_GLB).instantiate()
		b.add_child(g)                      # identity transform and a base origin: no offset, no scale, no yaw
		TOON.apply(g)
	else:
		var mi := MeshInstance3D.new(); var m := BoxMesh.new(); m.size = CRATE_SIZE
		mi.mesh = m; mi.position = Vector3(0, CRATE_SIZE.y * 0.5, 0)
		var mat := StandardMaterial3D.new(); mat.albedo_color = Color("#a8875f"); mat.roughness = 0.85
		mi.material_override = mat
		b.add_child(mi)
	_finish(b, base)

func _basket(base: Vector3) -> void:
	var b := RigidBody3D.new()
	b.mass = BASKET_MASS
	b.position = base
	var pm := PhysicsMaterial.new(); pm.friction = 0.55; pm.bounce = 0.04
	b.physics_material_override = pm
	b.linear_damp = 1.3
	b.angular_damp = 2.4
	b.can_sleep = true
	b.collision_layer = 1
	b.collision_mask = 1
	# A 16-sided basket is a cylinder for collision purposes: a CylinderShape3D is exact enough at this size and is
	# cheaper than a convex hull, and nothing can see the difference at 40 cm tall.
	var cs := CollisionShape3D.new(); var sh := CylinderShape3D.new()
	sh.radius = BASKET_TOP_R; sh.height = BASKET_H; cs.shape = sh
	cs.position = Vector3(0, BASKET_H * 0.5, 0)
	b.add_child(cs)
	if ResourceLoader.exists(BASKET_GLB):
		var g: Node3D = load(BASKET_GLB).instantiate()
		b.add_child(g)
		TOON.apply(g)
	else:
		var mi := MeshInstance3D.new(); var m := CylinderMesh.new()
		m.top_radius = BASKET_TOP_R; m.bottom_radius = BASKET_BOT_R; m.height = BASKET_H; m.radial_segments = 16; m.rings = 1
		mi.mesh = m; mi.position = Vector3(0, BASKET_H * 0.5, 0)
		var mat := StandardMaterial3D.new(); mat.albedo_color = Color("#5f6b72"); mat.roughness = 0.8; mat.metallic = 0.2
		mi.material_override = mat
		b.add_child(mi)
	_finish(b, base)

func _finish(b: RigidBody3D, home: Vector3) -> void:
	add_child(b)
	b.set_meta("prop", true)
	# Sleeping has to be set once the body is in the tree, and a body that spawns 2 mm above the floor wakes on the
	# contact, so the sleep is deferred one frame: a room nobody has touched must cost the physics server nothing.
	b.set_deferred("sleeping", true)
	props.append({"body": b, "home": home, "still": 0.0})
