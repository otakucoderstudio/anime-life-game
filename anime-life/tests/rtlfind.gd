extends SceneTree
# Which node actually holds the keeper's line, and is it drawn mirrored? Lists every Label/Label3D in the tree whose text
# contains the marker, with its class, path, whether it is inside a CanvasLayer, its global basis determinant and scale.
func _initialize():
	var m = load("res://world/main.tscn").instantiate(); root.add_child(m)
	for i in 20: await process_frame
	m.enter("cafe", Vector3(0, 0.1, 0))
	for i in 20: await physics_frame
	var marker := String.chr(0x062D)
	var cam: Camera3D = null
	for c in m.player.find_children("*", "Camera3D", true, false): cam = c; break
	for n in m.find_children("*", "", true, false):
		var t := ""
		if n is Label3D: t = (n as Label3D).text
		elif n is Label: t = (n as Label).text
		elif n is RichTextLabel: t = (n as RichTextLabel).text
		if t == "": continue
		if not t.contains(marker) and not t.contains("قول"): continue
		var in_layer := false; var p: Node = n.get_parent()
		while p != null:
			if p is CanvasLayer: in_layer = true; break
			p = p.get_parent()
		var det := 0.0; var sc := Vector3.ZERO; var bb := -1
		if n is Node3D:
			det = (n as Node3D).global_transform.basis.determinant()
			sc = (n as Node3D).global_transform.basis.get_scale()
		if n is Label3D: bb = (n as Label3D).billboard
		print("RTLFIND class=%s canvaslayer=%s billboard=%d det=%+.3f scale=%s path=%s" % [n.get_class(), str(in_layer), bb, det, str(sc), str(m.get_path_to(n))])
	quit()
