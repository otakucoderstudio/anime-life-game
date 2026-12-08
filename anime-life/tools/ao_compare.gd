extends SceneTree
# Compare two baked artefact directories, mesh by mesh, and say what moved.
#
#   Godot_v4.3-stable_linux.x86_64 --path anime-life --headless -s tools/ao_compare.gd -- \
#       --a=res://assets/models/easttown/interiors/et_house_4_int.ao --b=res://.tmp_h4check
#
# The acceptance test for a bake rewrite is "the occlusion comes out the same". That is only a useful test if the answer
# is one command rather than a report somebody wrote by hand once, so this prints one line per mesh: identical, or the
# number that moved. It compares the values the bake produced (data_hash), the vertex count, and whether the mesh was
# baked at all, and it prints both output hashes so a moved hash is never left unexplained.
#
# Exit code is 1 when anything differs, so a caller can gate on it.

var dir_a := ""
var dir_b := ""

func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--a="): dir_a = a.substr(4)
		elif a.begins_with("--b="): dir_b = a.substr(4)
	if dir_a == "" or dir_b == "":
		print("AO COMPARE needs --a=<dir> and --b=<dir>")
		quit(2); return
	var ma := _manifest(dir_a)
	var mb := _manifest(dir_b)
	if ma.is_empty() or mb.is_empty():
		quit(2); return
	var rows_a := _by_key(ma)
	var rows_b := _by_key(mb)
	var keys: Array = rows_a.keys()
	for k in rows_b.keys():
		if not keys.has(k): keys.append(k)
	keys.sort()
	var same := 0
	var moved: Array = []
	for k in keys:
		var x: Dictionary = rows_a.get(k, {})
		var y: Dictionary = rows_b.get(k, {})
		var diffs := PackedStringArray()
		if x.is_empty(): diffs.append("only in b")
		elif y.is_empty(): diffs.append("only in a")
		else:
			if bool(x.get("baked", false)) != bool(y.get("baked", false)):
				diffs.append("baked %s -> %s" % [str(x.get("baked", false)), str(y.get("baked", false))])
			if int(x.get("verts", 0)) != int(y.get("verts", 0)):
				diffs.append("verts %d -> %d" % [int(x.get("verts", 0)), int(y.get("verts", 0))])
			var ha := String(x.get("data_hash", ""))
			var hb := String(y.get("data_hash", ""))
			if ha != hb:
				diffs.append("data_hash %s -> %s" % [ha.substr(0, 12) if ha != "" else "(none)", hb.substr(0, 12) if hb != "" else "(none)"])
			if String(x.get("reason", "")) != String(y.get("reason", "")):
				diffs.append("reason changed")
		if diffs.is_empty():
			same += 1
			print("identical  %s" % k)
		else:
			moved.append(k)
			print("MOVED      %s: %s" % [k, "; ".join(diffs)])
	print("AO COMPARE %s vs %s" % [dir_a, dir_b])
	print("AO COMPARE output_hash %s vs %s" % [String(ma.get("output_hash", "?")), String(mb.get("output_hash", "?"))])
	print("AO COMPARE %d meshes, %d identical, %d moved%s" % [keys.size(), same, moved.size(),
		(": " + ", ".join(PackedStringArray(moved))) if moved.size() > 0 else ""])
	quit(0 if moved.is_empty() else 1)

func _manifest(dir: String) -> Dictionary:
	var p := dir.rstrip("/") + "/manifest.json"
	if not FileAccess.file_exists(p):
		print("AO COMPARE %s has no manifest.json" % dir)
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(p))
	if parsed == null or not parsed is Dictionary:
		print("AO COMPARE %s does not parse" % p)
		return {}
	return parsed

func _by_key(man: Dictionary) -> Dictionary:
	var out := {}
	for m in man.get("meshes", []):
		out[String(m.get("key", ""))] = m
	return out
