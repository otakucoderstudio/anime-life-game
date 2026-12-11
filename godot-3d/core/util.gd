class_name ALUtil
extends RefCounted
## Stateless helpers shared by the world builders: mesh factories, chunk math and
## bounds. Nothing here touches scene state; every helper takes explicit
## arguments and returns a value, so it is safe to call from any builder.

static func chunk_o(o:Vector3)->Vector3:
	return Vector3(floor(o.x/45.0)*45.0+22.5,0,floor(o.z/45.0)*45.0+22.5)

static func box_mesh(x:float,y:float,z:float)->BoxMesh:
	var b:=BoxMesh.new(); b.size=Vector3(x,y,z); return b

static func cap(r:float,h:float)->CapsuleMesh:
	var m:=CapsuleMesh.new(); m.radius=r; m.height=h; m.radial_segments=10; m.rings=3; return m

static func sph(r:float)->SphereMesh:
	var m:=SphereMesh.new(); m.radius=r; m.height=r*2; m.radial_segments=12; m.rings=6; return m

static func node_aabb(n:Node)->AABB:
	var bb:=AABB(); var first:=true
	for mi in n.find_children('*','MeshInstance3D',true,false):
		var a:AABB=(mi as MeshInstance3D).global_transform*(mi as MeshInstance3D).get_aabb()
		if first: bb=a; first=false
		else: bb=bb.merge(a)
	return bb
