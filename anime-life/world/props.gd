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
# WHY THE NUMBERS ARE THESE. Marwan's complaint was an object that slides like it is on ice. Ice is low friction and
# low damping: the thing keeps going. A 3.2 kg crate with friction 0.75 against the floor, linear damping 1.1 and
# angular damping 2.6 travels about half a metre from a walking kick, tumbles once and stops.
#
# WHERE THEY GO, AND WHY NOT ON THE COUNTER. A prop has to be reachable by a walking player, and the player is a capsule
# that stops against the counter face: a can standing on the middle of a counter is 30 cm beyond the capsule's surface
# and can never be touched. So the loose objects sit on the FLOOR, on spots the room's own collision boxes say are
# clear, near the door where the player walks in and will meet them in the first few seconds.
const CRATE := 0.34
const CRATE_MASS := 3.2
const BIN_R := 0.17
const BIN_H := 0.46
const BIN_MASS := 1.1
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
	# The room's own half size, from interior.gd: the floor slab it builds is wider than the room (it runs under the
	# walls), so the slab's extent cannot be used to place anything.
	var floor_y := 0.0
	# Candidate spots: a short line inside the door, along the side of the room, so the player meets them on the way in.
	var spots: Array = [
		Vector2(-hx * 0.42, -hz * 0.55), Vector2(-hx * 0.6, -hz * 0.2), Vector2(hx * 0.4, -hz * 0.5),
		Vector2(hx * 0.6, -hz * 0.1), Vector2(-hx * 0.15, -hz * 0.7),
	]
	var made := 0
	for sp in spots:
		if made >= want: break
		var x: float = sp.x
		var z: float = sp.y
		if not _clear(solids, x, z, 0.30): continue
		if made % 3 == 2: _bin(Vector3(x, floor_y + BIN_H * 0.5 + 0.002, z))
		else: _crate(Vector3(x, floor_y + CRATE * 0.5 + 0.002, z))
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

func _crate(p: Vector3) -> void:
	var b := RigidBody3D.new()
	b.mass = CRATE_MASS
	b.position = p
	var pm := PhysicsMaterial.new(); pm.friction = 0.75; pm.bounce = 0.02
	b.physics_material_override = pm
	b.linear_damp = 1.1
	b.angular_damp = 2.6
	b.can_sleep = true
	b.collision_layer = 1
	b.collision_mask = 1
	var cs := CollisionShape3D.new(); var sh := BoxShape3D.new()
	sh.size = Vector3(CRATE, CRATE, CRATE); cs.shape = sh; b.add_child(cs)
	var mi := MeshInstance3D.new(); var m := BoxMesh.new(); m.size = Vector3(CRATE, CRATE, CRATE)
	mi.mesh = m
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color("#a8875f"); mat.roughness = 0.85
	mi.material_override = mat
	b.add_child(mi)
	_finish(b, p)

func _bin(p: Vector3) -> void:
	var b := RigidBody3D.new()
	b.mass = BIN_MASS
	b.position = p
	var pm := PhysicsMaterial.new(); pm.friction = 0.6; pm.bounce = 0.05
	b.physics_material_override = pm
	b.linear_damp = 1.3
	b.angular_damp = 2.4
	b.can_sleep = true
	b.collision_layer = 1
	b.collision_mask = 1
	var cs := CollisionShape3D.new(); var sh := CylinderShape3D.new()
	sh.radius = BIN_R; sh.height = BIN_H; cs.shape = sh; b.add_child(cs)
	var mi := MeshInstance3D.new(); var m := CylinderMesh.new()
	m.top_radius = BIN_R; m.bottom_radius = BIN_R * 0.86; m.height = BIN_H; m.radial_segments = 12; m.rings = 1
	mi.mesh = m
	var mat := StandardMaterial3D.new(); mat.albedo_color = Color("#5f6b72"); mat.roughness = 0.8; mat.metallic = 0.2
	mi.material_override = mat
	b.add_child(mi)
	_finish(b, p)

func _finish(b: RigidBody3D, home: Vector3) -> void:
	add_child(b)
	b.set_meta("prop", true)
	# Sleeping has to be set once the body is in the tree, and a body that spawns 2 mm above the floor wakes on the
	# contact, so the sleep is deferred one frame: a room nobody has touched must cost the physics server nothing.
	b.set_deferred("sleeping", true)
	props.append({"body": b, "home": home, "still": 0.0})
