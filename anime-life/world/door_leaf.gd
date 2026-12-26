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
#
# TWO HOUSES, TWO PIVOTS, AND THE PIVOT IS NOT THE RECORD'S DEFAULT. H1's leaf hangs on its min-x edge and the record's
# leaf_split bounds (min x, min y, max z) happen to give that. H4's does not: its leaf spans x -0.5000..0.5000 and its
# twelve metal triangles sit at x -0.4300..-0.3300, y 0.9950..1.0150, protruding 0.0300 past the timber's +z face at
# z -2.2080. A handle sits at the free edge, so H4's free edge is -0.5000 and its hinge is +0.5000 - the opposite end
# from the bounds rule. Its doors_note says the leaf swings inward toward +z, and with the hinge at +x and the panel
# extending toward -x, inward is +90 about +Y, the opposite sign from H1's -90.
#
# So hinge, swing sign, leaf source and blocker size are arguments, not constants: design says which end a door hangs on,
# this file only swings it.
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

# PER-INSTALL VALUES. Empty means this house's own constants above (H1).
var _hinge := HINGE
var _open_deg := OPEN_DEG
var _leaf_w := LEAF_W
var _leaf_h := LEAF_H

var shut := true
var _t := 0.0                 # 0 = shut, 1 = open
var _pivot: Node3D
var _body: StaticBody3D
var _shape: CollisionShape3D

# cfg keys, all optional:
#   hinge: Vector3 (room-local), swing_deg: float, leaf_node: String (adopt the room's own node by this name),
#   leaf_w/leaf_h: float, blocker: Vector3 (size), blocker_offset: Vector3 (centre, pivot space)
func setup(parent: Node3D, cfg: Dictionary = {}) -> void:
	name = "HouseDoor"
	_hinge = cfg.get("hinge", HINGE)
	_open_deg = float(cfg.get("swing_deg", OPEN_DEG))
	_leaf_w = float(cfg.get("leaf_w", LEAF_W))
	_leaf_h = float(cfg.get("leaf_h", LEAF_H))
	position = _hinge
	_pivot = Node3D.new(); _pivot.name = "Pivot"; add_child(_pivot)
	var leaf_node := String(cfg.get("leaf_node", ""))
	if leaf_node != "":
		_setup_from_room(parent, leaf_node, cfg)
		return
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
	_finish_setup(parent, cfg)

# THE LEAF COMES FROM THE ROOM ITSELF when the interior already carries it as its own node. Reparented with its global
# transform kept, so the closed pose is exactly where its triangles sat before - leaf_split's own words are that identity
# transforms mean the closed pose is unchanged, and this does not disturb that.
func _setup_from_room(parent: Node3D, leaf_node: String, cfg: Dictionary) -> void:
	var found: Node3D = null
	for n in parent.find_children("*", "MeshInstance3D", true, false):
		if String((n as MeshInstance3D).name) == leaf_node: found = n as Node3D; break
	if found == null:
		push_error("DOORLEAF: this room has no node named '%s', so no door is installed" % leaf_node)
		queue_free()
		return
	# SELF GOES INTO THE TREE BEFORE THE LEAF IS MOVED. Reparenting with keep_global while this node is still outside
	# the tree reads the door's own transform as identity, so the leaf keeps a world pose that then gets offset by the
	# hinge a second time when the door is added: the leaf lands displaced by exactly the hinge vector. It was measured
	# doing that - a 0.0750 m thick panel whose global z came out 2.2 m behind the blocker's - and this is the fix.
	if not is_inside_tree(): parent.add_child(self)
	found.reparent(_pivot, true)
	_finish_setup(parent, cfg, found)

func _finish_setup(parent: Node3D, cfg: Dictionary, leaf: Node3D = null) -> void:
	# the leaf stops the player while it is shut. One box on the panel's own plane, disabled the moment it opens
	# enough to walk past, so the doorway is never blocked by a door that is visibly open.
	_body = StaticBody3D.new(); _body.name = "DoorBlocker"
	_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = cfg.get("blocker", Vector3(_leaf_w, _leaf_h, 0.06))
	_shape.shape = bs
	_shape.position = cfg.get("blocker_offset", Vector3(_leaf_w * 0.5, _leaf_h * 0.5, 0.0))
	_body.add_child(_shape)
	_pivot.add_child(_body)
	if not is_inside_tree(): parent.add_child(self)
	_apply(0.0)
	print("DOORLEAF: placed at %s, leaf %.4f x %.4f, swing %.1f deg over %.2f s, source %s" % [
		str(_hinge), _leaf_w, _leaf_h, _open_deg, SWING_TIME, "room node '%s'" % String(cfg.get("leaf_node", "")) if cfg.has("leaf_node") else LEAF_GLB])

func toggle() -> void:
	shut = not shut
	print("DOORLEAF: %s" % ("shutting" if shut else "opening"))
	_swing()

# how far the player is from this door, in the room's own frame, so the prompt can offer it
func distance_to(local_pos: Vector3) -> float:
	return Vector2(local_pos.x - _hinge.x, local_pos.z - _hinge.z).length()

# THE SWING RUNS ON A TWEEN, NOT ON _process. A tween is owned by the node's tree and does not depend on the node's own
# process callback, which is the thing that failed on the first attempt: the pivot sat at 0 degrees through sixty frames
# with no _process call at all. The angle is clamped at the design command; it never goes past 90.
var _tween: Tween

func _swing() -> void:
	var target := _open_deg if not shut else 0.0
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
	_pivot.rotation_degrees.y = _open_deg * t
	if _body != null:
		# solid while shut; released at 25 degrees, well before the leaf could catch a body in the opening
		_body.process_mode = Node.PROCESS_MODE_INHERIT
		_shape.disabled = t > 0.28
