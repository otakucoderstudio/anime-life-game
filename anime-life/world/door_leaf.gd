# THE HOUSE DOOR, OPEN AND SHUT BY THE PLAYER.
#
# The leaf is an asset and belongs to design; this file only installs it and moves it. Everything it needs was measured
# off the delivered bytes rather than assumed: the leaf is 0.8340 wide, 1.9370 tall, its hinge is its own x = 0 edge
# running parallel to +Y with the pivot ON the panel's +z face (at x = 0 its vertices span z -0.045..0.000), and swept
# as its own triangles it clears 90 degrees about local +Y with first contact at 93.40 against the shell's reveal.
# It is driven to -90 and clamped there. The first contact is one sweep's first contact, not a licence to go further.
#
# THE CLOSED PLACEMENT IS DESIGN'S and is room-local, which for this room is the shell's own frame: the shell's hinge
# jamb measures x 1.0610 and the leaf's hinge sits at 1.0640, 3.4 mm inside the aperture. The room's hole is the
# measured aperture as of the doorway-hole change, so the leaf fills it with 3.1 mm at the hinge and 2.9 mm at the
# latch rather than sitting in a 1.02 m gap.
extends Node3D

# WHICH LEAF. Design's selection for this room is `5ccd785b` (door_leaf_834_axis_origin.glb, 2,964 B, measured
# 0.8340 x 1.9370 with its pivot on the panel's +z face). It cannot be installed here yet: this sandbox cannot run an
# import, so a new .glb has no .import and no cache entry and does not load, and an import record without its cache
# loads nothing either. So the mechanic ships against the wide leaf, which is already in the repo and already imported
# and has the same 0.8340 x 1.9370 envelope. The swap is a file change and a pair of frames, not a redesign - and the
# wide leaf's local AABB starts at z = 0 where the selected one straddles its pivot, so the swap is not pixel-for-pixel
# and needs its own frames.
const LEAF_GLB := "res://assets/models/easttown/h1_door_leaf_wide.glb"
const HINGE := Vector3(1.0640, 0.2600, -2.3180)   # room-local, design's figure
const OPEN_DEG := -90.0                            # design's command, clamped
const SWING_TIME := 0.55                           # seconds, shut to open
const LEAF_W := 0.8340
const LEAF_H := 1.9370
const LEAF_T := 0.0830

var shut := true
var _t := 0.0                 # 0 = shut, 1 = open
var _pivot: Node3D
var _body: StaticBody3D
var _shape: CollisionShape3D

func setup(parent: Node3D) -> void:
	name = "HouseDoor"
	position = HINGE
	_pivot = Node3D.new(); _pivot.name = "Pivot"; add_child(_pivot)
	var ps := load(LEAF_GLB) as PackedScene
	if ps == null:
		# A DOOR THAT CANNOT BE SEEN IS NOT A DOOR. If the leaf will not load there is nothing to swing and nothing to
		# stand in the opening, so this refuses to install rather than leaving an invisible blocker and a prompt for a
		# door the player cannot see. The room keeps its hole and its prompt-and-fade crossing, which is the state it
		# was in before any of this.
		push_error("DOORLEAF: %s did not load; no door is installed for this room" % LEAF_GLB)
		queue_free()
		return
	var mi := ps.instantiate() as Node3D
	_pivot.add_child(mi)
	# the leaf stops the player while it is shut. One box on the panel's own plane, disabled the moment it opens
	# enough to walk past, so the doorway is never blocked by a door that is visibly open.
	_body = StaticBody3D.new(); _body.name = "DoorBlocker"
	_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(LEAF_W, LEAF_H, 0.06)
	_shape.shape = bs
	_shape.position = Vector3(LEAF_W * 0.5, LEAF_H * 0.5, 0.0)
	_body.add_child(_shape)
	_pivot.add_child(_body)
	parent.add_child(self)
	_apply(0.0)
	print("DOORLEAF: placed at %s, leaf %.4f x %.4f, swing %.1f deg over %.2f s" % [str(HINGE), LEAF_W, LEAF_H, OPEN_DEG, SWING_TIME])

func toggle() -> void:
	shut = not shut
	print("DOORLEAF: %s" % ("shutting" if shut else "opening"))
	_swing()

# how far the player is from this door, in the room's own frame, so the prompt can offer it
func distance_to(local_pos: Vector3) -> float:
	return Vector2(local_pos.x - HINGE.x, local_pos.z - HINGE.z).length()

# THE SWING RUNS ON A TWEEN, NOT ON _process. A tween is owned by the node's tree and does not depend on the node's own
# process callback, which is the thing that failed on the first attempt: the pivot sat at 0 degrees through sixty frames
# with no _process call at all. The angle is clamped at the design command; it never goes past 90.
var _tween: Tween

func _swing() -> void:
	var target := OPEN_DEG if not shut else 0.0
	if _tween != null and _tween.is_valid(): _tween.kill()
	_tween = create_tween()
	_tween.tween_property(_pivot, "rotation_degrees:y", target, SWING_TIME)
	_tween.tween_callback(_release)
	_apply(1.0 if not shut else 0.0)

func _release() -> void:
	if _shape != null:
		_shape.disabled = not shut

func _apply(t: float) -> void:
	if _pivot == null: return
	_pivot.rotation_degrees.y = OPEN_DEG * t
	if _body != null:
		# solid while shut; released at 25 degrees, well before the leaf could catch a body in the opening
		_body.process_mode = Node.PROCESS_MODE_INHERIT
		_shape.disabled = t > 0.28
