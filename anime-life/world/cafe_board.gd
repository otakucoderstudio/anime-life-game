extends Node3D
# THE CAFE MENU BOARD, as its own quad with Hotaru's board texture. One quad, two triangles, one material, one draw call.
#
# WHY A QUAD AND NOT A CLASS. The board is not reachable by classifying the shell: the GLB is one mesh, one surface, one
# material, and the board is 8 coplanar triangles inside it at z 3.00. Measured, not assumed - a loose colour scan found 16
# candidates and 8 of them form this rectangle, the other 8 being a small sign at 3.0-3.2 m on the opposite wall.
#
# THE RECTANGLE, measured from the mesh: x 0.20 .. 1.90 (1.70 m wide), y 1.50 .. 2.60 (1.10 m tall), on the z 3.00 wall
# facing into the room. 1.70 m is the maximum width Hotaru allowed herself on a 2048 island.
#
# IT SITS 5 MM PROUD of the wall face. The board face is coplanar at z 3.00 and the frame around it stands 50 mm off, so a
# quad on the plane itself would z-fight with the face it is covering.
const BOARD_TEX := "res://assets/textures/cafe/menu_board_face_1200mm_2048x1092.png"
const X0 := 0.20
const X1 := 1.90
const Y0 := 1.50
const Y1 := 2.60
const Z := 2.995          # 5 mm in front of the z 3.00 face

func build() -> bool:
	if OS.get_environment("AL_BOARD") == "0": return false
	var tex = load(BOARD_TEX)
	if tex == null: return false
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# v = 0 at the top row: Hotaru's generators write UVs by hand with v 0 at the top, and a PlaneMesh would stand up
	# upside down, which is the mistake this comment exists to stop anyone repeating
	var a := Vector3(X0, Y1, Z)   # top left
	var b := Vector3(X1, Y1, Z)   # top right
	var c := Vector3(X1, Y0, Z)   # bottom right
	var d := Vector3(X0, Y0, Z)   # bottom left
	# u runs from 1 at the left edge to 0 at the right, because this wall is seen from -z looking toward +z, where world +x
	# is on the viewer's left. Mapping u straight to +x put her text on the board mirrored, which the first render showed.
	_vert(st, a, Vector2(1, 0))
	_vert(st, b, Vector2(0, 0))
	_vert(st, c, Vector2(0, 1))
	_vert(st, a, Vector2(1, 0))
	_vert(st, c, Vector2(0, 1))
	_vert(st, d, Vector2(1, 1))
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.9
	var mi := MeshInstance3D.new()
	mi.name = "BoardFace"
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)
	return true

func _vert(st: SurfaceTool, v: Vector3, uv: Vector2) -> void:
	st.set_normal(Vector3(0, 0, -1))   # faces into the room, which is the -z direction on this wall
	st.set_uv(uv)
	st.add_vertex(v)
