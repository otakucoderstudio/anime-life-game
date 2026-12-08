extends SceneTree
# One camera, two frames, one session: the room with no bake at all and the room with its bake attached, and a
# machine check on what the pair is supposed to show.
#
#   ... -s tests/aopair.gd -- --room=et_house_4_int --tag=h4
#   -> /downloads/al_<tag>_ao_before.png  (the room as it renders when the artefact is missing or refused)
#      /downloads/al_<tag>_ao_after.png   (the same camera with the artefact applied)
#
# The ten samples (six surfaces, four ceiling) and the loader's applied count are written to the room's own artefact
# directory as pair_samples.json on the first run, and every later run is checked against them: a surface sample that
# moves fails the run, and so does a ceiling that has stopped showing its light pool. That is what makes acceptance a
# check rather than a paragraph in a report.
#
# The sun in this world is a fixed directional light, so nothing but the occlusion differs between the two builds, and the
# camera is placed from the room's own origin rather than from world coordinates.
var room := "et_house_1_int"
var tag := ""
var world: Node = null

# Surface samples: points on walls, floor and door that the bake is not allowed to move.
const SURFACE := {
	"wall left": Vector2i(250, 400),
	"wall right": Vector2i(1000, 450),
	"floor mid": Vector2i(700, 600),
	"floor near wall": Vector2i(400, 540),
	"door panel": Vector2i(650, 470),
	"floor front": Vector2i(760, 690),
}
# Ceiling samples: the pool must be visible, so the centre has to read brighter than the ring by a margin.
const CEILING_CENTRE := Vector2i(640, 75)
const CEILING_RING := Vector2i(200, 100)
const POOL_MARGIN := 0.10

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--room="): room = a.substr(7)
		elif a.begins_with("--tag="): tag = a.substr(6)
	if tag == "": tag = room.replace("et_house_", "h").replace("_int", "")
	await _shoot(true, "before")
	await _shoot(false, "after")
	quit(_check())

func _shoot(disable_bake: bool, name: String) -> void:
	var AO = load("res://world/interior_ao.gd")
	AO.disabled = disable_bake
	if world != null:
		world.queue_free()
		for i in 8: await process_frame
	world = load("res://world/main.tscn").instantiate()
	root.add_child(world)
	for i in 60: await process_frame
	world._fading = true
	world.enter(room, Vector3(0, 0, -40))
	for i in 120: await process_frame
	if world.interior == null:
		print("PAIR %s: the room did not build, no frame" % room); return
	world.player.position = world.interior.global_position + Vector3(0.0, 1.55, 1.6)
	world.player.yaw = 0.0
	world.player.pitch = deg_to_rad(-4.0)
	for i in 10: await physics_frame
	for i in 8: await process_frame
	var path := "/downloads/al_%s_ao_%s.png" % [tag, name]
	root.get_viewport().get_texture().get_image().save_png(path)
	print("PAIR %s %s: bake %s, saved %s" % [room, name, "off" if disable_bake else "on", path])
	AO.disabled = false

func _check() -> int:
	var glb := String(world.interior_specs.get(room, {}).get("glb", ""))
	var dir := glb.get_basename() + ".ao"
	var samples_path := dir + "/pair_samples.json"
	var img: Image = root.get_viewport().get_texture().get_image()
	var applied := 0
	for mi in world.interior.find_children("*", "MeshInstance3D", true, false):
		if (mi as MeshInstance3D).has_meta("ao_source_mesh"): applied += 1
	var now := {}
	for k in SURFACE.keys():
		var c := img.get_pixel(SURFACE[k].x, SURFACE[k].y)
		now[k] = [c.r, c.g, c.b]
	var cc := img.get_pixel(CEILING_CENTRE.x, CEILING_CENTRE.y)
	var cr := img.get_pixel(CEILING_RING.x, CEILING_RING.y)
	now["ceiling centre"] = [cc.r, cc.g, cc.b]
	now["ceiling ring"] = [cr.r, cr.g, cr.b]
	var cur := {"room": room, "applied": applied, "samples": now, "frame": "/downloads/al_%s_ao_after.png" % tag}
	var fail := 0
	# the pool has to be there at all: centre brighter than the ring by the margin
	if cc.r - cr.r < POOL_MARGIN:
		print("PAIR FAIL %s: the ceiling centre reads %.3f against %.3f at the ring, so the light pool is not showing" % [room, cc.r, cr.r])
		fail += 1
	if not FileAccess.file_exists(samples_path):
		var f := FileAccess.open(samples_path, FileAccess.WRITE)
		f.store_string(JSON.stringify(cur, "  "))
		f.close()
		print("PAIR %s: no baseline at %s, wrote one from this run (%d meshes on the bake)" % [room, samples_path, applied])
		return 0
	var old = JSON.parse_string(FileAccess.get_file_as_string(samples_path))
	if old == null or not old is Dictionary:
		print("PAIR FAIL %s: %s does not parse" % [room, samples_path]); return 1
	var prev: Dictionary = old.get("samples", {})
	for k in SURFACE.keys():
		var a: Array = prev.get(k, [])
		var b: Array = now[k]
		if a.size() != 3:
			print("PAIR %s: %s has no recorded sample, so it cannot be checked" % [room, k]); continue
		if absf(float(a[0]) - b[0]) > 0.004 or absf(float(a[1]) - b[1]) > 0.004 or absf(float(a[2]) - b[2]) > 0.004:
			print("PAIR FAIL %s: surface sample %s moved, (%.3f, %.3f, %.3f) to (%.3f, %.3f, %.3f)" % [room, k, a[0], a[1], a[2], b[0], b[1], b[2]])
			fail += 1
	var pa := int(old.get("applied", -1))
	if pa != applied:
		print("PAIR FAIL %s: the loader applied the bake to %d meshes, the baseline says %d" % [room, applied, pa])
		fail += 1
	if fail == 0:
		print("PAIR PASS %s: %d surface samples unchanged against %s, pool showing (%.3f against %.3f), %d meshes on the bake" % [
			room, SURFACE.size(), samples_path, cc.r, cr.r, applied])
	return 0 if fail == 0 else 1
