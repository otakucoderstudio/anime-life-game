extends Node
# A knocked-down body, on the rig the characters already carry.
#
# WHAT IT IS. Eight PhysicalBone3D bodies - hips, spine, chest, head, both upper legs, both lower legs - inside a
# PhysicalBoneSimulator3D on the body's own Skeleton3D. Hands, feet, arms, shoulders and fingers are deliberately left
# out: they add bodies and joints for motion nobody reads at street distance, and this has to run on an Honor X6c.
#
# WHAT IT COSTS, AND WHEN. Nothing until a body is hit. The simulator exists but is not simulating while the body walks;
# knock() starts it, and SETTLE_S later this node stops it and freezes the pose. So the cost is eight bodies for about
# two seconds, for one body at a time, and never while the street is just walking. MEASURED on the desktop build: the
# physics step goes from 0.4 ms to about 2.9 ms while a body is down.
#
# WHY TWO SECONDS. Long enough to fall, hit the ground and stop sliding; short enough that nobody watches a corpse
# jitter. After that the pose is frozen where it landed - not simulated forever, and not animated back to standing in
# front of the player.
#
# CLIENT-VISUAL ONLY. net_play.gd does not sync this. A body knocked over in one player's game is standing in everyone
# else's, the same caveat world/pedestrians.gd carries for pedestrians and traffic.
const BONES := [
	{"name": "J_Bip_C_Hips", "r": 0.115, "h": 0.20},
	{"name": "J_Bip_C_Spine", "r": 0.095, "h": 0.18},
	{"name": "J_Bip_C_Chest", "r": 0.105, "h": 0.20},
	{"name": "J_Bip_C_Neck", "r": 0.055, "h": 0.10},
	{"name": "J_Bip_C_Head", "r": 0.095, "h": 0.22},
	{"name": "J_Bip_L_UpperLeg", "r": 0.075, "h": 0.34},
	{"name": "J_Bip_R_UpperLeg", "r": 0.075, "h": 0.34},
	{"name": "J_Bip_L_LowerLeg", "r": 0.065, "h": 0.34},
	{"name": "J_Bip_R_LowerLeg", "r": 0.065, "h": 0.34},
]
const SETTLE_S := 2.0

var sim: PhysicalBoneSimulator3D = null
var sk: Skeleton3D = null
var ch: Node3D = null
var running := false
var _t := 0.0
var _frozen := {}

# Call after adding this node as a child of the character. Returns false when the body has no rig this can drive - the
# 18-bone street bodies use different bone names - so a caller can tell "no ragdoll" from "ragdoll running".
func build(character: Node3D) -> bool:
	# AL_RAGDOLL=0 removes it everywhere, the same fallback switch the props carry (AL_PROPS=0): if the X6c cannot afford
	# eight bodies for two seconds, the whole thing is off and a knocked resident just keeps walking.
	if OS.get_environment("AL_RAGDOLL") == "0": return false
	ch = character
	for n in character.find_children("*", "Skeleton3D", true, false):
		sk = n
		break
	if sk == null: return false
	sim = PhysicalBoneSimulator3D.new()
	sim.name = "RagdollSim"
	sk.add_child(sim)
	var made := 0
	for b in BONES:
		if sk.find_bone(String(b.name)) < 0: continue
		var pb := PhysicalBone3D.new()
		pb.bone_name = String(b.name)
		pb.mass = 3.0
		pb.friction = 0.9
		pb.linear_damp = 0.6
		pb.angular_damp = 1.2
		pb.collision_layer = 1
		pb.collision_mask = 1
		# Joint types are not optional. Bodies created without one are independent free rigid bodies, not a chain:
		# measured in the render, the resident's head lay on the floor while the torso stood, because the head's parent
		# bone (the neck) had no body and nothing tied it to the chest. Hips stay free, everything else is a cone joint
		# to its nearest physical ancestor.
		if String(b.name).ends_with("Hips"):
			pb.joint_type = PhysicalBone3D.JOINT_TYPE_NONE
		else:
			pb.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
		var cs := CollisionShape3D.new(); var cap := CapsuleShape3D.new()
		cap.radius = float(b.r); cap.height = float(b.h)
		cs.shape = cap
		cs.position = Vector3(0, -float(b.h) * 0.35, 0)   # VRoid limbs run down their own -Y
		pb.add_child(cs)
		sim.add_child(pb)
		made += 1
	return made >= 4

# Knock the body over. `dir` is the direction the hit travels, `speed` the speed of whatever hit it.
func knock(dir: Vector3, speed: float) -> void:
	if sim == null or running: return
	running = true
	_t = 0.0
	var ap := ch.get_node_or_null("AnimationPlayer")
	if ap != null: ap.stop()                     # the animation must not fight the bodies
	sim.physical_bones_start_simulation()
	var d := dir; d.y = 0.0
	if d.length() < 0.001: d = Vector3(0, 0, 1)
	d = d.normalized()
	var j: float = clampf(speed * 0.9, 0.6, 4.0)
	for pb in sim.find_children("*", "PhysicalBone3D", true, false):
		var body := pb as PhysicalBone3D
		if body == null: continue
		var w: float = 1.0 if String(body.bone_name).ends_with("Hips") else (0.7 if String(body.bone_name).ends_with("Chest") else 0.35)
		body.apply_central_impulse(d * j * w * body.mass)

func _process(dt: float) -> void:
	if not running:
		# Hold the landing pose. The simulator puts the skeleton back to its rest pose on the frame after it stops, so a
		# one-shot re-apply in settle() gets overwritten; re-applying the captured pose costs eight bone writes a frame
		# and no physics, and it is the only way the body stays lying down.
		_hold()
		return
	_t += dt
	_write_back()
	if _t >= SETTLE_S: settle()

# THE MISSING HALF, AND IT IS NOT OPTIONAL. In this build PhysicalBoneSimulator3D simulates the bodies but never copies
# their transforms back into the skeleton, so a knocked body falls to the floor invisibly: measured, the hips body went
# from 0.871 to 0.083 while the hips bone pose stayed at 0.871 for 120 frames. Calling Skeleton3D's own
# physical_bones_start_simulation() instead does not help - it starts nothing at all (0 active bodies). So the write-back
# is done here: each simulated body's world transform becomes its bone's global pose, in skeleton space.
func _write_back() -> void:
	if sk == null: return
	var inv := sk.global_transform.affine_inverse()
	for pb in sim.find_children("*", "PhysicalBone3D", true, false):
		var body := pb as Node3D
		if body == null: continue
		var bi := sk.find_bone(String((pb as PhysicalBone3D).bone_name))
		if bi < 0: continue
		sk.set_bone_global_pose(bi, inv * body.global_transform)

# Freeze the pose where it landed: simulation stops and the bones keep the transform they ended on.
func settle() -> void:
	if sim == null or not running: return
	# Stopping the simulator snaps every bone back to its rest pose (measured: hips pose 0.029 -> 0.866 in the next
	# frame), so the landing pose is captured first and re-applied after the stop. That is the whole point of settling:
	# the body stays where it landed instead of standing up in front of the player.
	_frozen.clear()
	for pb in sim.find_children("*", "PhysicalBone3D", true, false):
		var bi := sk.find_bone(String((pb as PhysicalBone3D).bone_name))
		if bi >= 0:
			_frozen[bi] = sk.global_transform.affine_inverse() * (pb as Node3D).global_transform
	sim.physical_bones_stop_simulation()
	running = false
	_hold()

func _hold() -> void:
	for bi in _frozen:
		sk.set_bone_global_pose(bi, _frozen[bi])

# True once a body has been knocked down and has not been put back: while it is simulating, and after it settles.
# Nothing stands a body up again yet - getting up is a separate decision.
func is_down() -> bool:
	return running or not _frozen.is_empty()

func body_count() -> int:
	var n := 0
	if sim == null: return 0
	for pb in sim.find_children("*", "PhysicalBone3D", true, false): n += 1
	return n
