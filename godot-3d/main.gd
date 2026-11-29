extends Node3D
var toon:Shader=load("res://toon.gdshader")
var outl:Shader=load("res://outline.gdshader")
var player:Node3D
var pbody:CharacterBody3D
var arml:Node3D; var armr:Node3D; var legl:Node3D; var legr:Node3D
var cam:Camera3D
var joy_vec:=Vector2.ZERO
var joy_id:=-1
var look_id:=-1
var look_last:=Vector2.ZERO
var cam_yaw:=0.0
var cam_pitch:=0.0
var cam_fp:=false
var fp_pitch:=0.0
var fp_btn:Button=null
var joy_center:=Vector2.ZERO
var knob:Control; var base:Control
var walk_t:=0.0
var last_min:=-1
var mode:='select'
var ui:CanvasLayer
var scene_layer:Control
var scene_lines:Array=[]
var scene_i:=0
var scene_done:={}
var sc_bg:TextureRect; var sc_name:Label; var sc_txt:Label; var sc_face:TextureRect; var hud_face:TextureRect; var hud_name:Label
var select_layer:Control
var who_pick:='girl'
var stats:={'الدراسة':50,'العلاقات':50,'الصحة':50,'الفلوس':50,'المجتمع':50}
var stats_layer:Control
var choice_btns:Array=[]
var stat_lbls:Array=[]
var choices_on:=false
var hud_time:Label; var hud_clock:Control; var hud_min:=480.0
var petals:CPUParticles3D
var petals_gpu:GPUParticles3D

var mcache:={}
var no_outline:=false
func mat(c:Color, outline:=true, th:=0.025)->Material:
	if no_outline: outline=false
	var key:=str(c)+str(outline)+str(th)
	if mcache.has(key): return mcache[key]
	var m:=ShaderMaterial.new(); m.shader=toon; m.set_shader_parameter("albedo",c)
	if outline:
		var o:=ShaderMaterial.new(); o.shader=outl; o.set_shader_parameter("thickness",th); m.next_pass=o; reg_outl(m,o,"w")
	mcache[key]=m
	return m
var batching:=false
var batches:={}
func mesh_xf(parent:Node,m:Mesh,c:Color,xf:Transform3D,outline:=true,th:=0.025)->MeshInstance3D:
	var mt:=mat(c,outline,th)
	if batching and (parent==self or (parent is Node3D and parent.get_parent()==self and parent!=player)):
		var pxf:Transform3D=Transform3D.IDENTITY if parent==self else (parent as Node3D).transform
		var fx_:=pxf*xf; bt(mt,fx_.origin).append_from(m,0,Transform3D(Basis(),-ALUtil.chunk_o(fx_.origin))*fx_)
		return MeshInstance3D.new()
	var n:=MeshInstance3D.new(); n.mesh=m; n.material_override=mt; n.transform=xf; parent.add_child(n); return n
func bt(mt:Material,o:Vector3)->SurfaceTool:
	var key:=str(mt.get_instance_id())+"_"+str(int(floor(o.x/45.0)))+"_"+str(int(floor(o.z/45.0)))
	if not batches.has(key): batches[key]={"mt":mt,"st":SurfaceTool.new(),"o":ALUtil.chunk_o(o)}
	return batches[key].st
func occ_audit():
	var n:=0
	for a in range(occ.size()):
		for b in range(a+1,occ.size()):
			var p:Array=occ[a]; var q:Array=occ[b]
			if p[1]>q[0]+0.02 and p[0]<q[1]-0.02 and p[3]>q[2]+0.02 and p[2]<q[3]-0.02:
				n+=1; print("OVL ",p," ",q)
	print("OCC lots=",occ.size()," overlaps=",n)
func flush_batches():
	for k in batches.keys():
		var e:Dictionary=batches[k]
		var st:SurfaceTool=e.st
		var n:=MeshInstance3D.new(); n.mesh=st.commit(); n.material_override=e.mt; n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.position=e.o; n.visibility_range_end=(85.0 if absf(e.o.x)<400 else 0.0); add_child(n); chunks.append(n)
	batches.clear(); batching=false
func mesh(parent:Node,m:Mesh,c:Color,pos:=Vector3.ZERO,outline:=true,th:=0.025)->MeshInstance3D:
	if batching: return mesh_xf(parent,m,c,Transform3D(Basis(),pos),outline,th)
	var n:=MeshInstance3D.new(); n.mesh=m; n.material_override=mat(c,outline,th); n.position=pos; parent.add_child(n); return n
func box(parent:Node,size:Vector3,c:Color,pos:Vector3,outline:=true)->MeshInstance3D:
	var b:=BoxMesh.new(); b.size=size; return mesh(parent,b,c,pos,outline,0.04)

var loading_layer:CanvasLayer=null
func _ready():
	RenderingServer.global_shader_parameter_add('snow',RenderingServer.GLOBAL_VAR_TYPE_FLOAT,0.0)
	if not ('shot' in OS.get_cmdline_user_args()):
		loading_layer=CanvasLayer.new(); loading_layer.layer=100; add_child(loading_layer)
		var lbg:=ColorRect.new(); lbg.color=Color(0.1,0.08,0.18); lbg.set_anchors_preset(Control.PRESET_FULL_RECT); loading_layer.add_child(lbg)
		var llb:=Label.new(); llb.text="جاري التحميل...\nأنمي لايف"; llb.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; llb.vertical_alignment=VERTICAL_ALIGNMENT_CENTER; llb.set_anchors_preset(Control.PRESET_FULL_RECT); llb.add_theme_font_size_override("font_size",44); llb.add_theme_color_override("font_color",Color(1,0.85,0.95)); loading_layer.add_child(llb)
		await get_tree().process_frame
		await get_tree().process_frame
	RenderingServer.global_shader_parameter_add('night',RenderingServer.GLOBAL_VAR_TYPE_FLOAT,0.0)
	env=Environment.new()
	var sky:=ProceduralSkyMaterial.new()
	sky.sky_top_color=Color(0.2,0.5,0.95); sky.sky_horizon_color=Color(0.8,0.9,1.0); sky.ground_horizon_color=Color(0.85,0.9,0.95); sky.ground_bottom_color=Color(0.6,0.65,0.7)
	var s:=Sky.new(); psm=PanoramaSkyMaterial.new(); psm.panorama=load('res://models/sky.hdr'); s.sky_material=psm
	env.background_mode=Environment.BG_SKY; env.sky=s
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color=Color(0.86,0.9,1.0); env.ambient_light_energy=0.36
	env.glow_enabled=true; env.glow_intensity=0.35; env.glow_bloom=0.08; env.glow_hdr_threshold=0.9; env.glow_blend_mode=Environment.GLOW_BLEND_MODE_SOFTLIGHT; env.tonemap_mode=Environment.TONE_MAPPER_FILMIC; env.tonemap_exposure=0.7; env.adjustment_enabled=true; env.adjustment_saturation=1.1; env.adjustment_contrast=1.15; env.adjustment_brightness=1.03
	env.fog_enabled=true; env.fog_light_color=Color(0.86,0.92,1.0); env.fog_density=0.005
	var we:=WorldEnvironment.new(); we.environment=env; add_child(we)
	sun=DirectionalLight3D.new(); sun.rotation_degrees=Vector3(-26,-48,0); sun.light_color=Color(1,0.84,0.6); sun.light_energy=0.7; sun.shadow_enabled=true; sun.directional_shadow_max_distance=38; sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; sun.shadow_blur=1.6; sun.light_energy=0.85; sun.shadow_opacity=0.75; add_child(sun)
	if OS.has_feature('mobile'):
		Engine.max_fps=60
	gfx_load()
	if 'hq' in OS.get_cmdline_user_args(): gfx_set_preset(2)
	for a in OS.get_cmdline_user_args():
		if a.begins_with('gfx'): gfx_set_preset(clampi(int(a.substr(3)),0,3))
	build_street()
	build_player()
	spawn_kickables()
	no_outline=false
	cam=Camera3D.new(); cam.fov=55; cam.far=300.0; add_child(cam); spawn_petals()
	build_ui(); refresh_hud_time()
	set_view(cam_fp)
	fps_lbl=Label.new(); fps_lbl.position=Vector2(get_viewport().get_visible_rect().size.x*0.5-90,4); fps_lbl.add_theme_font_size_override('font_size',22); fps_lbl.add_theme_color_override('font_color',Color(1,1,0.6)); fps_lbl.add_theme_color_override('font_outline_color',Color(0,0,0)); fps_lbl.add_theme_constant_override('outline_size',6); fps_lbl.visible=false; ui.add_child(fps_lbl)
	var ft:=Timer.new(); ft.wait_time=1.0; ft.autostart=true; ft.timeout.connect(fps_tick); add_child(ft)
	apply_gfx()
	var vg:=TextureRect.new(); vg.texture=load('res://art/vignette.png'); vg.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; vg.size=get_viewport().get_visible_rect().size; vg.mouse_filter=Control.MOUSE_FILTER_IGNORE; ui.add_child(vg); ui.move_child(vg,0)
	petal_fx()
	build_select(); build_title(); build_intro(); build_scene_ui(); build_phone(); spawn_npcs(); spawn_peds(); spawn_cars(); build_audio()
	gfx_cull_build(); apply_gfx()
	if 'shot' in OS.get_cmdline_user_args() and not ('select' in OS.get_cmdline_user_args() or 'title' in OS.get_cmdline_user_args()): pick('girl')
	if loading_layer!=null: loading_layer.queue_free(); loading_layer=null
	if player!=null and in_room=='': pbody.velocity=Vector3.ZERO; player.position.y=maxf(player.position.y,0.0)

var jp:Font=load("res://fonts/jp_s.ttf")
var ar:Font=ar_font()
func ar_font()->Font:
	# Cairo Bold (OFL) is the game font; falls back to the old Tajawal file if the font is missing. Japanese glyphs come from the subset font.
	if not ResourceLoader.exists("res://fonts/Cairo-Bold.ttf"): return load("res://fonts/arabic.ttf")
	var f:=load("res://fonts/Cairo-Bold.ttf") as FontFile
	var fb:Array[Font]=[]
	fb.append(load("res://fonts/jp_s.ttf"))
	f.fallbacks=fb
	return f
func _enter_tree(): ThemeDB.fallback_font=ar
func tag(txt:String,pos:Vector3,rot_y:float,size:float,col:Color,font:Font,outline:=Color(0.15,0.1,0.2)):
	var l:=Label3D.new(); l.text=txt; l.font=font; l.font_size=96; l.pixel_size=size; l.position=pos; l.rotation_degrees.y=rot_y
	l.modulate=Color(col.r*1.5,col.g*1.5,col.b*1.5,col.a); l.shaded=false; l.outline_modulate=outline; l.outline_size=16; add_child(l)
func line(a:Vector3,b:Vector3,r:float,c:Color):
	var m:=CylinderMesh.new(); m.top_radius=r; m.bottom_radius=r; m.height=a.distance_to(b); m.radial_segments=4; m.rings=1
	var up:=(b-a).normalized(); var ax:=Vector3.UP.cross(up); var bs:=Basis()
	if ax.length()>0.001: bs=Basis(ax.normalized(),acos(clamp(Vector3.UP.dot(up),-1,1)))
	mesh_xf(self,m,c,Transform3D(bs,(a+b)/2),false)
func wire(a:Vector3,b:Vector3,sag:float):
	var prev=a
	for i in range(1,5):
		var t=i/4.0; var p=a.lerp(b,t); p.y-=sag*sin(t*PI)
		line(prev,p,0.015,Color(0.12,0.12,0.15)); prev=p

var pshader:Shader
# world outline passes: each one doubles the draw calls of its mesh, so the graphics preset can switch them off (0 none, 1 no trees, 2 all)
var outl_regs:Array=[]
func reg_outl(m:ShaderMaterial,o:ShaderMaterial,cat:String):
	outl_regs.append([m,o,cat])
	if not gs.is_empty(): apply_outlines()
func apply_outlines():
	var lv:int=int(gs.get("ol",2 if gfx_preset>=2 else (1 if gfx_preset==1 else 0)))
	for r in outl_regs:
		var on:bool=(lv>=2) or (lv==1 and r[2]!="t")
		(r[0] as ShaderMaterial).next_pass=(r[1] if on else null)
var pmats:={}
var pmeshes:={}
func pmat(tint:Color,acc:Color,glow:=0.0)->Material:
	var key:=str([tint,acc,glow])
	if pmats.has(key): return pmats[key]
	if pshader==null: pshader=load("res://prop.gdshader")
	var m:=ShaderMaterial.new(); m.shader=pshader
	m.set_shader_parameter("glow",glow); m.set_shader_parameter("tint",Vector3(tint.srgb_to_linear().r,tint.srgb_to_linear().g,tint.srgb_to_linear().b)); m.set_shader_parameter("accent",Vector3(acc.srgb_to_linear().r,acc.srgb_to_linear().g,acc.srgb_to_linear().b))
	var o:=ShaderMaterial.new(); o.shader=outl; o.set_shader_parameter("thickness",0.035); m.next_pass=o; reg_outl(m,o,"w")
	pmats[key]=m; return m
# Load a model scene; a missing file (some district packs are not shipped) gives an empty Node3D instead of a crash.
func inst3(path:String)->Node3D:
	if ResourceLoader.exists(path):
		var ps=load(path) as PackedScene
		if ps!=null:
			var n=ps.instantiate()
			if n is Node3D: return n
			if n!=null: n.free()
	push_warning("missing model: "+path)
	return Node3D.new()

func pglb(name:String,pos:Vector3,ry:float,tint:=Color(1,1,1),acc:=Color(1,1,1),sc:=1.0):
	if not pmeshes.has(name):
		var inst:Node=inst3("res://props/"+name+".glb")
		var f:={}; _collect(inst,f); pmeshes[name]=(f.values()[0] as MeshInstance3D).mesh; inst.free()
	var xf:=Transform3D(Basis(Vector3.UP,deg_to_rad(ry)).scaled(Vector3.ONE*sc),pos); var mt:=pmat(tint,acc,1.0 if (name.begins_with('bld') or name=='lamp') else 0.0)
	if batching:
		bt(mt,pos).append_from(pmeshes[name],0,Transform3D(Basis(),-ALUtil.chunk_o(pos))*xf)
	else:
		var n:=MeshInstance3D.new(); n.mesh=pmeshes[name]; n.material_override=mt; n.transform=xf; add_child(n)

func strip(ns:bool,c:float,t0:float,t1:float,gaps:Array,ag:Array=[]):
	var len:=absf(t1-t0); var mid:=(t0+t1)*0.5
	var P=func(off:float,t:float,y:float)->Vector3: return Vector3(c+off,y,t) if ns else Vector3(t,y,c+off)
	var S=func(w:float,l:float,h:float)->Vector3: return Vector3(w,h,l) if ns else Vector3(l,h,w)
	# asphalt: one slab, or segments when asphalt gaps (ag) are given
	var acuts:=[[minf(t0,t1),maxf(t0,t1)]]
	for g in ag:
		var gl2:=minf(g.x,g.y); var gh2:=maxf(g.x,g.y); var na:=[]
		for sg in acuts:
			if gh2<=sg[0] or gl2>=sg[1]: na.append(sg)
			else:
				if gl2>sg[0]: na.append([sg[0],gl2])
				if gh2<sg[1]: na.append([gh2,sg[1]])
		acuts=na
	for sg in acuts:
		box(self,S.call(13.0,sg[1]-sg[0],0.2),Color(0.36,0.35,0.4),P.call(0.0,(sg[0]+sg[1])*0.5,-0.1),false)
	# segments between gaps
	var lo:=minf(t0,t1); var hi:=maxf(t0,t1)
	var cuts:=[[lo,hi]]
	for g in gaps:
		var gl:=minf(g.x,g.y); var gh:=maxf(g.x,g.y); var nc:=[]
		for sg in cuts:
			if gh<=sg[0] or gl>=sg[1]: nc.append(sg)
			else:
				if gl>sg[0]: nc.append([sg[0],gl])
				if gh<sg[1]: nc.append([gh,sg[1]])
		cuts=nc
	for sg in cuts:
		var l2:float=sg[1]-sg[0]; var m2:float=(sg[0]+sg[1])*0.5
		if l2<0.5: continue
		for side in [-1,1]:
			box(self,S.call(0.14,l2,0.01),Color(1,1,1),P.call(side*6.0,m2,0.02),false)
			box(self,S.call(5.4,l2,0.35),Color(0.8,0.76,0.72),P.call(side*9.6,m2,0.0),false)
			box(self,S.call(0.4,l2,0.5),Color(0.72,0.7,0.68),P.call(side*6.9,m2,0.05),false)
		var n:=int(l2/4.0)
		for k in range(n): box(self,S.call(0.12,2.2,0.01),Color(0.98,0.98,0.9),P.call(0.0,sg[0]+2.0+k*4.0,0.02),false)
func overlaps(a0:float,a1:float,gaps:Array)->bool:
	for g in gaps:
		if a1>g.x and a0<g.y: return true
	return false
# Hotaru houses on the outer side of the outer streets, one in every third slot. Models face +Z; ry turns the front to the street.
const HOUSE_DEPTH:={"house_cottage":8.8,"house_villa":8.4,"house_machiya":11.7,"house_pencil":7.4,"house_bungalow":13.6}
func house_for(ns:bool,c:float,side:int,idx:int)->String:
	if idx%3!=1: return ""
	var outer:bool=(signf(c)==float(side)) if ns else (c<-60.0 and side<0)
	if not outer: return ""
	var names:=["house_cottage","house_villa","house_machiya","house_pencil","house_bungalow"]
	var hn:String=names[(idx/3+(0 if ns else 2))%names.size()]
	return hn if ResourceLoader.exists("res://models/kbld/"+hn+".glb") else ""
func kglb(path:String,pos:Vector3,ry:float):
	var inst:Node=inst3(path)
	var f:={}; _collect(inst,f)
	for k in f.values():
		var mi:=MeshInstance3D.new(); mi.mesh=(k as MeshInstance3D).mesh; mi.material_override=pmat(Color(1,1,1),Color(1,1,1),0.0)
		mi.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(ry)),pos)*(k as MeshInstance3D).transform; add_child(mi)
	inst.free()
func world_row(ns:bool,c:float,t:float,idx:int,sak:bool):
	tokyo_tower(Vector3(4,0,-235))
	# old procedural station removed: the Hotaru layout puts shops there (the metro exterior is at z -103)
	var cols=[Color(0.9,0.84,0.72),Color(0.7,0.78,0.85),Color(0.86,0.7,0.62),Color(0.78,0.82,0.7),Color(0.92,0.9,0.86),Color(0.68,0.66,0.74)]
	var accs=[Color(0.95,0.3,0.3),Color(0.25,0.55,0.95),Color(0.35,0.75,0.5),Color(0.95,0.7,0.2)]
	for side in [-1,1]:
		var h:=11.0+float((idx*7+side*3+20)%5)*3.0
		var vi:int=clampi(int(round((h-7.0)/2.2)),0,4)
		var pos:=Vector3(c+side*13.5,0,t) if ns else Vector3(t,0,c+side*13.5)
		var ry:float=(0.0 if side<0 else 180.0) if ns else (-90.0 if side<0 else 90.0)
		var hn:=house_for(ns,c,side,idx)
		if hn!="":
			var hd:float=HOUSE_DEPTH[hn]
			var hp:=Vector3(c+side*(13.0+hd*0.5),0,t) if ns else Vector3(t,0,c+side*(13.0+hd*0.5))
			var hry:float=((-90.0 if side>0 else 90.0) if ns else (0.0 if side<0 else 180.0))
			kglb("res://models/kbld/"+hn+".glb",hp,hry)
			continue
		var bn:String=["tb_tenant_building_7f_01","tb_mansion_5f_01","tb_pencil_building_6f_01","tb_mansion_5f_01","tb_tenant_building_7f_01"][vi]
		if ResourceLoader.exists("res://models/kobo/"+bn+".glb"):
			var bk:Node3D=inst3("res://models/kobo/"+bn+".glb"); bk.position=pos+(Vector3(side*4.0,0,6.0) if ns else Vector3(6.0,0,side*4.0)); bk.rotation_degrees.y=ry; add_child(bk)
		else:
			var fpos:=Vector3(c+side*15.3,0,t) if ns else Vector3(t,0,c+side*15.3)
			var fry:float=(90.0 if side<0 else -90.0) if ns else (0.0 if side<0 else 180.0)
			code_facade(fpos,fry,7.8+float((idx*2+(1 if side>0 else 0))%3)*0.6,minf(h,15.0),cols[(idx+(1 if side>0 else 0))%cols.size()],idx)
	if sak:
		var pp:=Vector3(c-5.9,0,t) if ns else Vector3(t,0,c-5.9)
		sakura(pp,idx)
	if idx%3==0:
		var bp:=Vector3(c+6.3,0.2,t-3) if ns else Vector3(t-3,0.2,c+6.3)
		bike(bp,90.0 if ns else 0.0,Color(0.3,0.5,0.8)); 
		var vp:=Vector3(c-6.2,0.2,t+1) if ns else Vector3(t+1,0.2,c-6.2)
		var vn:=["vending_can","vending_bottle","vending_snack","vending_hot","ice_case","gachapon"]
		pglb(vn[idx%vn.size()],vp-Vector3(0,0.2,0),(90.0 if ns else 0.0),Color(1,1,1),Color(1,1,1))
	if idx%2==0:
		pole(Vector3(c+5.1,0,t) if ns else Vector3(t,0,c+5.1))

func build_park():
	# park behind the right-side opening of the main street (x 9..60, z -19..-2)
	box(self,Vector3(51,0.12,18),Color(0.45,0.72,0.4),Vector3(34.5,0.0,-10.5),false)
	box(self,Vector3(51,0.14,3),Color(0.9,0.84,0.7),Vector3(34.5,0.0,-10.5),false)
	box(self,Vector3(8,0.14,7.5),Color(0.9,0.84,0.7),Vector3(13.0,0.0,-5.75),false)   # park entrance path, shortened: the cafe stands on its old north half
	box(self,Vector3(3,0.14,17),Color(0.9,0.84,0.7),Vector3(34.5,0.0,-10.5),false)
	pglb("fountain",Vector3(34.5,0.1,-10.5),0.0)
	var fw:=CPUParticles3D.new(); fw.position=Vector3(34.5,1.6,-10.5); fw.amount=40; fw.lifetime=1.3; fw.direction=Vector3(0,1,0); fw.spread=22; fw.initial_velocity_min=2.2; fw.initial_velocity_max=3.2; fw.gravity=Vector3(0,-7,0)
	var fm:=SphereMesh.new(); fm.radius=0.06; fm.height=0.12; fm.radial_segments=6; fm.rings=3; var fmt:=StandardMaterial3D.new(); fmt.albedo_color=Color(0.75,0.92,1,0.8); fmt.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED; fmt.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA; fm.material=fmt; fw.mesh=fm; fw.visibility_range_end=60.0; add_child(fw)
	for k in range(5):
		var x:=20.0+k*9.0
		pglb("bench",Vector3(x,0.1,-7.2),0.0,Color(1,1,1),Color(1,1,1))
		pglb("bench",Vector3(x+4.0,0.1,-13.8),180.0)
		pglb("lamp",Vector3(x+2.0,0.1,-5.0),0.0)
		pglb("lamp",Vector3(x+2.0,0.1,-16.0),0.0)
	for k in range(6):
		var fx:=18.0+k*7.5
		pglb("flowers",Vector3(fx,0.1,-3.2),0.0,Color(1,1,1),[Color(1,0.5,0.6),Color(1,0.85,0.3),Color(0.8,0.6,1)][k%3])
		pglb("flowers",Vector3(fx+3.0,0.1,-18.0),0.0,Color(1,1,1),[Color(1,0.85,0.3),Color(1,0.5,0.6),Color(0.9,0.9,1)][k%3])
	for k in range(7):
		sakura(Vector3(16.0+k*7.0+(k%2)*2.0,0.1,-2.2-(k%3)*0.6),k+3)
		sakura(Vector3(18.0+k*7.0,0.1,-18.5+(k%2)*0.4),k+1)
	for k in range(4): sakura(Vector3(27.0+k*10.0,0.1,-10.5+(1 if k%2==0 else -1)*5.0),k+9)
func build_lanes():
	# Hotaru side lanes, added inside the empty blocks of the old street ring (no old road is moved)
	var gAv:=[Vector2(-47.25,-30.25)]
	strip(true,-40.0,-1.5,-93.5,[Vector2(-47.25,-30.25),Vector2(-8.9,-1.5)])   # West Lane: runs into the connector at the north and into Avenue 2 at the south
	strip(true,40.0,-20.0,-93.5,[Vector2(-47.25,-30.25)])  # Sakura Lane (south of the park), joins Avenue 2
	strip(false,-2.0,-48.5,-8.5,[Vector2(-47.0,-33.0)])     # North Connector, west half; its sidewalks stop at the West Lane
	# lane-side lamps and sakura
	for k in range(4):
		var zz:=-6.0-float(k)*17.0
		pglb("lamp",Vector3(-33.4,0.1,zz-30.0 if zz<-20.0 else zz),0.0)
	for k in range(4):
		sakura(Vector3(-47.5,0.1,-8.0-float(k)*20.0),k+20)
		sakura(Vector3(47.5,0.1,-26.0-float(k)*17.0),k+30)
	var rows:=["house_villa","house_cottage","house_bungalow","house_minka","house_duplex"]
	for k in range(2):   # k=2,3 dropped: the station now stands at z -83
		var hn:String=rows[k%rows.size()]
		if not HOUSE_DEPTH.has(hn) or not ResourceLoader.exists("res://models/kbld/"+hn+".glb"): continue
		var hd:float=HOUSE_DEPTH[hn]; var hz:=-58.0-float(k)*11.0; var hx:=29.5-hd*0.5
		kglb("res://models/kbld/"+hn+".glb",Vector3(hx,0,hz),90.0)
		occ_put(hx-hd*0.5,hx+hd*0.5,hz-4.8,hz+4.8)
func build_school_plot():
	# master map plot 'school': centre (36.2,-118) yaw 180, footprint 28.4 x 14.5, front faces Avenue 2
	kglb("res://models/kbld/school_building.glb",Vector3(36.2,0,-118.0),180.0)
	occ_put(22.0,50.4,-123.7,-109.2)
	walk_rects.append(Rect2(22.0,-111.5,28.4,6.0))
	doors.append({"p":Vector3(36.2,0,-110.4),"kind":"class","side":1,"ret":Vector3(36.2,0,-108.0)})
	glow_box(Vector3(1.8,0.04,1.0),Color(0.7,0.85,1.0),Vector3(36.2,0.05,-110.0),1.4)
	# metro station: entrance centre (10,-80) (local (-3,-6) at origin (16,-83) yaw 90), faces -X
	doors.append({"p":Vector3(7.4,0,-80.0),"kind":"metro","side":-1,"ret":Vector3(5.6,0,-80.0)})
	glow_box(Vector3(1.0,0.04,2.0),Color(0.6,0.8,1.0),Vector3(6.9,0.05,-80.0),1.4)
func build_world():
	build_park()
	build_lanes()
	build_school_plot()
	reserved=[[9.0,61.0,-20.0,-1.0],[-48.5,-8.5,-10.5,6.5],[-47.0,-33.0,-92.0,-1.0],[33.0,47.0,-92.0,-19.0],[-54.8,-47.0,-19.6,-10.4],[85.2,93.0,-19.6,-10.4],[48.6,54.8,-28.5,-20.5],[94.7,103.3,-23.5,-17.4]]   # last four: master-map blocks G6 G20 G21 G37, cleared
	var gA:=Vector2(-28.8,-48.7); var gB:=Vector2(-90,-110)
	# N-S side streets
	for x0 in [-70.0,70.0]:
		strip(true,x0,6.0,-112.0,[gA,gB])
		for i in range(10):
			if i==4 or i==5: continue
			world_row(true,x0,-float(i)*9.5+4,i+int(x0)%7,i%2==0)
	# E-W avenues
	for z0 in [-38.75,-100.0]:
		var gx:=[Vector2(-10.2,10.2),Vector2(59.8,80.2),Vector2(-80.2,-59.8),Vector2(-46.5,-33.5),Vector2(33.5,46.5)]
		if z0==-38.75: gx.append(Vector2(-22.0,22.0))   # the shop block (bakery, supermarket, library) stands where this avenue used to cross Main Street
		strip(false,z0,-112.0,112.0,gx,([Vector2(-22.0,22.0)] if z0==-38.75 else []))
		if z0==-38.75:
			for ex in [-22.25,22.25]: box(self,Vector3(0.5,0.3,13.0),Color(0.72,0.7,0.68),Vector3(ex,0.05,z0),false)   # curb cap where the avenue stops at the shop block
		var m:=-12
		while m<=11:
			var x:=9.5*float(m)+4.0
			if not overlaps(x-4.4,x+4.4,gx): world_row(false,z0,x,m+int(-z0)%5+20,m%2==0)
			m+=1
func pole(p:Vector3):
	pglb("pole",p,0.0)

func bike(p:Vector3,ry:float,c:Color):
	pglb("bike",p-Vector3(0,0.2,0),ry,Color(1,1,1),c)

func vending(p:Vector3,ry:float,c:Color):
	solids.append([Vector2(p.x,p.z),0.45])
	pglb("vending",p-Vector3(0,0.2,0),ry,Color(1,1,1),c)

func vending2(p:Vector3,ry:float,body:Color,kind:int=0):
	var g:=Node3D.new(); g.position=p; g.rotation_degrees.y=ry; add_child(g)
	var jp:Font=load("res://fonts/jp.ttf")
	var vtag:=func(par:Node3D,txt:String,pos:Vector3,ry2:float,size:float,col:Color,font:Font,ol:Color):
		var l:=Label3D.new(); l.text=txt; l.font=font; l.font_size=96; l.pixel_size=size; l.position=pos; l.modulate=col; l.outline_modulate=ol; l.outline_size=16; par.add_child(l)
	box(g,Vector3(0.98,1.86,0.8),body,Vector3(0,0.93,0))
	box(g,Vector3(1.04,0.3,0.86),body.lightened(0.25),Vector3(0,1.95,0.02))
	box(g,Vector3(0.9,0.2,0.03),Color(0.1,0.1,0.18),Vector3(0,1.93,0.455))
	box(g,Vector3(0.62,0.1,0.03),Color(0.12,0.14,0.25),Vector3(-0.1,1.62,0.43)); box(g,Vector3(0.62,0.1,0.03),Color(0.12,0.14,0.25),Vector3(-0.1,1.62,0.43))
	box(g,Vector3(0.9,0.03,0.6),body.darkened(0.3),Vector3(0,0.02,0.02))
	# glass window with drinks
	box(g,Vector3(0.66,1.02,0.05),Color(0.8,0.93,1.0),Vector3(-0.1,1.1,0.4))
	var cc:=[Color(0.95,0.25,0.3),Color(0.25,0.6,0.95),Color(0.35,0.8,0.45),Color(1.0,0.8,0.25),Color(0.95,0.55,0.75),Color(0.6,0.45,0.9)]
	for r in range(4):
		box(g,Vector3(0.64,0.03,0.1),Color(0.55,0.6,0.7),Vector3(-0.1,0.66+r*0.26,0.44))
		for k in range(5):
			var c:=CylinderMesh.new(); c.top_radius=0.045; c.bottom_radius=0.045; c.height=0.15; c.radial_segments=8
			mesh(g,c,cc[(r*2+k+kind)%6],Vector3(-0.3+k*0.1,0.75+r*0.26,0.45),true,0.012)
			box(g,Vector3(0.07,0.025,0.01),Color(1,1,1),Vector3(-0.3+k*0.1,0.59+r*0.26,0.47),false)
	# buttons column
	box(g,Vector3(0.2,1.02,0.05),body.darkened(0.15),Vector3(0.34,1.1,0.4))
	for r in range(5):
		box(g,Vector3(0.1,0.1,0.03),Color(1,1,1) if r%2==0 else Color(0.95,0.35,0.4),Vector3(0.34,0.8+r*0.17,0.44))
	box(g,Vector3(0.1,0.04,0.03),Color(0.2,0.2,0.25),Vector3(0.34,0.68,0.44))
	# pickup flap and coin slot
	box(g,Vector3(0.7,0.24,0.04),Color(0.12,0.12,0.16),Vector3(-0.06,0.2,0.41))
	box(g,Vector3(0.12,0.2,0.04),Color(0.2,0.2,0.26),Vector3(0.34,0.28,0.41))
	# signs
	vtag.call(g,"自動販売機",Vector3(0,1.93,0.475),0.0,0.0015,Color(1,0.95,0.6),jp,Color(0.15,0.1,0.2))
	vtag.call(g,"つめた〜い",Vector3(-0.3,1.62,0.455),0.0,0.0006,Color(0.7,0.9,1.0),jp,Color(0.1,0.2,0.4))
	vtag.call(g,"あったか〜い",Vector3(0.12,1.62,0.455),0.0,0.0006,Color(1,0.85,0.6),jp,Color(0.5,0.15,0.1))
	vtag.call(g,"取り出し口",Vector3(-0.06,0.2,0.47),0.0,0.001,Color(0.9,0.9,0.95),jp,Color(0.05,0.05,0.1))
	vtag.call(g,"¥150",Vector3(0.34,0.55,0.47),0.0,0.0009,Color(1,0.95,0.4),jp,Color(0.3,0.15,0.0))
	var l:=OmniLight3D.new(); l.position=Vector3(0,1.1,0.9); l.light_color=Color(0.8,0.92,1.0); l.light_energy=0.9; l.omni_range=3.5; g.add_child(l)
	solids.append([Vector2(p.x,p.z),0.5])

func shop(side:int,z:float,kind:int):
	var fx=side*11.7
	var ry=90.0 if side<0 else -90.0
	if kind%4==0:
		for q in range(3):
			box(self,Vector3(0.25,0.28,5.4),[Color(0.1,0.65,0.35),Color(1,1,1),Color(0.15,0.4,0.85)][q],Vector3(fx-side*0.72,2.55+float(q)*0.28,z),false)
		box(self,Vector3(0.1,1.7,2.2),Color(0.75,0.92,1.0),Vector3(fx-side*0.72,1.0,z),false)
	if kind%2==0:
		tag(["コンビニ 24","ラーメン","本屋","カフェ"][kind%4],Vector3(fx-side*0.85,3.05,z),ry,0.011,Color(1,1,1),jp)
		tag(["كونبيني ٢٤ ساعة","مطعم رامن","مكتبة","كافيه"][kind%4],Vector3(fx-side*0.85,2.5,z),ry,0.008,Color(1,0.95,0.7),ar)

func planter(p:Vector3,i:int):
	box(self,Vector3(0.9,0.5,0.9),Color(0.62,0.4,0.3),p+Vector3(0,0.25,0),false)
	var gc:Color=[Color(0.3,0.68,0.34),Color(0.42,0.75,0.3),Color(0.25,0.6,0.4)][i%3]
	mesh(self,ALUtil.sph(0.62),gc,p+Vector3(0,0.85,0),false,0.0)
	if i%2==0: mesh(self,ALUtil.sph(0.14),[Color(1,0.5,0.7),Color(1,0.85,0.3),Color(1,1,1)][int(i/2)%3],p+Vector3(0.25,1.2,0.15),false,0.0)

func tt_strut(st:SurfaceTool,a:Vector3,b:Vector3,t:float):
	var d:=b-a
	var ln:=d.length()
	if ln<0.01: return
	var up:=d/ln
	var ref:=Vector3.RIGHT if absf(up.dot(Vector3.UP))>0.9 else Vector3.UP
	var x:=ref.cross(up).normalized()
	var z:=up.cross(x)
	var bm:=BoxMesh.new(); bm.size=Vector3(t,ln,t)
	st.append_from(bm,0,Transform3D(Basis(x,up,z),(a+b)*0.5))
func tt_half(h:float)->float:
	return 14.0*pow(maxf(1.0-h/104.0,0.0),1.7)+1.0
func tokyo_tower(p:Vector3):
	var was:=batching; batching=false
	var red:=SurfaceTool.new(); red.begin(Mesh.PRIMITIVE_TRIANGLES)
	var wht:=SurfaceTool.new(); wht.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hs:=[0.0,12.0,24.0,36.0,52.0,68.0,86.0,100.0]
	for i in range(hs.size()-1):
		var h0:float=hs[i]; var h1:float=hs[i+1]
		var w0:=tt_half(h0); var w1:=tt_half(h1)
		var st:SurfaceTool=red if i%2==0 else wht
		var th:=0.9-0.08*float(i)
		var c0:=[Vector3(-w0,h0,-w0),Vector3(w0,h0,-w0),Vector3(w0,h0,w0),Vector3(-w0,h0,w0)]
		var c1:=[Vector3(-w1,h1,-w1),Vector3(w1,h1,-w1),Vector3(w1,h1,w1),Vector3(-w1,h1,w1)]
		for k in range(4):
			var k2:=(k+1)%4
			tt_strut(st,c0[k],c1[k],th)
			tt_strut(st,c0[k],c0[k2],th*0.7)
			tt_strut(st,c0[k],c1[k2],th*0.45)
			tt_strut(st,c0[k2],c1[k],th*0.45)
	var d1:=tt_half(52.0); var d2:=tt_half(86.0)
	var deck:=SurfaceTool.new(); deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	var b1:=BoxMesh.new(); b1.size=Vector3(d1*2.0+3.0,3.2,d1*2.0+3.0); deck.append_from(b1,0,Transform3D(Basis(),Vector3(0,53.6,0)))
	var b2:=BoxMesh.new(); b2.size=Vector3(d2*2.0+2.4,2.2,d2*2.0+2.4); deck.append_from(b2,0,Transform3D(Basis(),Vector3(0,87.1,0)))
	var ant:=BoxMesh.new(); ant.size=Vector3(0.9,18.0,0.9); red.append_from(ant,0,Transform3D(Basis(),Vector3(0,109.0,0)))
	var ant2:=BoxMesh.new(); ant2.size=Vector3(0.5,8.0,0.5); wht.append_from(ant2,0,Transform3D(Basis(),Vector3(0,122.0,0)))
	mesh(self,red.commit(),Color(0.92,0.25,0.16),p,false)
	mesh(self,wht.commit(),Color(0.97,0.94,0.9),p,false)
	mesh(self,deck.commit(),Color(0.86,0.3,0.22),p,false)
	batching=was

func station(p:Vector3):
	box(self,Vector3(10,7,14),Color(0.82,0.84,0.88),p+Vector3(0,3.5,0),false)
	box(self,Vector3(10.4,0.5,14.4),Color(0.3,0.35,0.5),p+Vector3(0,7.2,0),false)
	box(self,Vector3(1.2,3.2,6.0),Color(0.15,0.15,0.2),p+Vector3(-4.8,1.6,0),false)
	box(self,Vector3(0.3,1.6,7.0),Color(0.1,0.55,0.35),p+Vector3(-5.2,5.2,0),false)
	box(self,Vector3(1.6,0.2,6.4),Color(0.3,0.35,0.5),p+Vector3(-5.2,3.4,0),false)
	tag("渋谷駅",p+Vector3(-5.45,5.75,0),-90.0,0.012,Color(1,1,1),load("res://fonts/jp.ttf"))
	tag("محطة شيبويا",p+Vector3(-5.4,4.3,0),-90.0,0.012,Color(1,0.95,0.7),ar)

func izk(nm:String,pos:Vector3,ry:float=0.0,sc:float=1.0)->Node3D:
	var n:Node3D=inst3("res://models/izk/"+nm+".glb")
	n.position=pos; n.rotation_degrees.y=ry; n.scale=Vector3(sc,sc,sc); add_child(n); return n

func izk_front(side:int,z:float,i:int):
	var ry:float=90.0 if side<0 else -90.0
	var fx:float=side*8.7
	var pal:=[Color(0.98,0.78,0.62),Color(0.66,0.8,0.96),Color(0.96,0.68,0.76),Color(0.7,0.88,0.74),Color(0.97,0.86,0.55),Color(0.76,0.72,0.96)]
	var tint:Color=pal[(i*2+(1 if side>0 else 0))%pal.size()]
	var ground:=["shopfront_shutter_bay","ramen_shop_front_bay","izakaya_front_bay","shopfront_shutter_bay_shutter_up"]
	var floors:=2+((i*5+(1 if side>0 else 0))%3)
	for b in range(2):
		var zz:float=z-2.35+b*4.7
		var g:=izk(ground[(i+b*2+(1 if side>0 else 0))%ground.size()],Vector3(fx,0,zz),ry); toonify(g,Color(1,1,1),0.008)
		for f in range(floors):
			var up:=izk("upper_storey_balcony_bay" if (f==0 and (i+b)%2==0) else "upper_storey_bay",Vector3(fx,3.2+f*2.8,zz),ry); toonify(up,Color(1,1,1),0.008)
		var cap:=izk("alley_roof_cap_bay",Vector3(fx,3.2+floors*2.8,zz),ry); toonify(cap,Color(1,1,1),0.008)

func glow_box(size:Vector3,c:Color,pos:Vector3,energy:float=1.6):
	var m:=MeshInstance3D.new(); var b:=BoxMesh.new(); b.size=size; m.mesh=b
	var mt:=StandardMaterial3D.new(); mt.albedo_color=c; mt.emission_enabled=true; mt.emission=c; mt.emission_energy_multiplier=energy; mt.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material_override=mt; m.position=pos; add_child(m)

func lglow(g:Node3D,size:Vector3,c:Color,pos:Vector3,energy:=1.6):
	var m:=MeshInstance3D.new(); var b:=BoxMesh.new(); b.size=size; m.mesh=b
	var mt:=StandardMaterial3D.new(); mt.albedo_color=c; mt.emission_enabled=true; mt.emission=c; mt.emission_energy_multiplier=energy; mt.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.material_override=mt; m.position=pos; g.add_child(m)

func win_row(g:Node3D,w:float,y0:float,y1:float,zf:float,sv:int,lit:Color):
	# recessed window rows: sill, header and a glass pane set back behind the wall face
	var fh:=3.0
	var rows:=int((y1-y0)/fh)
	var cols:=maxi(1,int(w/2.0))
	var glass:=[Color(0.36,0.42,0.52),Color(0.31,0.37,0.47),Color(0.4,0.46,0.56)]
	var rng:=RandomNumberGenerator.new(); rng.seed=sv*131+int(w*10.0)+int(y1*7.0)
	for r in range(rows):
		for k in range(cols):
			var wx:=(w-float(cols)*1.9)*0.5+k*1.9+0.2
			var wy:=y0+float(r)*fh+0.7
			var litq:=rng.randf()<0.12
			box(g,Vector3(1.5,0.1,0.3),Color(0.9,0.88,0.82),Vector3(wx+0.7,wy-0.05,zf+0.08),false)
			box(g,Vector3(1.5,0.1,0.3),Color(0.9,0.88,0.82),Vector3(wx+0.7,wy+1.95,zf+0.08),false)
			box(g,Vector3(1.3,1.8,0.1),lit if litq else glass[(r+k+sv)%3],Vector3(wx+0.7,wy+0.95,zf-0.05),false)
			box(g,Vector3(0.06,1.8,0.14),Color(0.9,0.88,0.82),Vector3(wx+0.7,wy+0.95,zf),false)

func roof_kit(g:Node3D,w:float,h:float,d:float,c:Color,i:int):
	box(g,Vector3(w,0.5,0.25),c.darkened(0.12),Vector3(0,h+0.25,0.0))
	box(g,Vector3(2.4,2.6,2.4),c.lightened(0.06),Vector3(w*0.2,h+1.3,-d*0.55))
	pglb("water_tank",g.to_global(Vector3(-w*0.22,h+0.05,-d*0.6)),g.rotation_degrees.y,Color(1,1,1),Color(1,1,1))
	box(g,Vector3(0.9,0.9,0.6),Color(0.78,0.8,0.82),Vector3(-w*0.02,h+1.1,-d*0.35),false)
	box(g,Vector3(0.9,0.9,0.6),Color(0.74,0.76,0.78),Vector3(w*0.08,h+1.1,-d*0.4),false)
	box(g,Vector3(0.08,3.2,0.08),Color(0.3,0.3,0.34),Vector3(w*0.32,h+1.6,-d*0.7),false)

var occ:Array=[]
func occ_hit(x0:float,x1:float,z0:float,z1:float)->bool:
	for b in occ:
		if x1>b[0]+0.12 and x0<b[1]-0.12 and z1>b[2]+0.12 and z0<b[3]-0.12: return true
	# reserved ground (park, lanes, connector): generated blocks must not be built there, but it is not solid
	for b in reserved:
		if x1>b[0] and x0<b[1] and z1>b[2] and z0<b[3]: return true
	return false
var reserved:=[]
func occ_put(x0:float,x1:float,z0:float,z1:float):
	occ.append([x0,x1,z0,z1])

func code_facade(pos:Vector3,ry:float,w:float,h:float,c:Color,i:int):
	# full code-built building used wherever the gitignored Kobo GLBs are absent (fresh clones)
	var d:=6.0+float(i%3)*0.8
	# world footprint of the slab; skip the lot if another building already owns that space
	var bs:=Basis(Vector3.UP,deg_to_rad(ry))
	var ax:=1e9; var bx:=-1e9; var az:=1e9; var bz:=-1e9
	for cx in [-w*0.5,w*0.5]:
		for cz in [-d,0.0]:
			var wp:=pos+bs*Vector3(cx,0.0,cz)
			ax=minf(ax,wp.x); bx=maxf(bx,wp.x); az=minf(az,wp.z); bz=maxf(bz,wp.z)
	if occ_hit(ax,bx,az,bz): return
	occ_put(ax,bx,az,bz)
	var g:=Node3D.new(); g.position=pos; g.rotation_degrees.y=ry; add_child(g)
	var litc:Color=[Color(0.98,0.9,0.7),Color(0.99,0.93,0.78),Color(0.95,0.88,0.68)][i%3]
	var tiers:=2 if h>15.0 else 1
	var h1:float=h*(0.64 if tiers==2 else 1.0)
	# ground floor built as corner piers + lintel so the shopfront is a real opening
	wbox(g,Vector3(1.2,3.2,d),Vector3(-w*0.5+0.6,1.6,-d*0.5),c,i)
	wbox(g,Vector3(1.2,3.2,d),Vector3(w*0.5-0.6,1.6,-d*0.5),c,i)
	wbox(g,Vector3(w-2.4,0.32,d),Vector3(0,3.04,-d*0.5),c,i)
	wbox(g,Vector3(w,h1-3.2,d),Vector3(0,3.2+(h1-3.2)*0.5,-d*0.5),c,i)
	box(g,Vector3(w+0.35,0.4,d+0.35),c.darkened(0.18),Vector3(0,h1+0.2,-d*0.5))
	if tiers==2:
		var w2:=w*0.84; var d2:=d*0.9; var h2:float=h-h1
		wbox(g,Vector3(w2,h2,d2),Vector3(0,h1+h2*0.5,-0.45-d2*0.5),c.lightened(0.04),i)
		box(g,Vector3(w2+0.3,0.38,d2+0.3),c.darkened(0.18),Vector3(0,h+0.19,-0.45-d2*0.5))
	else:
		box(g,Vector3(w+0.3,0.38,d+0.3),c.darkened(0.18),Vector3(0,h+0.19,-d*0.5))
	# recessed shopfront: lit interior wall at the back of the opening, glass line in front
	lglow(g,Vector3(w-2.6,2.5,0.06),Color(1.0,0.88,0.62),Vector3(0,1.6,-1.35),1.15)
	box(g,Vector3(w-2.4,0.1,1.5),Color(0.55,0.52,0.5),Vector3(0,0.05,-0.75),false)
	box(g,Vector3(w-2.4,0.12,1.5),c.darkened(0.3),Vector3(0,3.0,-0.75),false)
	for k in range(int((w-2.4)/1.0)+1):
		box(g,Vector3(0.09,2.6,0.1),Color(0.28,0.24,0.26),Vector3(-w*0.5+1.2+float(k)*1.0,1.55,-0.12),false)
	box(g,Vector3(w-2.4,0.1,0.1),Color(0.28,0.24,0.26),Vector3(0,2.5,-0.12),false)
	box(g,Vector3(1.1,2.5,0.12),Color(0.35,0.3,0.35),Vector3(w*0.5-2.1,1.3,-0.1),false)
	pglb("shop_awning",g.to_global(Vector3(0,2.95,0.55)),g.rotation_degrees.y,Color(1,1,1),Color(1,1,1))
	pglb("shop_awning",g.to_global(Vector3(w*0.28,2.95,0.55)),g.rotation_degrees.y,Color(1,1,1),Color(1,1,1))
	win_row(g,w-0.5,3.6,h1-0.5,0.02,i,litc)
	if tiers==2: win_row(g,w*0.84-0.5,h1+0.4,h-0.6,-0.43,i+7,litc)
	if i%2==0:
		var f:=0
		while 3.6+float(f+1)*3.0<h1-1.0:
			var by:=3.6+float(f+1)*3.0-0.55
			box(g,Vector3(w*0.8,0.1,0.8),c.lightened(0.14),Vector3(0,by,0.4),false)
			box(g,Vector3(w*0.8,0.06,0.06),Color(0.92,0.92,0.95),Vector3(0,by+0.5,0.78),false)
			box(g,Vector3(w*0.8,0.06,0.06),Color(0.92,0.92,0.95),Vector3(0,by+0.25,0.78),false)
			f+=1
	var acc:Color=[Color(1.0,0.32,0.4),Color(0.25,0.62,1.0),Color(1.0,0.8,0.25),Color(0.4,0.9,0.55)][i%4]
	box(g,Vector3(w*0.66,1.0,0.22),Color(0.97,0.96,0.94),Vector3(-w*0.08,h1-1.05,0.04),false)
	box(g,Vector3(w*0.66,0.16,0.24),acc.darkened(0.12),Vector3(-w*0.08,h1-1.48,0.06),false)
	box(g,Vector3(w*0.2,1.1,0.16),Color(0.96,0.96,0.98),Vector3(w*0.3,4.3,0.08),false)
	for r in range(2):
		var ay:=3.6+float((i+r)%3+1)*3.0
		if ay<h-1.0: pglb("ac_unit",g.to_global(Vector3(w*0.3*(-1.0 if r%2==0 else 1.0),ay,0.35)),g.rotation_degrees.y,Color(1,1,1),Color(1,1,1))
	roof_kit(g,w,h,d,c,i)

func facade_detail(side:int,z:float,i:int):
	var jp:Font=load("res://fonts/jp.ttf")
	var words:=["ラーメン","居酒屋","カラオケ","薬局","書店","喫茶","ゲーム","寿司"]
	var cols:=[Color(1.0,0.3,0.4),Color(0.2,0.8,1.0),Color(1.0,0.8,0.2),Color(0.5,1.0,0.5),Color(1.0,0.5,0.9)]
	var w:String=words[(i*3+(1 if side>0 else 0))%words.size()]
	var c:Color=cols[(i+(1 if side>0 else 0))%cols.size()]
	var x:=side*11.7; var y:=5.8+float(i%3)*1.2; var zz:=z+2.0
	var txt:=""
	for k in range(w.length()): txt+=w[k]+("\n" if k<w.length()-1 else "")
	var hgt:=0.95*w.length()+0.4
	glow_box(Vector3(1.2,hgt,0.12),Color(0.08,0.06,0.12),Vector3(x,y,zz),1.0)
	glow_box(Vector3(1.32,hgt+0.12,0.06),c,Vector3(x,y,zz-0.08),3.5)
	var l:=Label3D.new(); l.text=txt; l.font=jp; l.font_size=96; l.pixel_size=0.0095; l.position=Vector3(x,y,zz+0.075); l.modulate=Color(1,1,1); l.outline_modulate=c.darkened(0.6); l.outline_size=10; l.shaded=false; add_child(l)
	for r in range(3):
		box(self,Vector3(0.7,0.4,0.5),Color(0.78,0.8,0.82),Vector3(side*12.0,3.6+r*1.2,z-1.5),false)

func street_props(side:int,z:float,i:int):
	var ry:float=90.0 if side<0 else -90.0
	var fx:float=side*11.9
	var ln:=izk("round_paper_lantern" if i%2==0 else "cylindrical_paper_lantern",Vector3(fx-side*0.6,2.6,z-0.2),ry,1.3)
	glow_node(ln,Color(1.0,0.55,0.25),2.2)
	var ln2:=izk("round_paper_lantern",Vector3(fx-side*0.6,2.6,z+3.6),ry,1.3)
	glow_node(ln2,Color(1.0,0.45,0.3),2.2)
	if i%2==1:
		izk("noren_curtain",Vector3(fx-side*0.15,2.2,z+0.5),ry)
	if i%3==0:
		izk("a_frame_pavement_sign",Vector3(side*10.8,0,z+1.5),ry+20.0)
	if i%4==2:
		izk("utility_pole_with_transformer",Vector3(side*11.6,0,z-3.0),ry)
func glow_node(n:Node,c:Color,e:float):
	for mi in n.find_children('*','MeshInstance3D',true,false):
		var m:=StandardMaterial3D.new(); m.albedo_color=c; m.emission_enabled=true; m.emission=c; m.emission_energy_multiplier=e
		(mi as MeshInstance3D).material_override=m

func building(side:int,z:float,h:float,c:Color,i:int):
	var cols=[Color(0.95,0.3,0.3),Color(0.25,0.55,0.95),Color(0.35,0.75,0.5),Color(0.95,0.7,0.2)]
	var kind:=i+(1 if side>0 else 0)
	var vi:int=clampi(int(round((h-7.0)/2.2)),0,4)
	var nms:=["tb_tenant_building_7f_01","tb_shop_house_3f_01","tb_pencil_building_6f_01","tb_kanban_shop_2f_01","tb_office_building_8f_01","tb_shop_house_3f_01","tb_pencil_building_6f_01","tb_tenant_building_7f_01","tb_kanban_shop_2f_01","tb_shop_house_3f_01"]
	var wds:=[8.09,7.0,5.09,6.98,8.5,7.0,5.09,8.09,6.98,7.0]
	var ki:int=(i*3+(1 if side>0 else 0)*4)%nms.size()
	var kpath:String="res://models/kobo/"+nms[ki]+".glb"
	if ResourceLoader.exists(kpath):
		var kn:Node3D=inst3(kpath)
		var kw:float=wds[ki]
		kn.position=Vector3(side*8.6,0,z+kw*0.5-0.3 if side<0 else z-kw*0.5+0.3)
		kn.rotation_degrees.y=90.0 if side<0 else -90.0
		add_child(kn)  # natural Kobo palette colours, no tint
	else:
		code_facade(Vector3(side*15.3,0,z),90.0 if side<0 else -90.0,7.8+float((i*2+(1 if side>0 else 0))%3)*0.6,h,c,i)
	var jpf:Font=load("res://fonts/jp.ttf")
	var jw:=["ラーメン","居酒屋","カラオケ","薬局","書店","喫茶","ゲーム","寿司"]
	var jc:=[Color(1.0,0.3,0.4),Color(0.2,0.8,1.0),Color(1.0,0.8,0.2),Color(0.5,1.0,0.5),Color(1.0,0.5,0.9)]
	var jcol:Color=jc[(i+(1 if side>0 else 0))%jc.size()]
	tag(jw[(i*3+(1 if side>0 else 0))%jw.size()],Vector3(side*11.95,3.1,z),90.0*side if side>0 else 90.0,0.014,jcol.lightened(0.3),jpf,jcol.darkened(0.5))
	street_props(side,z,i)
	if i%2==0: facade_detail(side,z,i)

func toonify(root:Node,tint:Color,th:float,shade:=Color(0.55,0.5,0.8)):
	for mi in root.find_children('*','MeshInstance3D',true,false):
		var m3:=mi as MeshInstance3D
		for i in m3.mesh.get_surface_count():
			var bm:=m3.mesh.surface_get_material(i) as BaseMaterial3D
			if bm==null: continue
			m3.set_surface_override_material(i,toon_mat(bm.albedo_texture,tint,shade,th,0.0,0.3,bm.albedo_color))
const KB:=["building-a","building-d","building-h","building-k","building-n","building-skyscraper-a","building-skyscraper-c"]
func kbuild(pos:Vector3,ry:float,k:int):
	var nm:String=KB[(k*3+1)%KB.size()]
	var n:Node3D=inst3("res://models/kbld/"+nm+".glb")
	n.scale=Vector3(9.5,13.5,9.5); n.position=pos+Vector3(sign(pos.x)*1.6,0,0); n.rotation_degrees.y=ry
	var pal:=[Color(0.98,0.78,0.62),Color(0.66,0.8,0.96),Color(0.96,0.68,0.76),Color(0.7,0.88,0.74),Color(0.97,0.86,0.55),Color(0.76,0.72,0.96)]
	toonify(n,Color(1,1,1),0.012)
	add_child(n)

func skyline():
	# The old backdrop towers sat at x +-33..39, exactly where the Hotaru side lanes run now. The lanes' houses and the outer street rows replace them.
	return
	var names:=["tb_mansion_10f_01","tb_office_building_8f_01","tb_tower_mansion_24f_01","tb_tenant_building_7f_01","tb_mansion_10f_01_b","tb_pencil_building_6f_01","tb_office_building_8f_01_c","tb_mansion_5f_01","tb_mansion_10f_01_c","tb_office_building_8f_01_b"]
	var pal:=[Color(0.98,0.78,0.62),Color(0.66,0.8,0.96),Color(0.96,0.68,0.76),Color(0.7,0.88,0.74),Color(0.97,0.86,0.55),Color(0.76,0.72,0.96)]
	var k:=0
	for side in [-1,1]:
		var z:=-4.0
		while z>-112.0:
			var nm:String=names[(k*7+(1 if side>0 else 0)*3)%names.size()]
			if ResourceLoader.exists("res://models/kobo/"+nm+".glb"):
				var n:Node3D=inst3("res://models/kobo/"+nm+".glb")
				var sc:=2.9
				n.scale=Vector3(sc,sc,sc); n.position=Vector3(side*(33.0+float(k%3)*3.0),0,z); n.rotation_degrees.y=90.0 if side<0 else -90.0
				toonify(n,Color(1,1,1),0.02)
				add_child(n); sky_nodes.append(n)
			else:
				kbuild(Vector3(side*(33.0+float(k%3)*3.0),0,z),90.0 if side<0 else -90.0,k)
			z-=36.0+float((k*5)%4)*4.0; k+=1

# Hotaru street layout v1 (Main Street part): shops, home and apartment placed from Hotaru's table.
# Front of every model faces -Z, yaw +90 faces -X. Door z positions match the old game's door triggers.
const LAYOUT:=[["shop_cafe",14.0,-14.0,90.0],["shop_konbini",-13.4,-18.0,-90.0],["shop_ramen",12.2,-26.0,90.0],["shop_bakery",-12.6,-31.0,-90.0],["shop_supermarket",14.9,-40.0,90.0],["shop_library",-14.9,-46.0,-90.0],["shop_pharmacy",12.6,-53.0,90.0],["shop_boutique",-12.7,-70.0,-90.0],["station_exterior",16.0,-83.0,90.0],["home_exterior",15.3,-64.0,90.0],["apartment_b",-25.0,-56.0,90.0],["house_a",-25.0,-68.0,90.0],["house_b",-25.0,-80.0,90.0],["apartment_a",-12.4,-58.0,-90.0]]
func layout_main():
	for zc in [-38.75,-100.0]:
		for sx in [-1,1]:
			for sz in [-1,1]:
				var tl:Node3D=inst3("res://models/layout/traffic_light.glb")
				tl.position=Vector3(sx*6.6,0,zc+sz*6.9); tl.rotation_degrees.y=(180.0 if sx>0 else 0.0); add_child(tl)
				solids.append([Vector2(sx*6.6,zc+sz*6.9),0.25])
	for q in LAYOUT:
		var path:String="res://models/layout/%s.glb"%q[0]
		var n:Node3D=inst3(path)
		n.position=Vector3(q[1],0,q[2]); n.rotation_degrees.y=q[3]; add_child(n)
		var bb:AABB; var first:=true
		for mi in n.find_children("*","MeshInstance3D",true,false):
			var a:AABB=(mi as MeshInstance3D).global_transform*(mi as MeshInstance3D).get_aabb()
			bb=a if first else bb.merge(a); first=false
		if not first:
			occ_put(bb.position.x,bb.end.x,bb.position.z,bb.end.z)
			print("LAYOUT ",q[0]," x ",snapped(bb.position.x,0.1),"..",snapped(bb.end.x,0.1)," z ",snapped(bb.position.z,0.1),"..",snapped(bb.end.z,0.1)," h ",snapped(bb.size.y,0.1))

func build_street():
	batching=true
	skyline()
	make_doors()
	box(self,Vector3(320,0.2,320),Color(0.42,0.62,0.36),Vector3(0,-0.25,-50),false)
	# one big grass quad (never chunk-culled) so there is no black void past the outer grid
	gq=MeshInstance3D.new(); var gqm:=PlaneMesh.new(); gqm.size=Vector2(900,900); gq.mesh=gqm
	gq.material_override=mat(Color(0.42,0.62,0.36),false); gq.position=Vector3(0,-0.27,-60); add_child(gq)
	strip(true,0.0,6.0,-112.0,[Vector2(-28.8,-48.7),Vector2(-90,-110)])
	var wet:=MeshInstance3D.new(); var wp:=PlaneMesh.new(); wp.size=Vector2(13.0,118.0); wet.mesh=wp
	var wm:=StandardMaterial3D.new(); wm.albedo_color=Color(0.25,0.28,0.45,0.42); wm.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA; wm.metallic=0.9; wm.metallic_specular=1.0; wm.roughness=0.1
	wet.material_override=wm; wet.position=Vector3(0,0.035,-53); add_child(wet)
	for c in range(4):
		var zc=-c*36.0-6
		for k in range(12): box(self,Vector3(12.0,0.01,0.55),Color(1,1,1),Vector3(0,0.025,zc-k*1.0),false)
	var cols=[Color(0.9,0.84,0.72),Color(0.7,0.78,0.85),Color(0.86,0.7,0.62),Color(0.78,0.82,0.7),Color(0.92,0.9,0.86),Color(0.68,0.66,0.74)]
	for i in range(10):
		for side in ([] if i==4 or i==5 else ([-1] if i==1 or i==2 else [-1,1])):
			var h=14.0+float((i+(1 if side>0 else 0))%2)*3.0   # even skyline: two heights alternating along the street
			var z=-float(i)*9.5+4
			pass   # buildings come from the Hotaru layout (layout_main), not the old procedural rows
		sakura(Vector3(-5.9,0,-float(i)*9.5-1),i) if i%2==0 else null
		if i%2==0: pglb("lamp",Vector3(5.7,0.1,-float(i)*9.5-8.6),0.0)
		else: pglb("lamp",Vector3(-5.7,0.1,-float(i)*9.5-3.0),180.0)
		if i%2==0: solids.append([Vector2(-5.9,-float(i)*9.5-1),0.35]); solids.append([Vector2(5.7,-float(i)*9.5-8.6),0.22])
		else: solids.append([Vector2(-5.7,-float(i)*9.5-3.0),0.22])
		sakura(Vector3(5.9,0,-float(i)*9.5-6),i+3) if i%2==1 else null
		if i%2==0:
			pole(Vector3(-5.1,0,-float(i)*9.5)); pole(Vector3(5.1,0,-float(i)*9.5))
	layout_main()
	street_details()   # road paint only; cats, cones, bins, pots and crates are left out so the street stays tidy
	build_world()
	occ_audit()
	build_collisions()
	# wires: along street and across
	for side in [-1,1]:
		for i in range(0,9,2):
			var z1=-float(i)*9.5; var z2=-float(i+2)*9.5
			for dy in [8.4,7.6]:
				for dz in [-1.0,1.0]:
					wire(Vector3(side*5.1+0.0,dy,z1+dz),Vector3(side*5.1,dy,z2+dz),0.7)
	for i in range(0,10,2):
		var z=-float(i)*9.5
		for dz in [-1.0,0.0,1.0]: wire(Vector3(-5.1,8.4,z+dz),Vector3(5.1,8.4,z+dz),0.9)
	flush_batches()

func lamp(p:Vector3):
	box(self,Vector3(0.15,3.4,0.15),Color(0.3,0.25,0.35),p+Vector3(0,1.7,0))
	var m:=mesh(self,ALUtil.sph(0.28),Color(1,0.9,0.6),p+Vector3(0,3.5,0),false)

var tree_mat:Material
var sakura_names:=["sakura_a","sakura_b","sakura_c"]
func sakura(p:Vector3,i:int):
	var nm:String=sakura_names[i%3]
	if tree_mat==null:
		tree_mat=ShaderMaterial.new(); tree_mat.shader=load("res://prop_foliage.gdshader")
		tree_mat.set_shader_parameter("tint",Vector3(1,1,1))
		var lc:=Color(1,0.78,0.88).srgb_to_linear(); tree_mat.set_shader_parameter("accent",Vector3(lc.r,lc.g,lc.b))
		tree_mat.set_shader_parameter("sway",0.12); tree_mat.set_shader_parameter("sway_speed",1.2); tree_mat.set_shader_parameter("sway_height",7.0)
		var o:=ShaderMaterial.new(); o.shader=outl; o.set_shader_parameter("thickness",0.035); tree_mat.next_pass=o; reg_outl(tree_mat,o,"t")
	if not pmeshes.has(nm): pglb_load(nm)
	var n:=MeshInstance3D.new(); n.mesh=pmeshes[nm]; n.material_override=tree_mat
	var sc:=0.9+0.06*float(i%4)
	n.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(float(i*47))).scaled(Vector3(sc,sc,sc)),p); n.visibility_range_end=90.0; add_child(n)
func pglb_load(name:String):
	var inst:Node=inst3("res://props/"+name+".glb")
	var f:={}; _collect(inst,f); pmeshes[name]=(f.values()[0] as MeshInstance3D).mesh; inst.free()

func limb(parent:Node,pos:Vector3,len:float,r:float,c:Color)->Node3D:
	var pivot:=Node3D.new(); pivot.position=pos; parent.add_child(pivot)
	mesh(pivot,ALUtil.cap(r,len),c,Vector3(0,-len/2,0),true,0.02)
	return pivot


var cshader:Shader
var cmats:={}
func cmat(skin:Color,hair:Color,top:Color,bot:Color,acc:Color,iris:Color)->Material:
	var key:=str([skin,hair,top,bot,acc,iris])
	if cmats.has(key): return cmats[key]
	if cshader==null: cshader=load("res://char.gdshader")
	var m:=ShaderMaterial.new(); m.shader=cshader
	m.set_shader_parameter("p_skin",Vector3(skin.r,skin.g,skin.b)); m.set_shader_parameter("p_hair",Vector3(hair.r,hair.g,hair.b))
	m.set_shader_parameter("p_top",Vector3(top.r,top.g,top.b)); m.set_shader_parameter("p_bot",Vector3(bot.r,bot.g,bot.b))
	m.set_shader_parameter("p_acc",Vector3(acc.r,acc.g,acc.b)); m.set_shader_parameter("p_iris",Vector3(iris.r,iris.g,iris.b))
	var o:=ShaderMaterial.new(); o.shader=outl; o.set_shader_parameter("thickness",0.008); m.next_pass=o
	cmats[key]=m; return m
func load_char(kind:String,mt:Material)->Dictionary:
	var ps:PackedScene=load("res://chars/"+kind+".glb")
	var inst:Node3D=ps.instantiate()
	var root:=Node3D.new(); var d:={}
	var found:={}
	_collect(inst,found)
	for k in found.keys():
		var mi:MeshInstance3D=found[k]
		mi.get_parent().remove_child(mi)
		mi.material_override=mt
		root.add_child(mi)
		mi.transform=Transform3D(Basis(),mi.position) if false else mi.transform
		d[k]=mi
	inst.free()
	d.root=root
	return d
func _collect(n:Node,out:Dictionary):
	if n is MeshInstance3D: out[String(n.name)]=n
	for c in n.get_children(): _collect(c,out)
func hair_t(h:Color)->Color:
	return Color(minf(h.r*2.2+0.15,2.0),minf(h.g*2.2+0.1,2.0),minf(h.b*2.2+0.1,2.0))
func make_girl(skin:Color,hair:Color,top:Color,skirtc:Color,ribbon:Color,long_hair:=true,glasses:=false)->Dictionary:
	return vrm_char('res://models/shino_hq.glb',hair_t(hair),1.05,Color(1,1,1).lerp(top,0.55)*1.25,Color(1,1,1).lerp(skin,0.3)*1.08)
func make_boy(skin:Color,hair:Color,spiky:bool,tie:=Color(0.7,0.1,0.15))->Dictionary:
	return vrm_char('res://models/fumi_hq.glb',hair_t(hair),0.92,Color(1,1,1).lerp(tie,0.35)*1.1,Color(1,1,1).lerp(skin,0.3)*1.05)
func make_girl_old2(skin:Color,hair:Color,top:Color,skirtc:Color,ribbon:Color,long_hair:=true,glasses:=false)->Dictionary:
	var iris:=Color(0.35,0.2,0.65) if hair.v<0.5 else Color(0.2,0.45,0.7)
	var kn:=("girl_long" if long_hair else "girl_bob")+("_g" if glasses else "")
	if glasses and long_hair: kn="girl_ayani"
	return load_char(kn,cmat(skin,hair,top,skirtc,ribbon,iris))
func make_boy_old2(skin:Color,hair:Color,spiky:bool,tie:=Color(0.7,0.1,0.15))->Dictionary:
	var iris:=Color(0.25,0.35,0.2) if spiky else Color(0.2,0.25,0.55)
	return load_char("boy_kaito" if spiky else "boy_soft",cmat(skin,hair,Color(0.14,0.22,0.45),Color(0.5,0.52,0.56),tie,iris))

func make_girl_old(skin:Color,hair:Color,top:Color,skirtc:Color,ribbon:Color,long_hair:=true)->Dictionary:
	var root:=Node3D.new()
	var sock=Color(0.97,0.97,1)
	var d:={}
	d.legl=limb(root,Vector3(-0.12,0.9,0),0.9,0.075,skin); d.legr=limb(root,Vector3(0.12,0.9,0),0.9,0.075,skin)
	for sx in [-1,1]:
		mesh(root,ALUtil.cap(0.085,0.45),sock,Vector3(sx*0.12,0.33,0),true,0.015)
		var sh:=mesh(root,ALUtil.sph(0.11),Color(0.25,0.15,0.2),Vector3(sx*0.12,0.07,0.05),true,0.015); sh.scale=Vector3(1,0.6,1.5)
	mesh(root,ALUtil.cap(0.23,0.75),Color(1,1,1),Vector3(0,1.32,0))
	var col:=mesh(root,ALUtil.cap(0.25,0.4),top,Vector3(0,1.5,0),true,0.02); col.scale=Vector3(1.05,0.4,1.05)
	var bow:=mesh(root,ALUtil.sph(0.07),ribbon,Vector3(0,1.5,0.22),false); bow.scale=Vector3(1.8,1,0.7)
	var skirt:=CylinderMesh.new(); skirt.top_radius=0.2; skirt.bottom_radius=0.42; skirt.height=0.38
	mesh(root,skirt,skirtc,Vector3(0,0.98,0),true,0.025)
	d.arml=limb(root,Vector3(-0.31,1.56,0),0.65,0.06,Color(1,1,1)); d.armr=limb(root,Vector3(0.31,1.56,0),0.65,0.06,Color(1,1,1))
	for p in [d.arml,d.armr]: mesh(p,ALUtil.sph(0.065),skin,Vector3(0,-0.68,0),false)
	var neck:=mesh(root,ALUtil.cap(0.07,0.2),skin,Vector3(0,1.72,0),false)
	var head:=Node3D.new(); head.position=Vector3(0,2.0,0); root.add_child(head)
	var hs:=mesh(head,ALUtil.sph(0.36),skin,Vector3.ZERO); hs.scale=Vector3(1.0,0.92,0.95)
	var back:=mesh(head,ALUtil.sph(0.4),hair,Vector3(0,0.04,-0.06)); back.scale=Vector3(1.0,0.98,0.95)
	var fr:=mesh(head,ALUtil.sph(0.38),hair,Vector3(0,0.15,0.04)); fr.scale=Vector3(1.0,0.5,0.9)
	for k in range(5):
		var bang:=mesh(head,ALUtil.sph(0.1),hair,Vector3((k-2)*0.14,0.2-abs(k-2)*0.03,0.3),true,0.012); bang.scale=Vector3(1,1.5,0.6)
	for sx in [-1,1]:
		var eye:=mesh(head,ALUtil.sph(0.1),Color(1,1,1),Vector3(sx*0.15,-0.02,0.3),false); eye.scale=Vector3(1,1.25,0.4)
		var iris:=mesh(head,ALUtil.sph(0.075),Color(0.35,0.2,0.65) if hair.v<0.5 else Color(0.2,0.45,0.7),Vector3(sx*0.15,-0.03,0.33),false); iris.scale=Vector3(1,1.3,0.4)
		mesh(head,ALUtil.sph(0.035),Color(0.08,0.04,0.15),Vector3(sx*0.15,-0.03,0.345),false)
		mesh(head,ALUtil.sph(0.03),Color(1,1,1),Vector3(sx*0.15+0.03,0.02,0.36),false)
		var br:=mesh(head,ALUtil.sph(0.05),hair,Vector3(sx*0.15,0.12,0.33),false); br.scale=Vector3(1.6,0.25,0.3)
		var bl:=mesh(head,ALUtil.sph(0.05),Color(1,0.6,0.65),Vector3(sx*0.22,-0.12,0.3),false); bl.scale=Vector3(1.4,0.6,0.3)
		var tail:=mesh(head,ALUtil.cap(0.11,0.9),hair,Vector3(sx*0.34,-0.35,-0.12),true,0.02) if long_hair else null
		var bw:=mesh(head,ALUtil.sph(0.06),ribbon,Vector3(sx*0.3,0.28,0.05),false); bw.scale=Vector3(1.6,1,0.8)
	mesh(head,ALUtil.sph(0.02),Color(0.9,0.45,0.5),Vector3(0,-0.17,0.34),false)
	if long_hair: mesh(root,ALUtil.cap(0.2,1.1),hair,Vector3(0,1.45,-0.28),true,0.02)
	d.root=root
	return d

func make_boy_old(skin:Color,hair:Color,spiky:bool,tie:=Color(0.7,0.1,0.15))->Dictionary:
	var root:=Node3D.new(); var d:={}
	var navy=Color(0.17,0.3,0.6); var grey=Color(0.5,0.52,0.56)
	d.legl=limb(root,Vector3(-0.14,0.95,0),0.95,0.09,grey); d.legr=limb(root,Vector3(0.14,0.95,0),0.95,0.09,grey)
	for sx in [-1,1]:
		var sh:=mesh(root,ALUtil.sph(0.12),Color(0.3,0.2,0.18),Vector3(sx*0.14,0.07,0.06),true,0.015); sh.scale=Vector3(1,0.6,1.6)
	var tor:=mesh(root,ALUtil.cap(0.3,0.95),navy,Vector3(0,1.4,0)); tor.scale=Vector3(1.1,1,0.8)
	mesh(root,ALUtil.box_mesh(0.14,0.5,0.04),Color(1,1,1),Vector3(0,1.5,0.25),false)
	mesh(root,ALUtil.box_mesh(0.07,0.45,0.04),tie,Vector3(0,1.45,0.27),false)
	d.arml=limb(root,Vector3(-0.38,1.68,0),0.75,0.075,navy); d.armr=limb(root,Vector3(0.38,1.68,0),0.75,0.075,navy)
	for p in [d.arml,d.armr]: mesh(p,ALUtil.sph(0.07),skin,Vector3(0,-0.78,0),false)
	mesh(root,ALUtil.cap(0.08,0.2),skin,Vector3(0,1.9,0),false)
	var head:=Node3D.new(); head.position=Vector3(0,2.15,0); root.add_child(head)
	var hs:=mesh(head,ALUtil.sph(0.34),skin,Vector3.ZERO); hs.scale=Vector3(0.95,1.0,0.95)
	var top:=mesh(head,ALUtil.sph(0.37),hair,Vector3(0,0.1,-0.03)); top.scale=Vector3(1.0,0.75,1.0)
	for k in range(7 if spiky else 5):
		var a2=-1.2+k*(2.4/(6 if spiky else 4))
		var sp:=mesh(head,ALUtil.cap(0.07,0.35 if spiky else 0.2),hair,Vector3(sin(a2)*0.22,0.38,0.05+cos(a2)*0.08),true,0.012)
		sp.rotation_degrees.z=-a2*40; sp.rotation_degrees.x=-15
	for sx in [-1,1]:
		var eye:=mesh(head,ALUtil.sph(0.08),Color(1,1,1),Vector3(sx*0.14,-0.02,0.28),false); eye.scale=Vector3(1,1.2,0.4)
		var iris:=mesh(head,ALUtil.sph(0.06),Color(0.25,0.35,0.2) if spiky else Color(0.2,0.25,0.55),Vector3(sx*0.14,-0.03,0.31),false); iris.scale=Vector3(1,1.3,0.4)
		mesh(head,ALUtil.sph(0.025),Color(1,1,1),Vector3(sx*0.14+0.025,0.01,0.34),false)
		var br:=mesh(head,ALUtil.sph(0.05),hair,Vector3(sx*0.14,0.1,0.31),false); br.scale=Vector3(1.6,0.25,0.3)
	d.root=root
	return d
func add_glasses(g:Dictionary):
	pass


var vrms:=[]
var toon2sh:Shader; var outl2sh:Shader
var white_tex:ImageTexture
func toon_mat(tex:Texture2D,tint:Color,shade:Color,th:float,scissor:=0.0,rim:=0.35,base:=Color(1,1,1))->Material:
	if tex==null:
		if white_tex==null: white_tex=ImageTexture.create_from_image(Image.create_empty(2,2,false,Image.FORMAT_RGBA8)); var im:=Image.create(2,2,false,Image.FORMAT_RGBA8); im.fill(Color(1,1,1,1)); white_tex=ImageTexture.create_from_image(im)
		tex=white_tex; tint=tint*base; scissor=0.0
	if toon2sh==null: toon2sh=load("res://toon2.gdshader"); outl2sh=load("res://outline2.gdshader")
	var m:=ShaderMaterial.new(); m.shader=toon2sh
	m.set_shader_parameter("tex",tex); m.set_shader_parameter("tint",tint); m.set_shader_parameter("shade_color",shade); m.set_shader_parameter("scissor",scissor); m.set_shader_parameter("rim",rim)
	if th>0.0:
		var o:=ShaderMaterial.new(); o.shader=outl2sh; o.set_shader_parameter("thickness",th); o.set_shader_parameter("tex",tex); o.set_shader_parameter("scissor",scissor); m.next_pass=o
	return m
# VRM characters come with dozens of surfaces (hair strands, cloth bits), each one a draw call plus an outline pass.
# Surfaces that share the same material settings are merged into one, so a character costs ~10 draws instead of ~65.
func merge_surfaces(mi:MeshInstance3D):
	var src:ArrayMesh=mi.mesh as ArrayMesh
	if src==null or src.get_surface_count()<4: return
	var groups:={}; var order:=[]
	for i in src.get_surface_count():
		var m=src.surface_get_material(i)
		var key:="x"
		if m is BaseMaterial3D:
			var tid:=0
			if m.albedo_texture!=null: tid=m.albedo_texture.get_instance_id()
			key=m.resource_name.get_slice('_',m.resource_name.get_slice_count('_')-1)+"|"+str(tid)+"|"+m.albedo_color.to_html()+"|"+str(m.transparency)+"|"+str(m.cull_mode)
			var ov=mi.get_surface_override_material(i)
			if ov!=null: key+="|"+str(ov.get_class())+(str(ov.get_shader_parameter("tint")) if ov is ShaderMaterial else "")
		else: key="n"+str(i)
		if not groups.has(key): groups[key]=[]; order.append(key)
		groups[key].append(i)
	if order.size()>=src.get_surface_count(): return
	var out:=ArrayMesh.new(); var ovs:=[]
	for key in order:
		var st:=SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in groups[key]: st.append_from(src,i,Transform3D.IDENTITY)
		st.commit(out)
		ovs.append(mi.get_surface_override_material(groups[key][0]))
		out.surface_set_material(out.get_surface_count()-1,src.surface_get_material(groups[key][0]))
	mi.mesh=out
	for i in ovs.size(): mi.set_surface_override_material(i,ovs[i])
func vrm_char(path:String,hair_tint:Color=Color(1,1,1),sc:float=1.12,cloth_t:Color=Color(1,1,1),skin_t:Color=Color(1,1,1))->Dictionary:
	var d:={}
	var root:=Node3D.new(); d.root=root
	var hold:=Node3D.new(); root.add_child(hold); hold.rotation_degrees.y=180; hold.scale=Vector3(sc,sc,sc)
	var inst:Node3D=inst3(path); hold.add_child(inst)
	var sk:Skeleton3D=inst.find_child('Skeleton3D',true,false)
	var names={'legl':'J_Bip_L_UpperLeg','legr':'J_Bip_R_UpperLeg','arml':'J_Bip_L_UpperArm','armr':'J_Bip_R_UpperArm'}
	var info:={}
	for k in names:
		var pn:=Node3D.new(); pn.name=k; root.add_child(pn); d[k]=pn
		var bi:=sk.find_bone(names[k]); info[k]=[bi,sk.get_bone_rest(bi).basis.get_rotation_quaternion()]
	# arms down from T-pose
	info.armdown={'arml':Quaternion(Vector3(0,0,1),1.35),'armr':Quaternion(Vector3(0,0,1),-1.35)}
	for mi in sk.get_children():
		if mi is MeshInstance3D:
			for i in mi.mesh.get_surface_count():
				var m:BaseMaterial3D=mi.mesh.surface_get_material(i)
				if m==null: continue
				var rn:=m.resource_name
				m.vertex_color_use_as_albedo=false
				if rn.find('_SKIN')>=0 or rn.find('_CLOTH')>=0: m.transparency=BaseMaterial3D.TRANSPARENCY_DISABLED; m.cull_mode=BaseMaterial3D.CULL_DISABLED
				if rn.find('_HAIR')>=0:
					mi.set_surface_override_material(i,toon_mat(m.albedo_texture,hair_tint if hair_tint!=Color(1,1,1) else m.albedo_color,Color(0.55,0.5,0.75),0.006,0.5,0.5,m.albedo_color))
				elif rn.find('_CLOTH')>=0:
					mi.set_surface_override_material(i,toon_mat(m.albedo_texture,cloth_t,Color(0.55,0.5,0.8),0.007,0.5,0.35,m.albedo_color))
				elif rn.find('_SKIN')>=0:
					mi.set_surface_override_material(i,toon_mat(m.albedo_texture,skin_t,Color(0.95,0.7,0.72),0.006,0.5,0.25,m.albedo_color))
				elif rn.find('_EYE')>=0 or rn.find('_FACE')>=0:
					var m5:=m.duplicate(); m5.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
					m5.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; m5.alpha_scissor_threshold=0.35; m5.cull_mode=BaseMaterial3D.CULL_DISABLED
					if rn.find('_EYE')>=0: m5.albedo_color=Color(1.9,1.7,1.7) if rn.find('Iris')>=0 else Color(1,1,1)
					mi.set_surface_override_material(i,m5)
				elif rn.find('_CLOTH')>=0 and cloth_t!=Color(1,1,1):
					var m3:=m.duplicate(); m3.albedo_color=cloth_t; mi.set_surface_override_material(i,m3)
				elif rn.find('_SKIN')>=0 and skin_t!=Color(1,1,1):
					var m4:=m.duplicate(); m4.albedo_color=skin_t; mi.set_surface_override_material(i,m4)
	for mi in sk.get_children():
		if mi is MeshInstance3D: merge_surfaces(mi)
	for mi in inst.find_children('*','MeshInstance3D',true,false):
		(mi as MeshInstance3D).cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	vrms.append({'sk':sk,'info':info,'root':root,'d':d})
	return d
func vrm_pose():
	for v in vrms:
		if not is_instance_valid(v.sk): continue
		var info=v.info
		for k in ['legl','legr','arml','armr']:
			var bi:int=info[k][0]; var rq:Quaternion=info[k][1]
			var rot:float=v.d[k].rotation.x
			var q:Quaternion=rq
			if k.begins_with('arm'):
				q=rq*info.armdown[k]*Quaternion(Vector3(1,0,0),rot*0.8)
			else:
				q=rq*Quaternion(Vector3(1,0,0),rot)
			v.sk.set_bone_pose_rotation(bi,q)

func build_player():
	# real controller: a capsule that collides with the world instead of a hand-clamped point
	pbody=CharacterBody3D.new(); pbody.collision_layer=1; pbody.collision_mask=1
	var pcs:=CollisionShape3D.new(); var pcap:=CapsuleShape3D.new(); pcap.radius=0.32; pcap.height=1.7
	pcs.shape=pcap; pcs.position=Vector3(0,0.85,0); pbody.add_child(pcs)
	player=pbody; add_child(player)
	var g:=vrm_char('res://models/shino_hq.glb',Color(0.8,0.5,0.32),1.05)
	player.add_child(g.root); legl=g.legl; legr=g.legr; arml=g.arml; armr=g.armr
	player.position=Vector3(0,0,2)
	var cols=[[Color(1,0.85,0.75),Color(0.95,0.5,0.6),Color(1,0.7,0.8),Color(0.9,0.5,0.6),Color(1,1,0.4)],[Color(1,0.87,0.78),Color(0.2,0.55,0.55),Color(0.9,0.95,1),Color(0.7,0.4,0.6),Color(0.4,0.9,1)],[Color(0.95,0.8,0.7),Color(0.85,0.7,0.3),Color(1,0.9,0.6),Color(0.5,0.5,0.8),Color(1,0.5,0.3)]]
	no_outline=true
	yo_ref=make_boy(Color(0.82,0.58,0.4),Color(0.42,0.24,0.12),true)
	var yo=yo_ref; yo.root.position=Vector3(2.2,0,-2.0); yo.root.rotation_degrees.y=200; add_child(yo.root)
	var ra:=make_girl(Color(1,0.88,0.8),Color(0.45,0.2,0.65),Color(0.17,0.3,0.6),Color(0.5,0.52,0.56),Color(0.85,0.1,0.15),true,true)
	ra.root.position=Vector3(-2.2,0,-3.0); ra.root.rotation_degrees.y=160; add_child(ra.root)
	for i in range(2):
		var c=cols[i%3]; var n:=make_girl(c[0],c[1],c[2],c[3],c[4],i%2==0)
		var side=-1 if i%2==0 else 1
		n.root.position=Vector3(side*6.0,0.0,-8.0-i*13.0); n.root.rotation.y=side*-1.57 if false else (1.57 if side<0 else -1.57)
		add_child(n.root)

var yo_ref:Dictionary
var npcs:=[]
func add_npc(node:Node3D,pos:Vector3,key:String,bg:String,lines:Array):
	node.position=pos; add_child(node); npcs.append({"n":node,"key":key,"bg":bg,"lines":lines})
func spawn_npcs():
	no_outline=false
	var ay:=make_girl(Color(1,0.88,0.8),Color(0.45,0.2,0.65),Color(0.17,0.3,0.6),Color(0.5,0.52,0.56),Color(0.85,0.1,0.15),true,true)
	add_npc(ay.root,Vector3(-1.5,0,-26),"gate","",[["أياني","صباح الخير. انت الطالب الجديد؟ أنا أياني، رئيسة الفصل.","rana_calm"],["أياني","الفصل كله بيتقيّم بالنقاط. خلي بالك، أنا مش هسيبك تسبقني بسهولة.","rana_close"],["أياني","بس لو احتجت حاجة قولي. يلا بينا نشوف المدرسة.","rana_smile",[["أرد بثقة","العلاقات",5],["أسكت وأمشي","الدراسة",3]]]])
	var ka:=make_boy(Color(0.9,0.68,0.52),Color(0.42,0.24,0.12),true)
	add_npc(ka.root,Vector3(1.5,0,-58),"front","",[["كايتو","يا باشا! أنا كايتو، قاعد جنبك في الفصل.","youssef_laugh"],["كايتو","متقلقش، هعرّفك على كل حاجة. أول حاجة: الكافيه بعد المدرسة عليّ!","youssef_smile"],["كايتو","بس أياني دي شكلها هتبقى منافستك الأولى، خلي بالك 😄","youssef_joy"]])
	var ka2:=make_boy(Color(0.9,0.68,0.52),Color(0.42,0.24,0.12),true)
	add_npc(ka2.root,Vector3(-1.5,0,-73),"cafe","",[["كايتو","ده كافيه الهدوء. أحلى قهوة في طوكيو. تحب نقعد؟","youssef_joy",[["نقعد ونتكلم","العلاقات",10],["نذاكر سوا","الدراسة",10]]]])
	var ay2:=make_girl(Color(1,0.88,0.8),Color(0.45,0.2,0.65),Color(0.17,0.3,0.6),Color(0.5,0.52,0.56),Color(0.85,0.1,0.15),true,true)
	add_npc(ay2.root,Vector3(1.5,0,-88),"class","",[["أياني","ده فصلنا. أول امتحان بعد أسبوع، استعد.","rana_think",[["أذاكر معاها","الدراسة",10],["أنا هتصرف","الصحة",3]]]])
	var cat:Node3D=load_char("cat",cmat(Color(1,0.95,0.9),Color(0.95,0.6,0.35),Color(1,1,1),Color(1,1,1),Color(1,1,1),Color(0.3,0.6,0.35))).root
	add_npc(cat,Vector3(1.8,0,-12),"momo","",[["مومو","مياو! 🐱 (القطة مومو بتحك نفسها في رجلك)","cat_momo",[["أحضنها","الصحة",5],["أديها أكل","العلاقات",4]]]])
	var n1:=make_boy(Color(0.95,0.78,0.62),Color(0.25,0.2,0.18),false,Color(0.2,0.5,0.3))
	add_npc(n1.root,Vector3(-68.5,0,-22),"w1","",[["سعيد","أهلاً يا بني! أنا بعمل أحلى طيّارات ورق في الحي.","pt_w1",[["أسأله عن الحي","المجتمع",6],["أساعده","الفلوس",4]]]])
	var n2:=make_girl(Color(1,0.86,0.78),Color(0.2,0.15,0.12),Color(0.9,0.6,0.2),Color(0.3,0.5,0.4),Color(1,0.9,0.3),false)
	add_npc(n2.root,Vector3(68.5,0,-60),"w2","",[["ميرا","بجري كل صباح هنا. الهواء في الجادة الشرقية ينعش!","pt_w2",[["أجري معاها","الصحة",8],["أتكلم معاها","المجتمع",4]]]])
	var n3:=make_boy(Color(0.85,0.62,0.45),Color(0.15,0.1,0.1),true,Color(0.9,0.5,0.1))
	add_npc(n3.root,Vector3(-30,0,-36.5),"w3","",[["دودي","شفت القطة مومو؟ بتهرب مني كل يوم 😅","pt_w3",[["هساعدك تدور عليها","العلاقات",3],["أضحك وأمشي","المجتمع",3]]]])
	var n4:=make_girl(Color(0.98,0.84,0.74),Color(0.55,0.3,0.15),Color(0.5,0.7,0.9),Color(0.9,0.9,0.95),Color(1,0.5,0.6),true)
	add_npc(n4.root,Vector3(30,0,-98.5),"w4","",[["هدى","بشتغل في مكتبة صغيرة هناك. لو بتحب القراية تعالى.","pt_w4",[["أسألها عن كتب","الدراسة",8],["أشكرها","المجتمع",3]]]])
	no_outline=false
func _nox():
	no_outline=false
func build_ui():
	var cl:=CanvasLayer.new(); add_child(cl); ui=cl
	var f:Font=load("res://fonts/arabic.ttf")
	var lb:=Label.new(); loc_lbl=lb; lb.text="شيبويا، طوكيو"; lb.add_theme_font_override("font",f); lb.add_theme_font_size_override("font_size",34)
	lb.add_theme_font_size_override("font_size",TS[3])
	lb.add_theme_color_override("font_color",Color(1,1,1))
	lb.add_theme_color_override("font_outline_color",Color(0.06,0.05,0.1,0.85)); lb.add_theme_constant_override("outline_size",5)
	lb.add_theme_color_override("font_shadow_color",Color(0,0,0,0.5)); lb.add_theme_constant_override("shadow_offset_x",2); lb.add_theme_constant_override("shadow_offset_y",3); lb.add_theme_constant_override("shadow_outline_size",0)
	lb.position=Vector2(24,20); lb.text_direction=Control.TEXT_DIRECTION_RTL; cl.add_child(lb)
	hud_time=Label.new(); hud_time.add_theme_font_override("font",f); hud_time.add_theme_font_size_override("font_size",20); hud_time.add_theme_color_override("font_color",Color(1,1,1))
	hud_time.add_theme_color_override("font_outline_color",Color(0.06,0.05,0.14,0.9)); hud_time.add_theme_constant_override("outline_size",4)
	var ys0:=get_viewport().get_visible_rect().size
	var panel:=Panel.new(); panel.position=Vector2(ys0.x-330,16); panel.size=Vector2(300,84)
	var sb:=StyleBoxFlat.new(); sb.bg_color=Color(0.15,0.12,0.25,0.92); sb.set_corner_radius_all(20); sb.set_border_width_all(3); sb.border_color=Color(1,0.8,0.9,0.85); sb.shadow_color=Color(0,0,0,0.4); sb.shadow_size=8; sb.shadow_offset=Vector2(0,3); panel.add_theme_stylebox_override("panel",sb); cl.add_child(panel)
	hud_name=Label.new(); hud_name.add_theme_font_override("font",f); hud_name.add_theme_font_size_override("font_size",20); hud_name.add_theme_color_override("font_color",Color(1,0.9,0.6)); hud_name.add_theme_color_override("font_outline_color",Color(0.06,0.05,0.14,0.9)); hud_name.add_theme_constant_override("outline_size",4)
	hud_name.position=Vector2(ys0.x-255,20); hud_name.size=Vector2(158,36); hud_name.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT; hud_name.text_direction=Control.TEXT_DIRECTION_RTL; hud_name.clip_text=true; cl.add_child(hud_name)
	hud_time.position=Vector2(ys0.x-255,48); hud_time.add_theme_font_size_override("font_size",18); hud_time.text_direction=Control.TEXT_DIRECTION_RTL; cl.add_child(hud_time)
	var pf:=Panel.new(); pf.position=Vector2(ys0.x-92,10); pf.size=Vector2(76,76)
	var sb2:=StyleBoxFlat.new(); sb2.bg_color=Color(1,0.8,0.85); sb2.set_corner_radius_all(14); sb2.set_border_width_all(4); sb2.border_color=Color(0.15,0.12,0.25); pf.add_theme_stylebox_override("panel",sb2); cl.add_child(pf)
	var img:=load("res://assets_portrait.png") as Texture2D
	if img:
		var tr:=TextureRect.new(); hud_face=tr; tr.texture=img; tr.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; tr.custom_minimum_size=Vector2(68,68); tr.position=pf.position+Vector2(4,4); tr.size=Vector2(68,68); tr.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED; cl.add_child(tr)
	var clock:=Control.new(); clock.position=Vector2(ys0.x-304,26); cl.add_child(clock)
	clock.draw.connect(func():
		clock.draw_circle(Vector2(8,22),26,Color(0.7,0.7,1)); clock.draw_circle(Vector2(8,22),21,Color(1,1,1))
		var a=hud_min/720.0*TAU-PI/2; var a2=hud_min/60.0*TAU-PI/2
		clock.draw_line(Vector2(8,22),Vector2(8,22)+Vector2(cos(a),sin(a))*11,Color(0.1,0.1,0.2),3)
		clock.draw_line(Vector2(8,22),Vector2(8,22)+Vector2(cos(a2),sin(a2))*17,Color(0.1,0.1,0.2),2))
	hud_clock=clock
	var hint:=Label.new(); hint.text="اسحب الدائرة للمشي"; hint.add_theme_font_override("font",f); hint.add_theme_font_size_override("font_size",22)
	hint.position=Vector2(40,560); hint.name="hint"; cl.add_child(hint)
	base=Control.new(); base.position=Vector2(170,560); cl.add_child(base)
	base.draw.connect(func(): base.draw_circle(Vector2.ZERO,80,Color(1,1,1,0.25)))
	knob=Control.new(); knob.position=Vector2(170,560); cl.add_child(knob)
	knob.draw.connect(func(): knob.draw_circle(Vector2.ZERO,38,Color(1,0.7,0.85,0.8)))
	base.queue_redraw(); knob.queue_redraw()
	var ys:=get_viewport().get_visible_rect().size
	base.position=Vector2(170,ys.y-170); knob.position=base.position; hint.position=Vector2(40,ys.y-60)

func petal_fx():
	petals=CPUParticles3D.new(); petals.amount=30; petals.lifetime=6.0; petals.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX
	petals.emission_box_extents=Vector3(9,1.5,9); petals.gravity=Vector3(0.4,-0.9,0); petals.initial_velocity_min=0.1; petals.initial_velocity_max=0.4
	var q:=QuadMesh.new(); q.size=Vector2(0.12,0.08)
	var m:=StandardMaterial3D.new(); m.albedo_color=Color(1,0.78,0.88); m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED; m.cull_mode=BaseMaterial3D.CULL_DISABLED
	q.material=m; petals.mesh=q; petals.angular_velocity_min=-180; petals.angular_velocity_max=180
	add_child(petals)

func img_tex(path:String)->Texture2D:
	return load(path) as Texture2D
# fixed type scale: small / body / title / heading / display
const TS:=[14,18,24,32,44]
func mood_state()->int:
	# 2 = great, 1 = normal, 0 = tired
	if energy<=1 or stats['الصحة']<25: return 0
	if energy>=4 and stats['الصحة']>=55 and stats['العلاقات']>=55: return 2
	return 1
func lbl(txt:String,size:int,pos:Vector2,col:=Color(1,1,1))->Label:
	var l:=Label.new(); l.text=txt; l.add_theme_font_override("font",ar); l.add_theme_font_size_override("font_size",size); l.add_theme_color_override("font_color",col)
	l.add_theme_color_override("font_outline_color",Color(0.15,0.1,0.25)); l.add_theme_constant_override("outline_size",8); l.position=pos; l.text_direction=Control.TEXT_DIRECTION_RTL; return l
# ---- title screen: logo over the live street, tap to start, continue or new game
var title_layer:CanvasLayer=null
var title_on:=false
var title_t:=0.0
var title_lite:=false
func has_save()->bool:
	return FileAccess.file_exists(ALSave.PATH)
func tbtn(text:String,pos:Vector2,size:Vector2,col:Color)->Button:
	var b:=Button.new(); b.text=text; b.size=size; b.position=pos
	b.add_theme_font_override("font",ar); b.add_theme_font_size_override("font_size",30)
	b.add_theme_color_override("font_color",Color(1,1,1)); b.add_theme_color_override("font_hover_color",Color(1,1,1))
	var sb:=StyleBoxFlat.new(); sb.bg_color=col; sb.set_corner_radius_all(18); sb.set_border_width_all(3); sb.border_color=Color(1,1,1,0.75)
	b.add_theme_stylebox_override("normal",sb)
	var sh:=sb.duplicate() as StyleBoxFlat; sh.bg_color=col.lightened(0.15); b.add_theme_stylebox_override("hover",sh); b.add_theme_stylebox_override("pressed",sh)
	return b
func build_title():
	var vs:=get_viewport().get_visible_rect().size
	title_layer=CanvasLayer.new(); title_layer.layer=95; add_child(title_layer)
	var bg:=ColorRect.new(); bg.color=Color(0.05,0.04,0.13,0.45); bg.size=vs; title_layer.add_child(bg)
	var hit:=Button.new(); hit.flat=true; hit.size=vs; hit.position=Vector2.ZERO
	if not has_save(): hit.pressed.connect(func(): title_start(false))
	title_layer.add_child(hit)
	var lt:=Label.new(); lt.text="Anime Life"; lt.add_theme_font_size_override("font_size",104)
	lt.add_theme_color_override("font_color",Color(1,1,1)); lt.add_theme_color_override("font_outline_color",Color(0.62,0.24,0.5)); lt.add_theme_constant_override("outline_size",16)
	lt.position=Vector2(vs.x/2-320,vs.y*0.24); lt.size=Vector2(640,130); lt.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; title_layer.add_child(lt)
	var sub:=Label.new(); sub.text="حياة في طوكيو"; sub.add_theme_font_override("font",ar); sub.add_theme_font_size_override("font_size",36)
	sub.add_theme_color_override("font_color",Color(1,0.9,0.72)); sub.add_theme_color_override("font_outline_color",Color(0.3,0.12,0.25)); sub.add_theme_constant_override("outline_size",8)
	sub.position=Vector2(vs.x/2-180,vs.y*0.24+124); sub.size=Vector2(360,54); sub.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; title_layer.add_child(sub)
	var bw:=Vector2(320,66); var bx:=vs.x/2-160
	if has_save():
		var c:=tbtn("متابعة",Vector2(bx,vs.y*0.62),bw,Color(0.24,0.55,0.5)); c.pressed.connect(func(): title_start(false)); title_layer.add_child(c)
		var n:=tbtn("لعبة جديدة",Vector2(bx,vs.y*0.62+82),bw,Color(0.62,0.28,0.42)); n.pressed.connect(func(): title_start(true)); title_layer.add_child(n)
	else:
		var st:=tbtn("اضغط للبدء",Vector2(bx,vs.y*0.62),bw,Color(0.24,0.55,0.5)); st.pressed.connect(func(): title_start(false)); title_layer.add_child(st)
	var ver:=Label.new(); ver.text="نسخة تجريبية"; ver.add_theme_font_override("font",ar); ver.add_theme_font_size_override("font_size",20)
	ver.add_theme_color_override("font_color",Color(1,1,1,0.6)); ver.position=Vector2(20,vs.y-34); title_layer.add_child(ver)
	skip_btn=Button.new(); skip_btn.text="تخطي"; skip_btn.size=Vector2(150,54); skip_btn.position=Vector2(vs.x/2-75,16); skip_btn.visible=false
	skip_btn.add_theme_font_override("font",ar); skip_btn.add_theme_font_size_override("font_size",26)
	skip_btn.pressed.connect(func(): intro_fly_end()); ui.add_child(skip_btn)
	title_on=true; title_t=0.0
	# the title only shows the street behind a dim layer: render it cheap (no shadows or bloom, lower resolution, short view)
	if ui!=null: ui.visible=false
func title_start(new_game:bool):
	if not title_on: return
	if new_game: ALSave.erase()
	title_on=false
	apply_gfx()   # full quality again after the title
	if title_layer!=null: title_layer.visible=false
	if ui!=null: ui.visible=true
	sfx('bong')
	# a saved game remembers its character: skip the character screen on Continue
	var sd:=ALSave.read() if not new_game else {}
	var sw:String=str(sd.get('who',''))
	if mode=='select' and (sw=='girl' or sw=='boy') and str(sd.get('name',''))!="":
		pick(sw)
	elif mode=='select' and select_layer!=null: select_layer.visible=true

# ---- intro: wake up at home, then name the character, then the opening scene
var intro_layer:CanvasLayer=null
var intro_on:=false
var pname:=""
var fly_on:=false
var fly_t:=0.0
var skip_btn:Button=null
const FLY_LEN:=6.0
func refresh_hud_time():
	var day:=1+int(hud_min/1440.0)
	hud_time.text="يوم %d، %s، %s"%[day,tod(),["ربيع","صيف","خريف","شتاء"][int((day-1)/7)%4]]
	hud_name.text=pname
func intro_flyover():
	refresh_hud_time()
	fly_on=true; fly_t=0.0; intro_on=false
	if skip_btn!=null: skip_btn.visible=true
	play_bg('street')
	fade_to(func(): exit_room())
func intro_fly_end():
	if not fly_on: return
	fly_on=false
	if skip_btn!=null: skip_btn.visible=false
	enter_room('home'); save_game()
	start_scene('room','',[[ 'أنا','يوم جديد في طوكيو... أول يوم في المدرسة الجديدة.',who_pick,[]],['أنا','أفطر الأول ولا أنزل بدري؟',who_pick,[['أفطر وأروق','الصحة',8],['أنزل بدري','الدراسة',8]]]])
func build_intro():
	var vs:=get_viewport().get_visible_rect().size
	intro_layer=CanvasLayer.new(); intro_layer.layer=94; intro_layer.visible=false; add_child(intro_layer)
	var dim:=ColorRect.new(); dim.color=Color(0.04,0.03,0.1,0.72); dim.size=vs; intro_layer.add_child(dim)
	var p:=Panel.new(); p.size=Vector2(minf(760.0,vs.x-60.0),380); p.position=Vector2(vs.x/2-p.size.x/2,vs.y*0.26)
	var sb:=StyleBoxFlat.new(); sb.bg_color=Color(0.12,0.1,0.24,0.94); sb.set_corner_radius_all(22); sb.set_border_width_all(3); sb.border_color=Color(1,0.82,0.92,0.8)
	p.add_theme_stylebox_override("panel",sb); intro_layer.add_child(p)
	var t:=lbl("أول يوم ليك في طوكيو",34,Vector2(30,24),Color(1,0.9,0.75)); p.add_child(t)
	var body:=lbl("صحيت من النوم في أوضتك. الشمس داخلة من الشباك، والمدينة برّه بتصحى معاك.",24,Vector2(30,78),Color(0.92,0.94,1))
	body.size=Vector2(p.size.x-60,84); body.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; body.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT; p.add_child(body)
	var nl:=lbl("اسمك إيه؟",26,Vector2(30,186),Color(1,1,1)); p.add_child(nl)
	var ed:=LineEdit.new(); ed.size=Vector2(p.size.x-60,60); ed.position=Vector2(30,228); ed.max_length=16
	ed.add_theme_font_override("font",ar); ed.add_theme_font_size_override("font_size",30); ed.text_direction=Control.TEXT_DIRECTION_RTL
	ed.alignment=HORIZONTAL_ALIGNMENT_CENTER; ed.placeholder_text="اكتب اسمك"
	ed.add_theme_color_override("font_color",Color(1,1,1)); ed.add_theme_color_override("font_placeholder_color",Color(1,1,1,0.45)); ed.add_theme_color_override("caret_color",Color(1,0.9,0.6))
	var ebs:=StyleBoxFlat.new(); ebs.bg_color=Color(0.06,0.05,0.14,0.9); ebs.set_corner_radius_all(12); ebs.set_border_width_all(2); ebs.border_color=Color(1,0.8,0.9,0.6); ebs.content_margin_left=12; ebs.content_margin_right=12
	ed.add_theme_stylebox_override("normal",ebs); var ebf:=ebs.duplicate() as StyleBoxFlat; ebf.border_color=Color(1,0.95,0.7); ed.add_theme_stylebox_override("focus",ebf)
	p.add_child(ed)
	ed.text_changed.connect(func(t2:String): pname=t2.strip_edges())
	ed.text_submitted.connect(func(_t:String): intro_finish())
	var go:=tbtn("يلا نبدأ",Vector2(p.size.x/2-120,308),Vector2(240,56),Color(0.24,0.55,0.5))
	go.pressed.connect(intro_finish); p.add_child(go)
	intro_layer.set_meta("edit",ed)
func intro_begin():
	intro_on=true; pname=""
	if title_layer!=null: title_layer.visible=false
	title_on=false
	if ui!=null: ui.visible=true
	mode='play'; phone_btn.visible=false; badge.visible=false
	enter_room('home')
	if exit_btn!=null: exit_btn.visible=false
	if pc_btn!=null: pc_btn.visible=false
	if scene_layer!=null: scene_layer.visible=false
	var ed:LineEdit=intro_layer.get_meta("edit")
	ed.text=("ساكورا" if who_pick=='girl' else "هاروتو"); pname=ed.text
	intro_layer.visible=true
	ed.grab_focus()
func intro_finish():
	if pname=="": pname=("ساكورا" if who_pick=='girl' else "هاروتو")
	intro_layer.visible=false; intro_on=false
	sfx('bong')
	intro_flyover()

func build_select():
	var vs:=get_viewport().get_visible_rect().size
	select_layer=Control.new(); select_layer.size=vs; ui.add_child(select_layer)
	var bg:=ColorRect.new(); bg.color=Color(0.1,0.08,0.2,0.88); bg.size=vs; select_layer.add_child(bg)
	var t:=lbl("اختار شخصيتك",54,Vector2(vs.x/2-170,40)); select_layer.add_child(t)
	for k in range(2):
		var who='girl' if k==0 else 'boy'
		var p:=Panel.new(); p.size=Vector2(300,380); p.position=Vector2(vs.x/2-330+k*360,150)
		var sb:=StyleBoxFlat.new(); sb.bg_color=Color(1,0.85,0.9) if k==0 else Color(0.8,0.88,1); sb.set_corner_radius_all(24); sb.set_border_width_all(6); sb.border_color=Color(1,1,1); p.add_theme_stylebox_override("panel",sb); select_layer.add_child(p)
		var tr:=TextureRect.new(); tr.texture=img_tex("res://art/%s.png"%who); tr.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; tr.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED; tr.size=Vector2(260,260); tr.position=p.position+Vector2(20,20); select_layer.add_child(tr)
		select_layer.add_child(lbl("ساكورا" if k==0 else "هاروتو",44,p.position+Vector2(110,290)))
		p.set_meta("who",who); p.name="p_"+who
func pick(who:String):
	if mode!='select': return
	mode='play'; select_layer.visible=false; who_pick=who
	if not ('shot' in OS.get_cmdline_user_args()): load_game()
	hud_face.texture=img_tex("res://art/%s.png"%who)
	if who=='boy':
		player.get_child(0).queue_free()
		var g:=make_boy(Color(1,0.88,0.8),Color(0.1,0.15,0.4),false)
		player.add_child(g.root); legl=g.legl; legr=g.legr; arml=g.arml; armr=g.armr
	if 'shot' in OS.get_cmdline_user_args() and not ('introtest' in OS.get_cmdline_user_args()):
		start_scene('room','',[[ 'أنا','يوم جديد في طوكيو... أول يوم في المدرسة الجديدة.',who,[]],['أنا','أفطر الأول ولا أنزل بدري؟',who,[['أفطر وأروق','الصحة',8],['أنزل بدري','الدراسة',8]]]])
	elif pname!="":
		intro_resume()
	else:
		intro_begin()
# Continue with a saved named game: no name prompt, no fly-over, back on the street where it was saved.
func intro_resume():
	title_on=false; intro_on=false
	if title_layer!=null: title_layer.visible=false
	if ui!=null: ui.visible=true
	scene_done['room']=true; mode='play'; phone_btn.visible=true; refresh_badge(); refresh_hud_time()
func build_scene_ui():
	var vs:=get_viewport().get_visible_rect().size
	scene_layer=Control.new(); scene_layer.size=vs; scene_layer.visible=false; ui.add_child(scene_layer)
	sc_bg=TextureRect.new(); sc_bg.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; sc_bg.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED; sc_bg.size=vs; scene_layer.add_child(sc_bg)
	var box:=Panel.new(); box.size=Vector2(vs.x-80,170); box.position=Vector2(40,vs.y-200)
	var sb:=StyleBoxFlat.new(); sb.bg_color=Color(0.12,0.1,0.25,0.9); sb.set_corner_radius_all(22); sb.set_border_width_all(3); sb.border_color=Color(1,0.75,0.85); box.add_theme_stylebox_override("panel",sb); scene_layer.add_child(box)
	sc_face=TextureRect.new(); sc_face.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; sc_face.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED; sc_face.size=Vector2(190,190); sc_face.position=Vector2(vs.x-260,vs.y-250); scene_layer.add_child(sc_face)
	sc_name=lbl("",34,Vector2(vs.x-480,vs.y-190),Color(1,0.8,0.9)); scene_layer.add_child(sc_name)
	sc_txt=lbl("",30,Vector2(80,vs.y-150)); sc_txt.size=Vector2(vs.x-380,100); sc_txt.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; sc_txt.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT; scene_layer.add_child(sc_txt)
	scene_layer.add_child(lbl("اضغط للمتابعة",22,Vector2(60,vs.y-45),Color(1,1,0.8)))
	for k in range(2):
		var b:=Button.new(); b.size=Vector2(560,64); b.position=Vector2(vs.x/2-280,vs.y-420+k*80); b.add_theme_font_override("font",ar); b.add_theme_font_size_override("font_size",30); b.visible=false
		var sbn:=StyleBoxFlat.new(); sbn.bg_color=Color(1,0.93,0.6) if k==0 else Color(1,1,1); sbn.set_corner_radius_all(14); sbn.set_border_width_all(3); sbn.border_color=Color(0.2,0.15,0.3)
		b.add_theme_stylebox_override("normal",sbn); b.add_theme_stylebox_override("hover",sbn); b.add_theme_stylebox_override("pressed",sbn); b.add_theme_color_override("font_color",Color(0.1,0.08,0.2)); b.add_theme_color_override("font_hover_color",Color(0.1,0.08,0.2)); b.add_theme_color_override("font_pressed_color",Color(0.1,0.08,0.2))
		b.pressed.connect(func(): choose(k)); scene_layer.add_child(b); choice_btns.append(b)
	stats_layer=Control.new(); stats_layer.size=vs; stats_layer.visible=false; ui.add_child(stats_layer)
	var sbg:=ColorRect.new(); sbg.color=Color(0.1,0.08,0.2,0.92); sbg.size=vs; stats_layer.add_child(sbg)
	stats_layer.add_child(lbl("إحصائياتك",46,Vector2(vs.x/2-100,24)))
	var pc:=Control.new(); pc.position=Vector2(vs.x/2,vs.y/2+30); stats_layer.add_child(pc)
	pc.draw.connect(func():
		var keys=stats.keys(); var n=keys.size(); var R=190.0
		for lv in [0.25,0.5,0.75,1.0]:
			var pts:=PackedVector2Array()
			for i in range(n): pts.append(Vector2(sin(i*TAU/n),-cos(i*TAU/n))*R*lv)
			pts.append(pts[0]); pc.draw_polyline(pts,Color(1,1,1,0.35),2)
		var poly:=PackedVector2Array()
		for i in range(n): poly.append(Vector2(sin(i*TAU/n),-cos(i*TAU/n))*R*float(stats[keys[i]])/100.0)
		pc.draw_colored_polygon(poly,Color(0.4,0.9,0.55,0.55))
		for i in range(n):
			var p:Vector2=Vector2(sin(i*TAU/n),-cos(i*TAU/n))*(R+34)
			pass
		for i in range(n):
			var lb2:Label=stat_lbls[i]; lb2.text="%s %d"%[keys[i],stats[keys[i]]]
			lb2.position=pc.position+Vector2(sin(i*TAU/n),-cos(i*TAU/n))*(R+50)-Vector2(60,18))
	for i in range(5):
		var l2:=lbl("",28,Vector2.ZERO); l2.size=Vector2(120,40); l2.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; stats_layer.add_child(l2); stat_lbls.append(l2)
	stats_layer.set_meta("pc",pc)
	stats_layer.add_child(lbl("اضغط للرجوع",24,Vector2(60,vs.y-50),Color(1,1,0.8)))
func start_scene(key:String,bg:String,lines:Array):
	if scene_done.has(key): return
	cur_key=key; scene_done[key]=true; mode='scene'; phone_btn.visible=false; badge.visible=false; joy_vec=Vector2.ZERO; joy_id=-1; knob.position=base.position
	sc_bg.texture=(img_tex("res://art/%s.jpg"%bg) if bg!="" else null); scene_lines=lines; scene_i=0; scene_layer.visible=true; show_line()
var voice_map:Dictionary={}
var voice_pl:AudioStreamPlayer
func play_voice(ar:String):
	if voice_pl==null:
		voice_pl=AudioStreamPlayer.new(); add_child(voice_pl)
		var f:=FileAccess.open("res://voice/map.json",FileAccess.READ)
		if f: voice_map=JSON.parse_string(f.get_as_text())
	voice_pl.stop()
	if voice_map.has(ar):
		var st=load("res://voice/%s.ogg"%voice_map[ar])
		if st: voice_pl.stream=st; voice_pl.play()
func show_line():
	sfx('blip',randf_range(0.9,1.15))
	play_voice(scene_lines[scene_i][1])
	var l=scene_lines[scene_i]; sc_name.text=(pname if (l[0]=='أنا' and pname!='') else l[0]); sc_txt.text=l[1]; sc_face.texture=img_tex("res://art/%s.png"%l[2])
	var ch:Array=l[3] if l.size()>3 else []
	choices_on=ch.size()>0
	for k in range(2):
		choice_btns[k].visible=k<ch.size()
		if k<ch.size(): choice_btns[k].text=ch[k][0]
func choose(k:int):
	var ch:Array=scene_lines[scene_i][3]
	stats[ch[k][1]]=clampi(stats[ch[k][1]]+ch[k][2],0,100)
	if ch[k][1]=='العلاقات': add_aff(npc_of.get(cur_key,scene_lines[scene_i][0]),1)
	if ch[k].size()>3: energy=clampi(energy+ch[k][3],0,5); hearts.queue_redraw()
	choices_on=false
	for b in choice_btns: b.visible=false
	advance()
func advance():
	scene_i+=1
	if scene_i>=scene_lines.size():
		scene_layer.visible=false; mode='play'; phone_btn.visible=true; refresh_badge()
		var who:String=npc_of.get(cur_key,"")
		var day:=int(hud_min/1440.0)
		if who!="": qadd('talk',who)
		if who!="" and aff_day.get(who,-1)!=day: aff_day[who]=day; add_aff(who,1)
		if rel_queue.size()>0:
			var sc:Array=rel_queue.pop_front(); scene_done.erase("rel_"+str(Time.get_ticks_msec())); start_scene("rel_"+str(Time.get_ticks_msec()),"",sc)
	else: show_line()
func check_triggers():
	if in_room!='':
		for n in room_pts:
			var d:Vector3=player.position-n.n.position
			if Vector2(d.x,d.z).length()<n.r and not scene_done.has(n.key):
				if n.key=='r_bed':
					hud_min=(floor(hud_min/1440.0)+1)*1440.0+480.0
				n.n.rotation.y=atan2(d.x,d.z) if n.key!='r_bed' else n.n.rotation.y
				start_scene(n.key,n.bg,n.lines)
		# the home rooms have their own doors (north door / stairs); the generic south-edge exit threw the player onto the street
		if in_room!='home' and in_room!='homeg' and player.position.z>bnd.end.y-0.25 and abs(player.position.x)<1.3: exit_room()
		return
	for n in npcs:
		var d:Vector3=player.position-n.n.position
		if Vector2(d.x,d.z).length()<3.2 and not scene_done.has(n.key) and (n.key!='momo' or n.n.visible):
			n.n.rotation.y=atan2(d.x,d.z)
			start_scene(n.key,n.bg,n.lines)
	if false: start_scene('konbini',"",[["البائع","أهلاً! عروض النهاردة على الأونيجيري.","youssef_smile",[["أشتري (ادفع ٥ فلوس)","الفلوس",-5],["مش دلوقتي","الصحة",2]]]])
func _input(e):
	if mode=='select':
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
			var p:Vector2=e.position
			for who in ['girl','boy']:
				var n:Control=select_layer.get_node("p_"+who)
				if Rect2(n.position,n.size).has_point(p): pick(who)
		return
	if mode=='phone' or mode=='map': return
	if mode=='stats':
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
			stats_layer.visible=false; mode='play'
		return
	if mode=='play' and ((e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed)):
		var hp:Vector2=e.position; var vs0:=get_viewport().get_visible_rect().size
		if Rect2(vs0.x-150,vs0.y-150,130,130).has_point(hp): open_phone(); return
		if Rect2(vs0.x-340,10,330,80).has_point(hp):
			mode='stats'; stats_layer.visible=true; stats_layer.get_meta('pc').queue_redraw(); return
	if mode=='scene':
		if choices_on: return
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed) or (e is InputEventKey and e.pressed and not e.echo): advance()
		return
	var ys=get_viewport().get_visible_rect().size
	if e is InputEventScreenTouch or e is InputEventMouseButton:
		var pressed=e.pressed
		var p:Vector2=e.position
		var idx:int=(e.index if e is InputEventScreenTouch else 0)
		if pressed and joy_id==-1 and p.x<ys.x*0.5:
			joy_id=idx; joy_center=p; base.position=p; knob.position=p
		elif pressed and look_id==-1 and p.x>=ys.x*0.5:
			# right half of the screen turns the camera; it is a separate finger from the stick
			look_id=idx; look_last=p
		elif not pressed:
			if idx==joy_id: joy_id=-1; joy_vec=Vector2.ZERO; knob.position=base.position
			if idx==look_id: look_id=-1
	elif e is InputEventScreenDrag or e is InputEventMouseMotion:
		var idx2:int=(e.index if e is InputEventScreenDrag else 0)
		var is_look:bool=(idx2==look_id) if look_id!=-1 else (e is InputEventMouseMotion and joy_id==-1)
		if is_look:
			var dd:Vector2=e.position-look_last
			look_last=e.position
			cam_yaw=wrapf(cam_yaw-dd.x*0.006*ctl_sens,-PI,PI)
			cam_pitch=clampf(cam_pitch-dd.y*0.004*ctl_sens*(-1.0 if ctl_invy else 1.0),-0.32,0.30)
			fp_pitch=clampf(fp_pitch-dd.y*0.004*ctl_sens*(-1.0 if ctl_invy else 1.0),-1.2,1.2)
		elif idx2==joy_id and joy_id!=-1:
			var d:Vector2=e.position-joy_center
			joy_vec=(d/80.0).limit_length(1.0); knob.position=joy_center+joy_vec*80

func tod()->String:
	var h=int(hud_min/60.0)%24
	if h<12: return "صباحاً"
	if h<17: return "ظهراً"
	return "مساءً"

var peds:=[]
var ped_streets:=[[true,0.0,-110.0,4.0],[true,-70.0,-108.0,4.0],[true,70.0,-108.0,4.0],[false,-38.75,-108.0,108.0],[false,-100.0,-108.0,108.0]]
var cars:=[]
const KCAR_YAW:=0.0
# Hotaru vehicles: hero mesh up close, lod1 and lod2 farther out (visibility ranges, no extra scripts). They face -Z in Godot, so the wrapper turns them 180.
func hveh(name:String,tint:Color)->Node3D:
	var root:=Node3D.new(); var any:=false
	var ranges:=[[0.0,24.0,""],[24.0,52.0,"_lod1"],[52.0,400.0,"_lod2"]]
	for r in ranges:
		var path:="res://props/"+name+String(r[2])+".glb"
		if not ResourceLoader.exists(path): continue
		var inst:=inst3(path) as Node3D
		inst.rotation_degrees.y=180.0
		for mi in inst.find_children('*','MeshInstance3D',true,false):
			var m3:=mi as MeshInstance3D
			m3.material_override=pmat(tint,Color(1,1,1),0.0)
			m3.visibility_range_begin=float(r[0]); m3.visibility_range_end=float(r[1])
		root.add_child(inst); any=true
	return root if any else null
func spawn_cars():
	pglb_load("car")
	var cc=[Color(0.95,0.35,0.4),Color(0.3,0.6,0.95),Color(0.98,0.8,0.3),Color(0.45,0.8,0.55),Color(0.9,0.9,0.95)]
	var defs=[[0,-60.0,1.0],[0,-20.0,-1.0],[3,-30.0,1.0],[4,40.0,-1.0],[3,60.0,-1.0],[0,20.0,1.0],[3,0.0,-1.0],[4,-40.0,1.0]]
	var hn:=['car_taxi','car_hatch','car_kei_van','emerg_police','truck_pickup','car_hatch','car_kei_van','car_taxi']
	for i in range(defs.size()):
		var n:=Node3D.new(); add_child(n)
		var hv:Node3D=hveh(hn[i%8],Color(1,1,1) if hn[i%8] in ['car_taxi','emerg_police'] else cc[i%5])
		if hv!=null: n.add_child(hv)
		else:
			var kn:Node3D=inst3('res://models/kcar/'+['taxi','sedan','suv','police','delivery','hatchback-sports','sedan','hatchback-sports'][i%8]+'.glb'); n.add_child(kn); kn.rotation_degrees.y=KCAR_YAW; kn.scale=Vector3(1.15,1.15,1.15); toonify(kn,Color(1,1,1),0.008)
		cars.append({"n":n,"si":defs[i][0],"t":defs[i][1],"dir":defs[i][2]})
	for d2 in [[0,"truck_box",-45.0,1.0],[0,"moto",-10.0,-1.0],[0,"moto",-70.0,1.0],[0,"truck_box",30.0,-1.0],[3,"emerg_firetruck",-75.0,1.0],[4,"emerg_ambulance",15.0,-1.0]]:
		var n2:=Node3D.new(); add_child(n2)
		if d2[1]=="moto":
			var mo:=build_moto(); n2.add_child(mo); toonify(mo,Color(1,1,1),0.008)
		else:
			var hv2:Node3D=hveh(d2[1],Color(1,1,1) if d2[1]!="truck_box" else Color(0.95,0.78,0.3))
			if hv2==null:
				if d2[1]!="truck_box": n2.queue_free(); continue
				hv2=build_truck(); toonify(hv2,Color(1,1,1),0.008)
			n2.add_child(hv2)
		cars.append({"n":n2,"si":d2[0],"t":d2[2],"dir":d2[3]})
	add_bumps()
func cyl_w(r:float,w:float)->CylinderMesh:
	var m:=CylinderMesh.new(); m.top_radius=r; m.bottom_radius=r; m.height=w; m.radial_segments=12; return m
func wheel(par:Node,x:float,y:float,z:float,r:float):
	var mi:=mesh(par,cyl_w(r,0.16),Color(0.1,0.1,0.12),Vector3(x,y,z)); mi.rotation_degrees.z=90
func build_truck()->Node3D:
	var n:=Node3D.new()
	box(n,Vector3(1.9,0.3,5.2),Color(0.2,0.2,0.24),Vector3(0,0.55,0))
	box(n,Vector3(1.9,0.95,1.4),Color(0.9,0.9,0.92),Vector3(0,1.2,1.9))
	box(n,Vector3(1.7,0.45,0.05),Color(0.5,0.75,0.95),Vector3(0,1.4,2.62))
	box(n,Vector3(2.0,1.9,3.5),Color(0.95,0.7,0.2),Vector3(0,1.55,-0.7))
	for z in [1.8,-1.4,-2.1]:
		for x in [-0.95,0.95]: wheel(n,x,0.38,z,0.38)
	return n
func build_moto()->Node3D:
	var n:=Node3D.new()
	box(n,Vector3(0.35,0.35,1.2),Color(0.85,0.15,0.2),Vector3(0,0.75,0))
	box(n,Vector3(0.3,0.12,0.7),Color(0.1,0.1,0.12),Vector3(0,1.0,-0.3))
	box(n,Vector3(0.7,0.08,0.08),Color(0.2,0.2,0.2),Vector3(0,1.15,0.55))
	for z in [0.75,-0.75]: wheel(n,0,0.34,z,0.34)
	return n
func add_bumps():
	for z in [-26.0,-52.0,-78.0]:
		for i in range(12):
			var c:=Color(0.95,0.8,0.1) if i%2==0 else Color(0.12,0.12,0.12)
			box(self,Vector3(0.9,0.09,0.55),c,Vector3(-4.95+i*0.9,0.045,z),false)
const PARK_SLOTS:=[[-22.0,1.0],[-28.0,-1.0],[-58.0,-1.0],[-66.0,1.0],[-74.0,-1.0]]
func update_cars(dt:float):
	# parked, not driving: five cars stand at the curb of Main Street, the rest are hidden
	var ci:=0
	for c in cars:
		if ci<PARK_SLOTS.size(): c.si=0; c.t=PARK_SLOTS[ci][0]; c.dir=PARK_SLOTS[ci][1]
		else: c.n.visible=false; ci+=1; continue
		ci+=1
		var st:Array=ped_streets[c.si]; var lo:float=minf(st[2],st[3]); var hi:float=maxf(st[2],st[3])
		var sp:=7.0
		if st[0] and st[1]==0.0:
			for bz in [-26.0,-52.0,-78.0]:
				if absf(c.t-bz)<2.5: sp=3.0
		var pp:float=player.position.z if st[0] else player.position.x
		var lat:float=absf((player.position.x-st[1]) if st[0] else (player.position.z-st[1]))
		var ahead:float=(pp-c.t)*c.dir
		if false and in_room=='' and lat<4.0 and ahead>0.0 and ahead<9.0:
			sp=0.0
			c['hk']=c.get('hk',0.0)+dt
			if c['hk']>1.6 and c['hk']-dt<=1.6 and player.position.distance_to(c.n.position)<14.0: sfx('horn',0.95+randf()*0.2)
		else: c['hk']=0.0
		sp=0.0
		c.t+=c.dir*sp*dt
		if c.t>hi: c.t=lo
		if c.t<lo: c.t=hi
		var off:float=4.6*c.dir*(1.0 if st[0] else -1.0)
		var n:Node3D=c.n
		n.position=Vector3(st[1]+off,0.0,c.t) if st[0] else Vector3(c.t,0.0,st[1]+off)
		n.rotation.y=atan2(0.0,c.dir) if st[0] else atan2(c.dir,0.0)
		n.visible=in_room=='' and player.position.distance_to(n.position)<60.0
		if in_room=='' and n.visible:
			# solid car: push the player out of its box (half size 2.2 along, 1.0 across, plus the player's radius)
			var d3:Vector3=player.position-n.position
			var al:float=d3.z if st[0] else d3.x; var cr:float=d3.x if st[0] else d3.z
			var ha:=2.5; var hc:=1.3
			if absf(al)<ha and absf(cr)<hc and player.position.y<1.2:
				if (ha-absf(al))<(hc-absf(cr)):
					var na:float=n.position.z+signf(al)*ha if st[0] else n.position.x+signf(al)*ha
					if st[0]: player.position.z=na
					else: player.position.x=na
				else:
					var nc:float=(n.position.x if st[0] else n.position.z)+signf(cr)*hc
					if st[0]: player.position.x=nc
					else: player.position.z=nc
func spawn_peds():
	var rng:=RandomNumberGenerator.new(); rng.seed=7
	var skins=[Color(1,0.88,0.8),Color(0.9,0.7,0.55),Color(0.8,0.58,0.42)]
	var hairs=[Color(0.15,0.1,0.1),Color(0.4,0.22,0.12),Color(0.75,0.55,0.25),Color(0.55,0.25,0.55),Color(0.2,0.3,0.6)]
	var outf=[Color(0.9,0.4,0.5),Color(0.3,0.6,0.8),Color(0.95,0.8,0.3),Color(0.45,0.75,0.5),Color(0.8,0.5,0.8)]
	for i in range(0):   # no street crowd for now (Marwan: street looked untidy)
		var g:Dictionary
		if i%2==0: g=make_girl(skins[i%3],hairs[(i*2)%5],outf[i%5],outf[(i+2)%5],outf[(i+3)%5],i%4==0)
		else: g=make_boy(skins[(i+1)%3],hairs[(i*3)%5],i%3==0,outf[(i+1)%5])
		add_child(g.root)
		peds.append({"d":g,"si":i%5,"t":rng.randf_range(-100,-5),"off":(9.6 if i%2==0 else -9.6),"dir":(1.0 if i%3==0 else -1.0),"ph":rng.randf()*6.0})
		place_ped(peds[-1])
func ped_pos(p:Dictionary)->Vector3:
	var st:Array=ped_streets[p.si]
	return Vector3(st[1]+p.off,0,p.t) if st[0] else Vector3(p.t,0,st[1]+p.off)
func place_ped(p:Dictionary):
	var n:Node3D=p.d.root; n.position=ped_pos(p)
	var st:Array=ped_streets[p.si]
	var dirv:=Vector3(0,0,p.dir) if st[0] else Vector3(p.dir,0,0)
	n.rotation.y=atan2(dirv.x,dirv.z)
func update_peds(dt:float):
	for p in peds:
		var n:Node3D=p.d.root
		var st:Array=ped_streets[p.si]
		var lo:float=minf(st[2],st[3]); var hi:float=maxf(st[2],st[3])
		p.t+=p.dir*1.3*dt
		if p.t<lo or p.t>hi: p.dir=-p.dir; p.t=clampf(p.t,lo,hi)
		var d:=player.position.distance_to(n.position)
		if d>70.0:
			# jump to a street near the player, out of sight
			var best:=-1; var bd:=1e9
			for k in range(ped_streets.size()):
				var s2:Array=ped_streets[k]
				var ap:=Vector3(s2[1],0,clampf(player.position.z,-108,4)) if s2[0] else Vector3(clampf(player.position.x,-108,108),0,s2[1])
				var dd:=ap.distance_to(player.position)
				if dd<bd and randf()<0.7: bd=dd; best=k
			if best>=0:
				p.si=best; var s3:Array=ped_streets[best]
				var pt:float=(player.position.z if s3[0] else player.position.x)+randf_range(25,45)*(1.0 if randf()<0.5 else -1.0)
				p.t=clampf(pt,minf(s3[2],s3[3]),maxf(s3[2],s3[3])); p.off=9.6*(1.0 if randf()<0.5 else -1.0)
				if d>1e8: pass
		place_ped(p)
		var deep:bool=fmod(hud_min/60.0,24.0)<4.5
		n.visible=in_room=='' and not deep and player.position.distance_to(n.position)<32.0
		if not p.has("bub"):
			var lb:=Label3D.new(); lb.font=ar; lb.font_size=64; lb.pixel_size=0.007; lb.billboard=BaseMaterial3D.BILLBOARD_ENABLED; lb.no_depth_test=true; lb.modulate=Color(1,1,1); lb.outline_modulate=Color(0.25,0.1,0.2); lb.outline_size=14; lb.position=Vector3(0,2.9,0); lb.visible=false; n.add_child(lb); p["bub"]=lb; p["bt"]=0.0; p["gday"]=-1
		var bl:Label3D=p.bub
		if p.bt>0.0:
			p.bt-=dt
			if p.bt<=0.0: bl.visible=false
		elif in_room=='' and mode=='play' and player.position.distance_to(n.position)<2.6:
			var gd:=int(hud_min/1440.0)
			var hr:=int(fmod(hud_min,1440.0)/60.0)
			var greets=["أهلاً يا جميل","منور الحي!","سلام!"]
			if hr<12: greets+=["صباح الخير!","صباح النور!"]
			elif hr<18: greets+=["يوم حلو النهاردة","عاش، نهارك سعيد"]
			else: greets+=["مساء الخير","ليلة حلوة!","خلي بالك من نفسك"]
			subtitle(greets[randi()%greets.size()],2.5); p.bt=2.5
			if p.gday!=gd: p.gday=gd; stats['المجتمع']=clampi(stats['المجتمع']+1,0,100); qadd('greet')
		var sw:=sin(Time.get_ticks_msec()*0.006+p.ph)*0.6
		var dd2:Dictionary=p.d
		dd2.legl.rotation.x=sw; dd2.legr.rotation.x=-sw; dd2.arml.rotation.x=-sw*0.8; dd2.armr.rotation.x=sw*0.8

var save_t:=0.0
func save_game():
	ALSave.write(save_dict())
func save_dict()->Dictionary:
	return {'stats':stats,'inv':inv,'aff':aff,'aff_day':aff_day,'rel_seen':rel_seen,'min':hud_min,'outfit':outfit_i,'qday':qday,'qp':qp,'qdone':qdone,'year':year_shown,'owned':owned.keys(),'energy':energy,'who':who_pick,'name':pname,'read':read_ids.keys(),'px':(street_ret.x if in_room!='' else player.position.x),'pz':(street_ret.z if in_room!='' else player.position.z)}
func load_game():
	var d:=ALSave.read()
	if d.is_empty(): return
	for k in d.get('stats',{}): stats[k]=int(d.stats[k])
	for k in d.get('inv',{}): inv[k]=int(d.inv[k])
	for k in d.get('aff',{}): aff[k]=int(d.aff[k])
	aff_day=d.get('aff_day',{}); rel_seen=d.get('rel_seen',{})
	hud_min=float(d.get('min',hud_min)); if d.has('px') and in_room=='': player.position=Vector3(clampf(float(d.px),-76.0,76.0),0,clampf(float(d.pz),-118.0,4.0))
	pname=str(d.get('name',pname))
	energy=int(d.get('energy',energy))
	for k in d.get('read',[]): read_ids[k]=true
	qday=int(d.get('qday',-1)); qp=d.get('qp',{}); qdone=d.get('qdone',{}); year_shown=bool(d.get('year',false))
	for k in d.get('owned',[]): owned[int(k)]=true
	if int(d.get('outfit',0))>0: apply_outfit(int(d.outfit))
func _notification(what):
	if what==NOTIFICATION_APPLICATION_PAUSED or what==NOTIFICATION_WM_GO_BACK_REQUEST or what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		if mode!='select' and not ('shot' in OS.get_cmdline_user_args()): save_game()
var doors:=[]
var door_cd:=0.0
var door_mats:={}
var fade_rect:ColorRect=null
var fading:=false
func make_doors():
	var defs=[[1,-14.0,"cafe","الكافيه",Color(1.0,0.75,0.4)],[-1,-18.0,"konbini","كونبيني",Color(0.5,1.0,0.7)],[1,-40.0,"store","المحل",Color(0.6,0.8,1.0)],[-1,-46.0,"library","المكتبة",Color(1.0,0.85,0.5)],[-1,-70.0,"boutique","بوتيك",Color(1.0,0.6,0.8)],[1,-64.0,"home","البيت",Color(1.0,0.9,0.6)]]
	for d in defs:
		var side:int=d[0]; var z:float=d[1]
		glow_box(Vector3(0.12,2.3,1.6),d[4],Vector3(side*8.45,1.15,z),2.2)
		var t:=Label3D.new(); t.text=d[3]; t.font=ar; t.font_size=64; t.pixel_size=0.008; t.position=Vector3(side*8.3,2.75,z); t.rotation_degrees.y=-90.0 if side>0 else 90.0
		t.modulate=Color(1,1,1); t.outline_modulate=Color(0.25,0.1,0.2); t.outline_size=14; t.shaded=false; add_child(t)
		doors.append({"p":Vector3(side*8.3,0,z),"kind":d[2],"side":side})
func fade_to(cb:Callable):
	if fade_rect==null:
		fade_rect=ColorRect.new(); fade_rect.color=Color(0,0,0,0); fade_rect.mouse_filter=Control.MOUSE_FILTER_IGNORE; fade_rect.size=Vector2(4000,4000); fade_rect.z_index=100; ui.add_child(fade_rect)
	fading=true
	var tw:=create_tween(); tw.tween_property(fade_rect,"color:a",1.0,0.22); tw.tween_callback(cb); tw.tween_property(fade_rect,"color:a",0.0,0.3); tw.tween_callback(func(): fading=false)
func door_check(dt:float):
	if door_cd>0.0: door_cd-=dt
	if fading or mode!='play' or door_cd>0.0: return
	if in_room=='':
		for d in doors:
			if player.position.distance_to(d.p)<1.0:
				var kd:String=d.kind; var sd:int=d.side; var dp:Vector3=d.p; var dr:Vector3=d.get('ret',Vector3.ZERO)
				fade_to(func():
					print('DOOR_ENTER'); home_from_up=false; enter_room('homeg' if (kd=='home' and ResourceLoader.exists('res://models/interiors/home_ground_floor.glb')) else kd); street_ret=(dr if dr!=Vector3.ZERO else Vector3(sd*6.2,0,dp.z)); hud_min+=10.0; door_cd=1.2)
				return
	else:
		var o:Vector3=room_org[in_room]
		if in_room=='home' and home_v2:
			if player.position.z<o.z-(1.95 if home_large else 1.55) and absf(player.position.x-o.x)<0.7:
				# the bedroom door leads down to the ground floor, not out to the street
				if ResourceLoader.exists('res://models/interiors/home_ground_floor.glb'): fade_to(func(): home_from_up=true; enter_room('homeg'); door_cd=1.2)
				else: fade_to(func(): print('DOOR_EXIT'); exit_room(); door_cd=1.2)
		elif in_room=='homeg':
			if climbing: return
			var dA:=Vector2(player.position.x-(o.x+STAIR_A.x),player.position.z-(o.z+STAIR_A.z)).length()
			if stair_lock and dA>1.0: stair_lock=false
			if not stair_lock and dA<0.45: stair_move(true)
			elif player.position.z<o.z-3.1 and absf(player.position.x-(o.x-1.5))<0.8:
				fade_to(func(): print('DOOR_EXIT'); exit_room(); door_cd=1.2)
		elif newint_ok(in_room):
			var ni:Dictionary=NEWINT[in_room]
			if player.position.z<o.z+float(ni.ex) and absf(player.position.x-(o.x+float(ni.dx)))<0.9:
				fade_to(func(): print('DOOR_EXIT'); exit_room(); door_cd=1.2)
		elif player.position.z>o.z+3.35 and absf(player.position.x-o.x)<1.6:
			fade_to(func(): print('DOOR_EXIT'); exit_room(); door_cd=1.2)

func _process(dt):
	if loading_layer!=null: return
	if fly_on:
		fly_t+=dt
		var k:=clampf(fly_t/FLY_LEN,0.0,1.0)
		var e:=k*k*(3.0-2.0*k)
		cam.fov=lerpf(62.0,50.0,e)
		cam.position=Vector3(0.0,lerpf(68.0,9.0,e),lerpf(54.0,11.0,e))
		cam.look_at(Vector3(0.0,lerpf(0.0,3.0,e),lerpf(-34.0,-40.0,e)))
		if k>=1.0: intro_fly_end()
		return
	if title_on:
		title_t+=dt
		if not title_lite:
			# apply_gfx() runs after the title is built, so lighten it here, once
			title_lite=true
			if sun: sun.shadow_enabled=false
			if env: env.glow_enabled=false
			get_viewport().scaling_3d_scale=minf(get_viewport().scaling_3d_scale,0.6)
			cam.far=90.0
		cam.fov=56.0
		cam.position=Vector3(sin(title_t*0.11)*7.0,10.5+sin(title_t*0.17)*0.8,16.0+cos(title_t*0.11)*4.0)
		cam.look_at(Vector3(0.0,2.5,-42.0))
	if title_on: return
	# first person clips into the stairs and walls of the home: indoors there it is always third person
	if cam_fp and (in_room=='home' or in_room=='homeg'):
		cam_fp=false; if player!=null: player.visible=true
		cam.fov=55.0
	if fp_btn!=null: fp_btn.visible=(mode=='play' and not fading and in_room!='home' and in_room!='homeg')
	if fp_btn!=null: fp_btn.text=("منظور: أول" if cam_fp else "منظور: ثالث")
	door_check(dt)
	vrm_pose()
	phys_step(minf(dt,0.05))
	if fit_pending: fit_pending=false; fit_labels()
	if mode=='play' and not ('shot' in OS.get_cmdline_user_args()):
		save_t+=dt
		if save_t>15.0: save_t=0.0; save_game()
	for n in npcs:
		n.n.visible=in_room=='' and player.position.distance_to(n.n.position)<14.0
		if n.key=='momo' and (fmod(hud_min/60.0,24.0)<5.0 or fmod(hud_min/60.0,24.0)>=23.0): n.n.visible=false
		elif n.key=='momo' and n.n.visible:
			var mt:float=Time.get_ticks_msec()*0.0006
			var mx:float=1.8+1.6*sin(mt); n.n.position=Vector3(mx,0.05*absf(sin(mt*9.0)),-12.0)
			n.n.rotation.y=(1.57 if cos(mt)>0 else -1.57)
		if n.n.visible and n.key!='momo':
			var ph:float=float(n.n.get_instance_id()%97)
			var tt:float=Time.get_ticks_msec()*0.0021+ph
			n.n.scale=Vector3(1.0,1.0+0.012*sin(tt),1.0)
			var al=n.n.get_node_or_null("arml"); var ar2=n.n.get_node_or_null("armr")
			if al: al.rotation.z=0.06+0.05*sin(tt+0.8)
			if ar2: ar2.rotation.z=-0.06-0.05*sin(tt+0.8)
	if in_room=='' and peds.size()>0: update_peds(dt)
	if in_room=='' and cars.size()>0: update_cars(dt)
	if city_map and city_map.visible and map_layer.visible: city_dot.queue_redraw()
	if mode!='play':
		if mode=='scene': return
		return
	check_triggers()
	hud_min+=minf(dt,0.25)*2.0   # a load hitch must not skip game time
	apply_tod(dt)
	var hh=int(hud_min/60.0)%12; if hh==0: hh=12
	var day=1+int(hud_min/1440.0)
	if day>=29 and not year_shown and mode=='play' and in_room=='': year_shown=true; show_year_end()
	var ht="يوم %d، %s، %s"%[day,tod(),["ربيع","صيف","خريف","شتاء"][int((day-1)/7)%4]]
	if ht!=hud_time.text: hud_time.text=ht
	if hud_name.text!=pname: hud_name.text=pname
	if mode=='play' and in_room=='' and player.position.x>18.0 and player.position.x<66.0:
		bench_cd-=dt
		var bz:float=player.position.z
		var nearb:=false
		for k in range(5):
			var bx:float=20.0+k*9.0
			if (absf(player.position.x-bx)<1.3 and absf(bz+7.2)<1.2) or (absf(player.position.x-bx-4.0)<1.3 and absf(bz+13.8)<1.2): nearb=true
		if nearb and bench_cd<=0.0:
			bench_cd=40.0; hud_min+=20.0; hud_clock.queue_redraw()
			if energy<5: energy+=1; hearts.queue_redraw()
			stats['الصحة']=clampi(stats['الصحة']+1,0,100)
			player_say("قعدت ارتاحت شوية على الكنبة"); qadd("rest")
	if sub_t>0.0:
		sub_t-=dt
		if sub_t<=0.0 and sub_panel!=null: sub_panel.visible=false
	if int(hud_min)%5==0 and int(hud_min)!=last_min: last_min=int(hud_min); hud_clock.queue_redraw()
	var v:=joy_vec
	var k:=Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	if k.length()>0.1: v=k
	var moving=v.length()>0.1
	if moving:
		var dir:=Vector3(v.x,0,v.y).normalized()
		if cam_fp: dir=dir.rotated(Vector3.UP,cam_yaw)
		pbody.velocity.x=dir.x*v.length()*4.2
		pbody.velocity.z=dir.z*v.length()*4.2
		var tgt=atan2(dir.x,dir.z)
		player.rotation.y=lerp_angle(player.rotation.y,tgt,10*dt)
		walk_t+=dt*9.0*v.length()
		foot_t-=dt
		if foot_t<=0: foot_t=0.36/max(v.length(),0.4); sfx('foot',randf_range(0.85,1.15))
		var sw=sin(walk_t)*0.7
		legl.rotation.x=sw; legr.rotation.x=-sw; arml.rotation.x=-sw*0.8; armr.rotation.x=sw*0.8
	else:
		pbody.velocity.x=0.0; pbody.velocity.z=0.0
		for n in [legl,legr,arml,armr]: n.rotation.x=lerp(n.rotation.x,0.0,10*dt)
	# gravity + slide, then the walk area still bounds the whole block
	# Fall-through guard: after the long load (or any hitch) the frame delta can be seconds. move_and_slide
	# then moves by velocity*delta in one jump, so skip the step on hitch frames and cap gravity.
	if climbing: pbody.velocity=Vector3.ZERO
	if dt>0.1:
		# slow frame (under 10 fps) or a load hitch: no gravity, but never freeze the walk.
		# Move a capped step by hand, otherwise a phone below 10 fps cannot move at all.
		# collide in short steps so a slow frame cannot carry the player through a wall
		var hv:=Vector3(pbody.velocity.x,0.0,pbody.velocity.z)*minf(dt,0.15)
		var nst:=maxi(1,int(ceil(hv.length()/0.25)))
		for _i in nst:
			if pbody.move_and_collide(hv/float(nst))!=null: break
		pbody.velocity=Vector3.ZERO
	else:
		pbody.velocity.y=maxf(pbody.velocity.y-22.0*dt,-12.0)
		pbody.move_and_slide()
	player.position=clamp_walk(player.position)
	# the sidewalk is 0.2 high but the collision floor is flat: lift the feet onto it on the main street
	if in_room=='' and absf(player.position.x)<=10.6 and player.position.z>-120.0:
		var gy:=phys_ground(player.position.x)
		if player.position.y<gy: player.position.y=gy; pbody.velocity.y=0.0
	if player.position.y<-0.3:
		# safety net: never let the player end up under the ground (all floors are at y=0)
		player.position.y=0.0; pbody.velocity=Vector3.ZERO
	var indoors:bool=(in_room!='' and in_room!='kyoto' and in_room!='shinjuku' and in_room!='osaka' and in_room!='sendai' and in_room!='hiroshima' and in_room!='okinawa' and in_room!='nagasaki')
	# third-person orbit: the look finger turns this yaw/pitch around the player
	var cdist:=(5.6 if indoors else 6.0)
	var hv2:bool=(in_room=='home' and home_v2)
	if hv2: cdist=3.0
	var hroom:bool=(in_room=='home' or in_room=='homeg')
	if hv2: cam.fov=50.0        # large bedroom 5.2 x 4.6 m: close, steep camera (Hotaru's numbers: fov 50, height 6.2, distance 3.0)
	elif hroom: cam.fov=64.0
	elif indoors: cam.fov=50.0
	elif in_room=='': cam.fov=50.0   # street: narrower lens, spaces feel bigger
	var lift:=sin(cam_pitch)*cdist
	var target=player.position+Vector3(0,0,cdist).rotated(Vector3.UP,cam_yaw)+Vector3(0,(6.2 if hv2 else (7.6 if hroom else (5.6 if indoors else 3.6)))+lift,0)
	if indoors and bnd.size.x>0.0 and not cam_fp:
		# keep the camera over the room: never drift out over the empty space around it
		target.x=clampf(target.x,bnd.position.x-1.0,bnd.end.x+1.0)
	if get_tree().root.has_meta("x"): return
	if cam_fp:
		cam.position=player.position+Vector3(0,1.55,0); cam.rotation=Vector3(fp_pitch,cam_yaw,0)
		petals.position=player.position+Vector3(0,6,-9)
		return
	cam.position=cam.position.lerp(target,min(1.0,6*dt))
	cam.look_at(player.position+Vector3(0,0,-1.4).rotated(Vector3.UP,cam_yaw)+Vector3(0,(0.3 if indoors else 2.6)+lift*0.85,0))
	petals.position=player.position+Vector3(0,6,-9)

var frames:=0

var walk_rects:=[Rect2(-48.5,-93.5,17,92),Rect2(31.5,-93.5,17,73.5),Rect2(-48.5,-10.5,40,17),Rect2(-8.5,-120,17,126),Rect2(8,-19.5,53,18),Rect2(-78.5,-114,17,120),Rect2(61.5,-114,17,120),Rect2(-112,-47.25,224,17),Rect2(-112,-108.5,224,17)]

# ---- light physics: solid props + kickable props (custom sim, cheap on weak phones)
var solids:=[]   # [Vector2 pos, radius]
var kicks:=[]    # {n,vel,ang,r,kind}
func phys_ground(x:float)->float:
	return 0.2 if absf(x)>5.6 else 0.0
func spawn_kickables():
	var rng:=RandomNumberGenerator.new(); rng.seed=7
	for i in range(16):
		var side:=-1.0 if i%2==0 else 1.0
		var z:=-4.0-float(i)*7.3
		var x:=side*rng.randf_range(5.9,6.8)
		var kind:=i%3  # 0 can, 1 cone, 2 ball
		var n:=Node3D.new(); add_child(n)
		var r:=0.12
		if kind==0:
			var c:=CylinderMesh.new(); c.top_radius=0.06; c.bottom_radius=0.06; c.height=0.14; mesh(n,c,Color(0.85,0.12,0.15),Vector3.ZERO,false); r=0.07
		elif kind==1:
			var c:=CylinderMesh.new(); c.top_radius=0.02; c.bottom_radius=0.16; c.height=0.4; mesh(n,c,Color(1,0.45,0.1),Vector3.ZERO,false); r=0.16
		else:
			mesh(n,ALUtil.sph(0.16),Color(0.95,0.95,1.0),Vector3.ZERO,false); r=0.16
		n.position=Vector3(x,phys_ground(x)+r,z)
		kicks.append({'n':n,'vel':Vector3.ZERO,'ang':Vector3.ZERO,'r':r,'kind':kind})
func phys_step(dt:float):
	if in_room!='': return
	var pp:=Vector2(player.position.x,player.position.z)
	for k in kicks:
		var n:Node3D=k.n; var vel:Vector3=k.vel; var r:float=k.r
		var d:=Vector2(n.position.x-pp.x,n.position.z-pp.y)
		if d.length()<0.55+r and vel.length()<5.0:
			var dd:=d.normalized() if d.length()>0.01 else Vector2(0,-1)
			var sp:=maxf(joy_vec.length()*5.5,3.0) if (joy_vec.length()>0.1 or Input.get_vector("ui_left","ui_right","ui_up","ui_down").length()>0.1) else 1.2
			vel=Vector3(dd.x*sp,2.2,dd.y*sp)
			k.ang=Vector3(randf_range(-8,8),randf_range(-4,4),randf_range(-8,8)) if k.kind!=2 else Vector3(dd.y*sp/r,0,-dd.x*sp/r)
			sfx('foot',1.6)
		vel.y-=14.0*dt
		var np:Vector3=n.position+vel*dt
		var gy:float=phys_ground(np.x)+r
		if np.y<gy:
			np.y=gy
			if vel.y<-0.6: vel.y=-vel.y*0.45
			else: vel.y=0.0
			var fr:float=exp(-3.0*dt)
			vel.x*=fr; vel.z*=fr; k.ang*=fr
		# curb: step up on the sidewalk if low
		for so in solids:
			var q:Vector2=Vector2(np.x,np.z)-so[0]
			if q.length()<so[1]+r:
				var nrm:=q.normalized() if q.length()>0.001 else Vector2(1,0)
				np.x=so[0].x+nrm.x*(so[1]+r); np.z=so[0].y+nrm.y*(so[1]+r)
				var vn:=vel.x*nrm.x+vel.z*nrm.y
				if vn<0: vel.x-=1.6*vn*nrm.x; vel.z-=1.6*vn*nrm.y
		np.x=clampf(np.x,-8.5,8.5)
		n.position=np; k.vel=vel
		n.rotate_x(k.ang.x*dt); n.rotate_y(k.ang.y*dt); n.rotate_z(k.ang.z*dt)
	# player is pushed out of solid props
	for so in solids:
		var q:Vector2=pp-so[0]
		if q.length()<so[1]+0.3:
			var nrm:=q.normalized() if q.length()>0.001 else Vector2(1,0)
			player.position.x=so[0].x+nrm.x*(so[1]+0.3); player.position.z=so[0].y+nrm.y*(so[1]+0.3)

var room_walls:={}
func reg_walls(kind:String,before:int):
	var arr:=[]; var ch:=get_children()
	for ci in range(before,ch.size()):
		var top:Node=ch[ci]
		var cands:=[top]; cands.append_array(top.find_children('*','Node3D',true,false))
		for c in cands:
			var fp:String=c.scene_file_path
			if fp=='' or not (c is Node3D): continue
			var low:=fp.to_lower()
			if low.contains('torii') or low.contains('bridge') or low.contains('lamp') or low.contains('lantern') or low.contains('tree'): continue
			var bb:=ALUtil.node_aabb(c)
			if bb.size.y<2.5 or bb.size.x>40 or bb.size.z>40 or bb.size.x<1.0 or bb.size.z<1.0: continue
			arr.append(Rect2(bb.position.x+0.25,bb.position.z+0.25,bb.size.x-0.5,bb.size.z-0.5))
	room_walls[kind]=arr


# Hotaru's interior collider boxes (room-origin relative). Boxes are shrunk 0.15 m per side because push_walls grows them by the player radius,
# so a 0.8 m aisle stays about 0.5 m wide for the player instead of closing up.
const IC=preload("res://interior_colliders.gd")
# The cafe and library models hide their window glass inside the wall slab, so the two back-wall windows showed the dark frame back.
# A soft sky-coloured pane on the inside face fixes that until the models get proper glass.
const WGLASS:={"cafe":{"x":[-2.05,2.05],"w":1.9,"y0":1.15,"y1":2.2,"z":-2.92},"library":{"x":[-2.4,2.4],"w":2.2,"y0":1.3,"y1":2.7,"z":-3.915}}
func win_glass(kind:String,o:Vector3):
	if not WGLASS.has(kind): return
	var d:Dictionary=WGLASS[kind]
	for cx in d.x:
		var q:=QuadMesh.new(); q.size=Vector2(float(d.w),float(d.y1)-float(d.y0))
		var mt:=StandardMaterial3D.new(); mt.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED; mt.albedo_color=Color(0.74,0.87,0.96)
		mt.emission_enabled=true; mt.emission=Color(0.74,0.87,0.96); mt.emission_energy_multiplier=0.35
		q.material=mt
		var mi:=MeshInstance3D.new(); mi.mesh=q; mi.position=o+Vector3(float(cx),(float(d.y0)+float(d.y1))*0.5,float(d.z)); add_child(mi)
func ic_walls(key:String,o:Vector3)->Array:
	var arr:=[]
	var d:Dictionary=IC.INTERIOR_COLLIDERS
	if not d.has(key): return arr
	for b in d[key]:
		if str(b.id).ends_with('_pit'): continue   # metro track pit: already outside the walkable bounds
		var c:Vector3=b.c; var s:Vector3=b.s
		var r:=Rect2(o.x+c.x-s.x*0.5,o.z+c.z-s.z*0.5,s.x,s.z).grow(-0.15)
		if r.size.x<=0.0 or r.size.y<=0.0: continue
		arr.append(r)
	return arr
func push_walls(p:Vector3)->Vector3:
	if not room_walls.has(in_room): return p
	# two passes: a corner between two wall rects used to flip the player between them every frame (visible jitter)
	return push_walls1(push_walls1(p))
func push_walls1(p:Vector3)->Vector3:
	for r in room_walls[in_room]:
		var rr:Rect2=r.grow(0.3)
		if rr.has_point(Vector2(p.x,p.z)):
			var dl:=p.x-rr.position.x; var dr:=rr.end.x-p.x; var dt:=p.z-rr.position.y; var db:=rr.end.y-p.z
			var m:=minf(minf(dl,dr),minf(dt,db))
			if m==dl: p.x=rr.position.x
			elif m==dr: p.x=rr.end.x
			elif m==dt: p.z=rr.position.y
			else: p.z=rr.end.y
	return p

func build_collisions():
	# ground slab wide enough to cover the street and the room areas at x 300+
	var gb:=StaticBody3D.new(); var gcs:=CollisionShape3D.new(); var gsh:=BoxShape3D.new()
	gsh.size=Vector3(900,4.0,900); gcs.shape=gsh; gcs.position=Vector3(250,-2.0,-50); gb.add_child(gcs); add_child(gb)
	# one box per building footprint registered while the street was built
	var n:=0
	for r in occ:
		var w:float=absf(float(r[1])-float(r[0])); var d:float=absf(float(r[3])-float(r[2]))
		if w<1.0 or d<1.0: continue
		var b:=StaticBody3D.new(); var c:=CollisionShape3D.new(); var sh:=BoxShape3D.new()
		sh.size=Vector3(w,12.0,d); c.shape=sh
		c.position=Vector3((float(r[0])+float(r[1]))*0.5,6.0,(float(r[2])+float(r[3]))*0.5)
		b.add_child(c); add_child(b); n+=1
	print("COLL bodies=",n," lots=",occ.size())

func clamp_walk(p:Vector3)->Vector3:
	if in_room!='':
		if climbing: return p   # the scripted stair walk goes through the shaft walls on purpose
		return push_walls(Vector3(clamp(p.x,bnd.position.x,bnd.end.x),p.y,clamp(p.z,bnd.position.y,bnd.end.y)))
	var best:=Vector3.ZERO; var bd:=1e9
	for r in walk_rects:
		var q:=Vector3(clamp(p.x,r.position.x,r.end.x),p.y,clamp(p.z,r.position.y,r.end.y))
		var d:=q.distance_squared_to(p)
		if d<bd: bd=d; best=q
	return best

func _physics_process(_d):
	if loading_layer!=null: return
	if "shot" in OS.get_cmdline_user_args():
		frames+=1
		if frames<8: joy_vec=Vector2(0.0,-1)
		if frames==30 and 'scene' in OS.get_cmdline_user_args(): player.position.z=-76
		if frames==40 and 'choice' in OS.get_cmdline_user_args(): advance()
		if frames==40 and 'stats' in OS.get_cmdline_user_args(): advance(); choose(0); mode='stats'; stats_layer.visible=true; stats_layer.get_meta('pc').queue_redraw()
		if frames==30 and 'hero' in OS.get_cmdline_user_args(): scene_layer.visible=false; mode='play'; ui.visible=false
		if frames>=50 and frames<=59 and 'hero' in OS.get_cmdline_user_args():
			joy_vec=Vector2.ZERO; get_tree().root.set_meta("x",true); cam.fov=30; cam.position=player.position+Vector3(0.5,2.05,-2.6); cam.look_at(player.position+Vector3(0,1.85,0))
		if frames==59 and "front" in OS.get_cmdline_user_args():
			cam.position=player.position+Vector3(0.9,2.0,-3.0); cam.fov=40; cam.look_at(player.position+Vector3(0,1.7,0)); get_tree().root.set_meta('x',true); player.rotation.y=2.9
		if frames==30 and 'cast' in OS.get_cmdline_user_args():
			var ni:=1 if 'k1' in OS.get_cmdline_user_args() else (4 if 'k4' in OS.get_cmdline_user_args() else 0)
			var tp:Vector3=npcs[ni].n.position; player.position=tp+Vector3(0,0,9); scene_layer.visible=false; mode='play'
		if frames>=50 and frames<=59 and 'cast' in OS.get_cmdline_user_args():
			var ni2:=1 if 'k1' in OS.get_cmdline_user_args() else (4 if 'k4' in OS.get_cmdline_user_args() else 0)
			var nn:Node3D=npcs[ni2].n; nn.rotation.y=0; player.visible=false; get_tree().root.set_meta("x",true)
			cam.position=nn.position+Vector3(0.6,2.0,3.6); cam.fov=40; cam.look_at(nn.position+Vector3(0,1.45,0))
		if frames==30 and 'ptr' in OS.get_cmdline_user_args():
			var pi0:int=int(OS.get_cmdline_user_args()[-1]); player.position=npcs[pi0].n.position+Vector3(0,0,9); scene_layer.visible=false; mode='play'; ui.visible=false
		if frames>=50 and frames<=59 and 'ptr' in OS.get_cmdline_user_args():
			var pi:int=int(OS.get_cmdline_user_args()[-1]); var pn:Node3D=npcs[pi].n; pn.rotation.y=0; player.visible=false; get_tree().root.set_meta("x",true)
			cam.position=pn.position+Vector3(0.1,2.0,2.3); cam.fov=40; cam.look_at(pn.position+Vector3(0,1.75,0))
		if frames==40 and ('night' in OS.get_cmdline_user_args() or 'deep' in OS.get_cmdline_user_args()): env_t=0.0
		if frames==100 and ('night' in OS.get_cmdline_user_args() or 'deep' in OS.get_cmdline_user_args()): pass
		if frames==40 and 'map' in OS.get_cmdline_user_args(): mode='play'; open_map()
		if frames==40 and 'rel' in OS.get_cmdline_user_args(): mode='play'; add_aff('كايتو',4); add_aff('أياني',7); add_aff('مومو',1); open_phone(); open_app(5)
		if frames==40 and 'ward' in OS.get_cmdline_user_args(): mode='play'; apply_outfit(1); open_phone(); open_app(6)
		if frames==40 and 'mapapp' in OS.get_cmdline_user_args(): mode='play'; open_phone(); open_app(0)
		if frames==32 and 'znight' in OS.get_cmdline_user_args(): hud_min=22.0*60.0; env_t=0.0
		if frames==32 and 'zday' in OS.get_cmdline_user_args(): hud_min=12.0*60.0; env_t=0.0
		if frames==30 and 'kyoto' in OS.get_cmdline_user_args(): mode='play'; scene_layer.visible=false; enter_room('kyoto')
		if frames==40 and 'kyoto2' in OS.get_cmdline_user_args(): player.position=room_org['kyoto']+Vector3(0,0,-17); cam.position=player.position+Vector3(0,3.6,6.0)
		if frames==30 and 'shinjuku' in OS.get_cmdline_user_args(): mode='play'; scene_layer.visible=false; enter_room('shinjuku')
		if frames==50: print('PERF tris=',Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),' calls=',Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		if frames==40 and 'settingsapp' in OS.get_cmdline_user_args(): mode='play'; open_phone(); open_app(4); fps_on=true; fps_lbl.visible=true
		if frames==30 and 'osaka' in OS.get_cmdline_user_args(): mode='play'; scene_layer.visible=false; enter_room('osaka')
		if frames==30 and 'nagasaki' in OS.get_cmdline_user_args(): mode='play'; scene_layer.visible=false; enter_room('nagasaki')
		if frames==30 and 'okinawa' in OS.get_cmdline_user_args(): mode='play'; scene_layer.visible=false; enter_room('okinawa')
		if frames==30 and 'hiroshima' in OS.get_cmdline_user_args(): mode='play'; scene_layer.visible=false; enter_room('hiroshima')
		if frames==30 and 'sendai' in OS.get_cmdline_user_args(): mode='play'; scene_layer.visible=false; enter_room('sendai')
		if frames==44 and 'mapicons' in OS.get_cmdline_user_args(): mv_filter=0; mv_locate(); mv_zoom=2.9; mv_pan=-(WDIST[1][2]*mv_size*2.9-mv_size*0.5)+Vector2(0,40); mv_clamp()
		if frames==44 and 'districtz' in OS.get_cmdline_user_args(): mv_zoom=3.4; mv_pan=-(WDIST[1][2]*mv_size*3.4-mv_size*0.5); mv_clamp(); mv.queue_redraw()
		if frames==40 and ('districts' in OS.get_cmdline_user_args() or 'mapicons' in OS.get_cmdline_user_args() or 'districtz' in OS.get_cmdline_user_args()): mode='play'; open_phone(); open_app(0); world_refresh(); world_layer.visible=true; district_layer.visible=true; district_select(1)
		if frames==40 and 'worldmap' in OS.get_cmdline_user_args(): mode='play'; open_phone(); open_app(0); world_refresh(); world_layer.visible=true
		if frames==40 and 'ctltab' in OS.get_cmdline_user_args(): mode='play'; open_phone(); set_tab=4; open_app(4)
		if frames==40 and 'gfxtab' in OS.get_cmdline_user_args(): mode='play'; open_phone(); set_tab=1; open_app(4)
		if frames==50 and 'gfxscroll' in OS.get_cmdline_user_args() and gx_scroll: gx_scroll.scroll_vertical=620
		if frames==40 and 'sett' in OS.get_cmdline_user_args(): mode='play'; open_phone(); open_app(4)
		if frames==40 and 'year' in OS.get_cmdline_user_args(): mode='play'; add_aff('أياني',7); stats['الدراسة']=80; hud_min=28*1440.0+600.0
		if frames==40 and ('lib' in OS.get_cmdline_user_args() or 'libtalk' in OS.get_cmdline_user_args()): mode='play'; scene_layer.visible=false; travel('library')
		if frames==52 and 'libtalk' in OS.get_cmdline_user_args():
			for nn in npcs:
				if nn.key=='r_huda': player.position=nn.n.position+Vector3(0,0,2.5)
		if frames==30 and 'fly' in OS.get_cmdline_user_args(): mode='play'; scene_layer.visible=false; who_pick='girl'; intro_begin(); intro_finish(); fly_t=3.2
		if frames==30 and 'name' in OS.get_cmdline_user_args(): mode='play'; scene_layer.visible=false; who_pick='girl'; intro_begin()
		if frames==40 and 'bout' in OS.get_cmdline_user_args(): mode='play'; scene_layer.visible=false; travel('boutique')
		if frames==40 and 'quest' in OS.get_cmdline_user_args(): mode='play'; qadd('talk','a'); qadd('park'); qadd('rest'); qadd('greet'); qadd('greet'); open_phone(); open_app(7)
		if frames==40 and 'phone7' in OS.get_cmdline_user_args(): mode='play'; open_phone()
		if frames==42 and 'city' in OS.get_cmdline_user_args(): city_map.visible=true; player.position=Vector3(0,0,-60)
		if frames==40 and 'phone' in OS.get_cmdline_user_args(): mode='play'; open_phone()
		if frames==40 and 'msgs' in OS.get_cmdline_user_args(): mode='play'; hud_min=30300.0; open_msgs()
		for rk in ['cafe','konbini','home','class','store']:
			if frames==36 and rk in OS.get_cmdline_user_args(): mode='play'; scene_done.clear(); travel({'class':'school'}.get(rk,rk))
			if frames==50 and rk in OS.get_cmdline_user_args(): scene_layer.visible=false; mode='play'
			if frames==52 and rk in OS.get_cmdline_user_args(): for p in room_pts: scene_done[p.key]=true
			if frames==52 and rk in OS.get_cmdline_user_args(): player.position+=Vector3(-2.0,0,-1.5) if rk!='home' else Vector3(-1.5,0,-3.0)
		if frames==20 and 'outw' in OS.get_cmdline_user_args(): scene_layer.visible=false; mode='play'; phone_btn.visible=true; player.position=Vector3(0,0,-20); apply_outfit(3)
		if frames==20 and 'newst' in OS.get_cmdline_user_args(): scene_layer.visible=false; mode='play'; phone_btn.visible=true; player.position=Vector3(-68.5,0,-14); player.rotation.y=PI
		if frames==20 and 'snow' in OS.get_cmdline_user_args(): scene_layer.visible=false; mode='play'; phone_btn.visible=true; player.position=Vector3(0,0,-20); hud_min=21*1440.0+600.0
		if frames==20 and 'cmp' in OS.get_cmdline_user_args():
			scene_layer.visible=false; mode='play'; player.position=Vector3(0,0,-6); get_tree().root.set_meta('x',true)
			var vr:Node3D=inst3('res://models/shino_hq.glb'); add_child(vr); vr.position=Vector3(1.0,0,-6); vr.rotation_degrees.y=0
			var og=vrm_char('res://models/fumi_src.glb'); add_child(og.root); og.root.position=Vector3(-0.6,0,-6); og.root.rotation_degrees.y=180; player.visible=false
			vr.queue_free(); var vs=vrm_char('res://models/fumi_hq.glb'); add_child(vs.root); vs.root.position=Vector3(0.9,0,-6); vs.root.rotation_degrees.y=180
		if frames>=20 and frames<60 and 'cmp' in OS.get_cmdline_user_args(): cam.fov=40; cam.position=Vector3(0.15,1.2,-9.0); cam.look_at(Vector3(0.15,0.95,-6))
		if frames>=20 and frames<70 and 'phys' in OS.get_cmdline_user_args():
			scene_layer.visible=false; mode='play'; get_tree().root.set_meta('x',true)
			if frames==20: player.position=Vector3(5.6,0,-3.0); kicks[0].n.position=Vector3(6.0,0.3,-4.0)
			if frames==30: kicks[1].n.position=Vector3(5.6,0.3,-4.2); kicks[0].vel=Vector3(0,0,-4); kicks[0].ang=Vector3(-14,0,0)
			if frames==36: kicks[0].vel=Vector3(0.5,3.5,-2)
			cam.fov=45; cam.position=Vector3(3.5,2.0,-0.5); cam.look_at(Vector3(5.8,0.5,-5.0))
		if frames>=20 and frames<70 and 'shgal' in OS.get_cmdline_user_args():
			scene_layer.visible=false; mode='play'; get_tree().root.set_meta('x',true); player.position=Vector3(0,0,40)
			if frames==20:
				var nm=['low-poly-shinto-shrine','torii-shrine-gate-set','japanese-machiya-townhouse','traditional-japanese-inn','japanese-tea-house','japanese-snack-shop','ramen-street-stall','five-storey-pagoda']
				var x:=-4.5*nm.size()
				for q in nm:
					var kn:Node3D=inst3('res://models/shuriken/'+q+'.glb'); add_child(kn); var bb:=ALUtil.node_aabb(kn); kn.position=Vector3(x,0,0); x+=bb.size.x+3.0; print('SH ',q,' ',bb.size)
			cam.fov=55; cam.position=Vector3(0,9,46); cam.look_at(Vector3(0,3,0))
		if frames>=20 and frames<70 and ('kcars' in OS.get_cmdline_user_args() or 'kbld' in OS.get_cmdline_user_args()):
			scene_layer.visible=false; mode='play'; get_tree().root.set_meta('x',true); player.position=Vector3(0,0,20)
			if frames==20:
				var nm=['taxi','police','sedan','suv','delivery','hatchback-sports'] if 'kcars' in OS.get_cmdline_user_args() else ['building-a','building-d','building-h','building-k','building-skyscraper-a','building-skyscraper-c','low-detail-building-wide-a','building-n']
				var x:=-6.0 if 'kcars' in OS.get_cmdline_user_args() else -30.0
				for q in nm:
					var kn:Node3D=inst3('res://models/'+('kcar/' if 'kcars' in OS.get_cmdline_user_args() else 'kbld/')+q+'.glb'); add_child(kn)
					var bb:=AABB(); var first:=true
					for mi in kn.find_children('*','MeshInstance3D',true,false):
						var a:AABB=mi.get_aabb(); if first: bb=a; first=false
						else: bb=bb.merge(a)
					print('KSZ ',q,' ',bb.size)
					kn.position=Vector3(x,0,-8.0 if 'kcars' in OS.get_cmdline_user_args() else -14.0); x+=2.6 if 'kcars' in OS.get_cmdline_user_args() else 9.0
					kn.rotation_degrees.y=200 if 'kcars' in OS.get_cmdline_user_args() else 180
					if 'kbld' in OS.get_cmdline_user_args(): kn.scale=Vector3(8,8,8)
			if 'kcars' in OS.get_cmdline_user_args(): cam.fov=50; cam.position=Vector3(-1.5,2.4,-3.0); cam.look_at(Vector3(-1.2,0.6,-8.0))
			else: cam.fov=60; cam.position=Vector3(-3.0,6.0,10.0); cam.look_at(Vector3(-3.0,6.0,-14.0))
		if frames==20 and 'izk' in OS.get_cmdline_user_args():
			scene_layer.visible=false; mode='play'; get_tree().root.set_meta('x',true); player.position=Vector3(0,0,20)
			var nms:=["alley_wall_bay","upper_storey_bay","upper_storey_balcony_bay","shopfront_shutter_bay","ramen_shop_front_bay","izakaya_front_bay","alley_roof_cap_bay"]
			for q in range(nms.size()):
				var nn:=izk(nms[q],Vector3(-9.0+q*3.2,0,-10.0)); print("AABB ",nms[q]," ",ALUtil.node_aabb(nn))
			cam.fov=60; cam.position=Vector3(0,3,-3); cam.look_at(Vector3(0,2,-10))
		if frames==20 and 'vend' in OS.get_cmdline_user_args():
			scene_layer.visible=false; mode='play'; get_tree().root.set_meta('x',true); player.position=Vector3(0,0,20)
			vending2(Vector3(-1.4,0,-8.0),0.0,Color(0.9,0.2,0.25),0); vending2(Vector3(0,0,-8.0),0.0,Color(0.2,0.5,0.9),1); vending2(Vector3(1.4,0,-8.0),0.0,Color(0.25,0.7,0.5),2)
			cam.fov=40; cam.position=Vector3(0.1,1.5,-4.2); cam.look_at(Vector3(0,1.0,-8.0))
		if frames==20 and 'stn' in OS.get_cmdline_user_args(): scene_layer.visible=false; mode='play'; player.position=Vector3(2,0,-22); get_tree().root.set_meta('x',true); cam.fov=60; cam.position=Vector3(-2,3.0,-4); cam.look_at(Vector3(18,3.0,-14))
		if frames==20 and ('bot' in OS.get_cmdline_user_args() or 'botf' in OS.get_cmdline_user_args() or 'app' in OS.get_cmdline_user_args()):
			scene_layer.visible=false; mode='play'; phone_layer.visible=true; app_full='botf' in OS.get_cmdline_user_args(); open_app(10 if 'app' not in OS.get_cmdline_user_args() else 7)
			if 'app' not in OS.get_cmdline_user_args():
				for q in ['ازيك','احكيلي عن طوكيو','ضحكني','انت بتحب الفيزياء']: ai_edit.text=q; ai_send()
		if frames>=20 and frames<60 and 'carc' in OS.get_cmdline_user_args(): scene_layer.visible=false; mode='play'; player.position=Vector3(0,0,-5); get_tree().root.set_meta('x',true); cars[0].t=-30.0; var cp:Vector3=cars[0].n.position; cam.fov=45; cam.position=cp+Vector3(-3.6,1.5,-6.0); cam.look_at(cp+Vector3(0,0.8,0))
		if frames==20 and 'veh' in OS.get_cmdline_user_args(): scene_layer.visible=false; mode='play'; phone_btn.visible=true; player.position=Vector3(0,0,-14); cars[8].t=-27.0; cars[9].t=-33.0
		if frames==20 and 'cars' in OS.get_cmdline_user_args(): scene_layer.visible=false; mode='play'; phone_btn.visible=true; player.position=Vector3(0,0,-22); cars[0].t=-30.0; cars[1].t=-34.0
		if frames==20 and 'greet' in OS.get_cmdline_user_args(): scene_layer.visible=false; mode='play'; phone_btn.visible=true; peds[0].si=0; peds[0].off=9.6; peds[0].t=-20.0; player.position=Vector3(9.6,0,-16.5)
		if frames==20 and 'talk' in OS.get_cmdline_user_args(): scene_layer.visible=false; mode='play'; player.position=Vector3(-68.5,0,-17.5)
		if frames==30 and 'talk' in OS.get_cmdline_user_args(): start_scene('w1','',npcs[5].lines)
		if frames==20 and 'momo' in OS.get_cmdline_user_args(): scene_layer.visible=false; mode='play'; player.position=Vector3(0,0,-6)
		if frames==20 and 'doortest' in OS.get_cmdline_user_args(): scene_layer.visible=false; mode='play'; player.position=Vector3(8.0,0,-14.0)
		if frames>=70 and frames<75 and 'doorexit' in OS.get_cmdline_user_args(): player.position=room_org['cafe']+Vector3(0,0,3.6); door_cd=0.0
		if frames==20 and 'doorexit' in OS.get_cmdline_user_args(): scene_layer.visible=false; mode='play'; player.position=Vector3(8.0,0,-14.0)
		if frames==20 and 'bench' in OS.get_cmdline_user_args(): scene_layer.visible=false; mode='play'; energy=2; player.position=Vector3(20.0,0,-7.2)
		if frames==20 and ('night' in OS.get_cmdline_user_args() or 'deep' in OS.get_cmdline_user_args()): scene_layer.visible=false; mode='play'; player.position=Vector3(0,0,-6); hud_min=(2.0 if 'deep' in OS.get_cmdline_user_args() else 22.0)*60.0; env_t=0.0; player.position=Vector3(0,0,-8)
		if frames==20 and ('rain' in OS.get_cmdline_user_args() or 'mist' in OS.get_cmdline_user_args()): scene_layer.visible=false; mode='play'; player.position=Vector3(0,0,-6); env_t=0.0
		if frames==20 and 'newday' in OS.get_cmdline_user_args(): scene_layer.visible=false; mode='play'; player.position=Vector3(0,0,-6); env_t=0.0
		if frames==40 and 'newday' in OS.get_cmdline_user_args(): hud_min=1440.0*2+480.0; env_t=0.0
		if frames==20 and 'top' in OS.get_cmdline_user_args(): scene_layer.visible=false; mode='play'; ui.visible=false; player.visible=false; get_tree().root.set_meta('x',true)
		if frames>=20 and frames<60 and 'top' in OS.get_cmdline_user_args(): cam.fov=62; cam.position=Vector3(14,46,26); cam.look_at(Vector3(0,2,-34))
		if frames==20 and 'facade' in OS.get_cmdline_user_args(): scene_layer.visible=false; mode='play'; player.visible=false; get_tree().root.set_meta('x',true); player.position=Vector3(0,0,-14)
		if frames>=20 and frames<60 and 'facade' in OS.get_cmdline_user_args():
			scene_layer.visible=false; ui.visible=false; phone_btn.visible=false; cam.fov=46; cam.position=Vector3(-0.5,2.0,-6.0); cam.look_at(Vector3(-10.5,4.6,-15.0))
		if frames==20 and 'yaw' in OS.get_cmdline_user_args(): scene_layer.visible=false; mode='play'; phone_btn.visible=true; player.position=Vector3(0,0,-20); cam_yaw=1.1; cam_pitch=0.12
		if frames==20 and 'street' in OS.get_cmdline_user_args(): scene_layer.visible=false; mode='play'; phone_btn.visible=true; player.position=Vector3(0,0,-20)
		if frames==20 and 'park' in OS.get_cmdline_user_args(): scene_layer.visible=false; mode='play'; phone_btn.visible=true; player.position=Vector3(34.5,0,-4.5)
		if frames==20 and 'world' in OS.get_cmdline_user_args(): scene_layer.visible=false; mode='play'; phone_btn.visible=true; player.position=Vector3(0,0,-30)
		if frames==5 and 'dusk' in OS.get_cmdline_user_args(): hud_min=17.5*60+(14*1440.0 if not "winter" in OS.get_cmdline_user_args() else 22*1440.0); env_t=0.0
		if frames==59: print('STAT nodes=',get_tree().get_node_count(),' draws=',RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),' prims=',RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
		if 'perf' in OS.get_cmdline_user_args():
			var pn2:=Time.get_ticks_usec()
			if frames>40 and frames<=160 and perf_last>0:
				var pdt:=float(pn2-perf_last)/1000.0
				perf_sum+=pdt; perf_n+=1; perf_worst=maxf(perf_worst,pdt)
			perf_last=pn2
			if frames==160:
				print("PERF avg_ms=",snapped(perf_sum/maxf(1.0,float(perf_n)),0.01)," fps=",snapped(1000.0*float(perf_n)/maxf(1.0,perf_sum),0.1)," worst_ms=",snapped(perf_worst,0.01)," level=",gfx_level," scale=",get_viewport().scaling_3d_scale," msaa=",get_viewport().msaa_3d)
				get_tree().quit()
		if frames==(120 if 'doorexit' in OS.get_cmdline_user_args() else 60) and not ('perf' in OS.get_cmdline_user_args()):
			get_viewport().get_texture().get_image().save_png("/tmp/shot1.png"); get_tree().quit()

var energy:=5
var last_dday:=-1
var rain_p:AudioStreamPlayer=null
var rain_on:=false
var rain:CPUParticles3D=null
var stars:MeshInstance3D=null
var bench_cd:=0.0
var bench_t:=0.0
var perf_last:=0
var perf_sum:=0.0
var perf_n:=0
var perf_worst:=0.0
var bench_lb:Label3D=null
var sun:DirectionalLight3D
var psm:PanoramaSkyMaterial
var sky_kind:=""
var sky_tex:={}
func set_sky(kind:String):
	# 2K painted panoramas from the Blender sky batch, swapped by time of day
	if kind==sky_kind: return
	if not sky_tex.has(kind):
		var p:String="res://art/sky/sky_2k_"+kind+".jpg"
		if not ResourceLoader.exists(p): return
		sky_tex[kind]=load(p)
	if psm==null: return
	psm.panorama=sky_tex[kind]; sky_kind=kind
var env_t:=0.0
var season_i:=-1
var env:Environment
var bnd:=Rect2(-10.6,-120,21.2,126)
var in_room:=''
var room_pts:=[]
var room_org:={}
var street_ret:=Vector3.ZERO
var street_npcs:=[]
var exit_btn:Button
var hearts:Control
var city_map:TextureRect; var city_dot:Control; var phone_layer:Control; var map_layer:Control; var msg_layer:Control; var phone_btn:Control; var badge:Label
var msgs:=[]
var read_ids:={}
var travel_note:Label
# Hotaru PC desktop (icons/pc + ui/pc_window kits): opened from the home bedroom. The apps inside are placeholders for now.
var pc_layer:Control
var pc_btn:Button
var pc_win:Control
var pc_win_title:Label
var pc_clock:Label
const PC_APPS:=[["messages","الرسائل"],["map","الخريطة"],["camera","الكاميرا"],["music","الموسيقى"],["shop","المتجر"],["stats","الإحصائيات"],["tasks","المهام"],["weather","الطقس"],["calendar","التقويم"],["bank","البنك"],["inventory","المخزون"],["wardrobe","الدولاب"],["skills","المهارات"],["relationships","العلاقات"],["settings","الإعدادات"]]
func pcx(path:String)->Texture2D:
	if ResourceLoader.exists("res://"+path): return load("res://"+path) as Texture2D
	return null
func pc_tr(par:Control,tex:String,pos:Vector2,sz:Vector2)->TextureRect:
	var t:=TextureRect.new(); t.texture=pcx(tex); t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode=TextureRect.STRETCH_SCALE; t.position=pos; t.size=sz; t.mouse_filter=Control.MOUSE_FILTER_IGNORE; par.add_child(t); return t
func pc_np(par:Control,tex:String,pos:Vector2,sz:Vector2,m:Array)->NinePatchRect:
	var n:=NinePatchRect.new(); n.texture=pcx(tex); n.position=pos; n.size=sz; n.patch_margin_left=m[0]; n.patch_margin_top=m[1]; n.patch_margin_right=m[2]; n.patch_margin_bottom=m[3]; n.mouse_filter=Control.MOUSE_FILTER_IGNORE; par.add_child(n); return n
func pc_tbtn(par:Control,base:String,pos:Vector2,sz:Vector2,cb:Callable)->TextureButton:
	var b:=TextureButton.new(); b.texture_normal=pcx(base+"_normal.png"); b.texture_hover=pcx(base+"_hover.png"); b.texture_pressed=pcx(base+"_pressed.png"); b.ignore_texture_size=true; b.stretch_mode=TextureButton.STRETCH_SCALE
	b.position=pos; b.size=sz; b.pressed.connect(cb); par.add_child(b); return b
func pc_build():
	var vs:=get_viewport().get_visible_rect().size
	pc_layer=Control.new(); pc_layer.size=vs; pc_layer.visible=false; ui.add_child(pc_layer)
	var wp:=TextureRect.new(); var g:=Gradient.new(); g.colors=PackedColorArray([Color(0.16,0.18,0.42),Color(0.52,0.32,0.62),Color(0.95,0.6,0.7)]); g.offsets=PackedFloat32Array([0.0,0.6,1.0])
	var gt:=GradientTexture2D.new(); gt.gradient=g; gt.fill_from=Vector2(0.5,0); gt.fill_to=Vector2(0.5,1); gt.width=64; gt.height=64
	wp.texture=gt; wp.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; wp.stretch_mode=TextureRect.STRETCH_SCALE; wp.size=vs; pc_layer.add_child(wp)
	var i:=0
	for a in PC_APPS:
		var col:=i%4; var row:=int(i/4); i+=1
		var bx:=vs.x-130.0-col*136.0; var by:=24.0+row*128.0
		var b:=TextureButton.new(); b.texture_normal=pcx("icons/pc/pc_ic_"+a[0]+".png"); b.ignore_texture_size=true; b.stretch_mode=TextureButton.STRETCH_SCALE; b.position=Vector2(bx,by); b.size=Vector2(72,72)
		var an:String=a[1]; b.pressed.connect(func(): pc_open_win(an)); pc_layer.add_child(b)
		var l:=lbl(a[1],20,Vector2(bx-24,by+72),Color(1,1,1)); l.size=Vector2(120,28); l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; l.add_theme_constant_override("outline_size",5); pc_layer.add_child(l)
	var tb:=pc_np(pc_layer,"ui/pc_window/toolbar.png",Vector2(0,vs.y-52),Vector2(vs.x,52),[16,16,16,16])
	pc_tr(pc_layer,"icons/pc/pc_start.png",Vector2(10,vs.y-46),Vector2(40,40))
	var pw:=TextureButton.new(); pw.texture_normal=pcx("icons/pc/pc_power.png"); pw.ignore_texture_size=true; pw.stretch_mode=TextureButton.STRETCH_SCALE; pw.position=Vector2(60,vs.y-46); pw.size=Vector2(40,40); pw.pressed.connect(pc_close); pc_layer.add_child(pw)
	pc_tr(pc_layer,"icons/pc/pc_st_wifi.png",Vector2(vs.x-190,vs.y-42),Vector2(32,32)); pc_tr(pc_layer,"icons/pc/pc_st_battery.png",Vector2(vs.x-150,vs.y-42),Vector2(32,32))
	pc_clock=lbl("08:00",24,Vector2(vs.x-100,vs.y-46),Color(1,1,1)); pc_layer.add_child(pc_clock)
	pc_win=Control.new(); pc_win.visible=false; pc_layer.add_child(pc_win)
	var wx:=(vs.x-720.0)/2.0-120.0; var wy:=60.0
	pc_np(pc_win,"ui/pc_window/window_frame.png",Vector2(wx,wy),Vector2(720,480),[36,76,36,52])
	pc_win_title=lbl("",24,Vector2(wx+120,wy+30),Color(1,1,1)); pc_win_title.size=Vector2(480,36); pc_win_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; pc_win.add_child(pc_win_title)
	pc_tbtn(pc_win,"ui/pc_window/btn_close",Vector2(wx+720-36-44,wy+26),Vector2(40,40),func(): pc_win.visible=false)
	pc_np(pc_win,"ui/pc_window/content_area.png",Vector2(wx+36,wy+76),Vector2(648,352),[16,16,16,16])
	var msg:=lbl("التطبيق ده لسه تحت التجهيز على الكمبيوتر",26,Vector2(wx+60,wy+220),Color(0.2,0.15,0.35)); msg.size=Vector2(600,40); msg.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; msg.add_theme_constant_override("outline_size",0); pc_win.add_child(msg)
	pc_btn=Button.new(); pc_btn.text="الكمبيوتر"; pc_btn.size=Vector2(200,56); pc_btn.position=Vector2(30,vs.y-156); pc_btn.visible=false
	pc_btn.add_theme_font_override("font",ar); pc_btn.add_theme_font_size_override("font_size",26)
	pc_btn.pressed.connect(func(): if mode=='play' and in_room=='home': pc_open()); ui.add_child(pc_btn)
func pc_open():
	if pc_layer==null: return
	mode='phone'; pc_layer.visible=true; pc_win.visible=false
	pc_clock.text="%02d:%02d"%[int(hud_min/60.0)%24,int(hud_min)%60]
func pc_open_win(nm:String):
	pc_win_title.text=nm; pc_win.visible=true
func pc_close():
	pc_layer.visible=false; mode='play'
# Hotaru phone UI kit (ui/phone/*.png). Every use is guarded, so a build without the PNGs keeps the old flat look.
var phk_cache:={}
func phk(name:String)->Texture2D:
	if phk_cache.has(name): return phk_cache[name]
	var path:="res://ui/phone/%s.png"%name
	var t:Texture2D=null
	if ResourceLoader.exists(path): t=load(path) as Texture2D
	phk_cache[name]=t
	return t
func phk_style(name:String,mx:=22,my:=22)->StyleBoxTexture:
	var t:=phk(name)
	if t==null: return null
	var sb:=StyleBoxTexture.new(); sb.texture=t
	sb.texture_margin_left=mx; sb.texture_margin_right=mx; sb.texture_margin_top=my; sb.texture_margin_bottom=my
	sb.content_margin_left=8; sb.content_margin_right=8; sb.content_margin_top=2; sb.content_margin_bottom=5
	return sb
func phk_button(b:Button,base:String,dark_text:=false)->bool:
	var n:=phk_style(base+"_normal",22,16)
	if n==null: return false
	b.add_theme_stylebox_override("normal",n); b.add_theme_stylebox_override("hover",n)
	var pr:=phk_style(base+"_pressed",22,16)
	b.add_theme_stylebox_override("pressed",pr if pr!=null else n)
	var di:=phk_style(base+"_disabled",22,16)
	if di!=null: b.add_theme_stylebox_override("disabled",di)
	b.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	var fc:=Color(0.1,0.08,0.18) if dark_text else Color(1,1,1)
	for st in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]: b.add_theme_color_override(st,fc)
	if not dark_text:
		b.add_theme_color_override("font_outline_color",Color(0.08,0.07,0.16,0.85)); b.add_theme_constant_override("outline_size",4)
	return true
const APP_TILE:={"msg":"messages","map":"map","cam":"camera","ai":"ai","box":"inventory","bag":"shop","bars":"stats","heart":"relationships","shirt":"wardrobe","check":"tasks","gear":"settings"}
const APP_BAR:={0:"map",1:"inventory",2:"shop",3:"stats",4:"settings",5:"relationships",6:"wardrobe",7:"tasks",8:"messages",9:"camera",10:"ai"}
var ph_tile_btns:Array=[]
var ph_clock_card:TextureRect
func build_phone():
	var vs:=get_viewport().get_visible_rect().size
	# mood + energy row: one face that changes with how the day is going, plus the energy bar
	hearts=Control.new(); hearts.position=Vector2(24,96); hearts.size=Vector2(190,54); hearts.mouse_filter=Control.MOUSE_FILTER_IGNORE; ui.add_child(hearts)
	hearts.draw.connect(func():
		var panel:=StyleBoxFlat.new(); panel.bg_color=Color(0.1,0.09,0.18,0.55); panel.set_corner_radius_all(18); panel.set_border_width_all(2); panel.border_color=Color(1,1,1,0.22)
		hearts.draw_style_box(panel,Rect2(0,0,190,54))
		var st:=mood_state()
		var fc:Color=[Color(0.74,0.8,0.96),Color(1,0.86,0.45),Color(1,0.72,0.84)][st]
		var c:=Vector2(30,27)
		hearts.draw_circle(c,15,fc)
		hearts.draw_circle(c+Vector2(-5,-3),2.2,Color(0.18,0.12,0.2)); hearts.draw_circle(c+Vector2(5,-3),2.2,Color(0.18,0.12,0.2))
		if st==2: hearts.draw_arc(c+Vector2(0,2),5.0,0.4,PI-0.4,12,Color(0.18,0.12,0.2),2.0)
		elif st==1: hearts.draw_line(c+Vector2(-5,5),c+Vector2(5,5),Color(0.18,0.12,0.2),2.0)
		else: hearts.draw_arc(c+Vector2(0,8),5.0,PI+0.4,TAU-0.4,12,Color(0.18,0.12,0.2),2.0)
		var track:=StyleBoxFlat.new(); track.bg_color=Color(0.26,0.26,0.36,0.85); track.set_corner_radius_all(7)
		hearts.draw_style_box(track,Rect2(54,17,122,20))
		var ef:float=clampf(float(energy)/5.0,0.0,1.0)
		if ef>0.0:
			var fill:=StyleBoxFlat.new(); fill.bg_color=(Color(0.55,0.86,1.0) if ef>0.6 else (Color(1,0.8,0.42) if ef>0.35 else Color(1,0.46,0.46))); fill.set_corner_radius_all(7)
			hearts.draw_style_box(fill,Rect2(54,17,maxf(12.0,122.0*ef),20)))
	hearts.queue_redraw()
	exit_btn=Button.new(); exit_btn.text="خروج للشارع"; exit_btn.size=Vector2(200,56); exit_btn.position=Vector2(vs.x*0.5-100.0,14); exit_btn.visible=false
	exit_btn.add_theme_font_override("font",ar); exit_btn.add_theme_font_size_override("font_size",26); exit_btn.pressed.connect(func(): if mode=='play': exit_room()); ui.add_child(exit_btn)
	phone_btn=Control.new(); phone_btn.position=Vector2(vs.x-150,vs.y-150); ui.add_child(phone_btn)
	fp_btn=Button.new(); fp_btn.size=Vector2(150,46); fp_btn.position=Vector2(vs.x-165,vs.y-208); fp_btn.add_theme_font_override("font",ar); fp_btn.add_theme_font_size_override("font_size",19); fp_btn.visible=false
	var fpsb:=StyleBoxFlat.new(); fpsb.bg_color=Color(0.12,0.1,0.25,0.8); fpsb.set_corner_radius_all(14); fpsb.set_border_width_all(2); fpsb.border_color=Color(1,0.85,0.9,0.8)
	for st in ["normal","hover","pressed"]: fp_btn.add_theme_stylebox_override(st,fpsb)
	for st in ["font_color","font_hover_color","font_pressed_color"]: fp_btn.add_theme_color_override(st,Color(1,1,1))
	fp_btn.pressed.connect(func(): set_view(not cam_fp)); ui.add_child(fp_btn)
	fp_btn.text=("منظور: أول" if cam_fp else "منظور: ثالث")   # was empty until the first toggle
	phone_btn.draw.connect(func():
		var body:=StyleBoxFlat.new(); body.bg_color=Color(0.12,0.12,0.2); body.set_corner_radius_all(15); body.set_border_width_all(3); body.border_color=Color(0.05,0.05,0.1)
		phone_btn.draw_style_box(body,Rect2(26,4,68,112))
		var scr:=StyleBoxFlat.new(); scr.bg_color=Color(0.62,0.88,1.0); scr.set_corner_radius_all(8)
		phone_btn.draw_style_box(scr,Rect2(31,19,58,80))
		phone_btn.draw_circle(Vector2(60,12),2.4,Color(0.4,0.4,0.5))
		phone_btn.draw_line(Vector2(50,106),Vector2(70,106),Color(0.78,0.78,0.88),2.5))
	phone_btn.queue_redraw()
	badge=lbl("1",26,Vector2(vs.x-84,vs.y-156),Color(1,1,1)); ui.add_child(badge)
	# phone
	phone_layer=Control.new(); phone_layer.size=vs; phone_layer.visible=false; ui.add_child(phone_layer)
	var dim:=ColorRect.new(); dim.color=Color(0,0,0,0.55); dim.size=vs; phone_layer.add_child(dim)
	var body:=Panel.new(); body.size=Vector2(340,vs.y-30); body.position=Vector2(vs.x/2-170,15); body.name="body"
	var sb:=StyleBoxFlat.new(); sb.bg_color=Color(0.14,0.15,0.3); sb.set_corner_radius_all(36); sb.set_border_width_all(6); sb.border_color=Color(0.05,0.05,0.1); body.add_theme_stylebox_override("panel",sb); phone_layer.add_child(body)
	if phk("phone_body")!=null: body.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	var sc:=ColorRect.new(); sc.color=Color(0.75,0.88,1); sc.size=body.size-Vector2(30,60); sc.position=body.position+Vector2(15,30); phone_layer.add_child(sc)
	# wallpaper and status bar (theme and wallpaper are applied by phone_apply_theme)
	ph_wp_rect=TextureRect.new(); ph_wp_rect.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; ph_wp_rect.stretch_mode=TextureRect.STRETCH_SCALE; ph_wp_rect.size=sc.size; ph_wp_rect.position=sc.position; phone_layer.add_child(ph_wp_rect)
	ph_tint=ColorRect.new(); ph_tint.size=sc.size; ph_tint.position=sc.position; ph_tint.mouse_filter=Control.MOUSE_FILTER_IGNORE; phone_layer.add_child(ph_tint)
	ph_petals=[]
	for pi in range(9):
		var pet:=ColorRect.new(); pet.color=Color(1,0.85,0.92,0.55); pet.size=Vector2(9,6); pet.position=sc.position+Vector2(20+pi*34.0,40+((pi*53)%90)); pet.rotation=0.5+pi*0.4; phone_layer.add_child(pet); ph_petals.append(pet)
	ph_sbar=ColorRect.new(); ph_sbar.size=Vector2(sc.size.x,30); ph_sbar.position=sc.position; phone_layer.add_child(ph_sbar)
	if phk("home_clock_card")!=null:
		ph_clock_card=TextureRect.new(); ph_clock_card.texture=phk("home_clock_card"); ph_clock_card.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; ph_clock_card.stretch_mode=TextureRect.STRETCH_SCALE
		ph_clock_card.size=Vector2(260,116); ph_clock_card.position=sc.position+Vector2(25,38); ph_clock_card.mouse_filter=Control.MOUSE_FILTER_IGNORE; phone_layer.add_child(ph_clock_card)
	phone_time=lbl("٨:٠٠",20,sc.position+Vector2(14,0),Color(1,1,1)); phone_layer.add_child(phone_time); ph_lbls.append(phone_time)
	var sx:=sc.position.x+sc.size.x-10.0
	ph_st_icons=[]
	for nm in ["st_battery","st_wifi","st_signal"]:
		var stx:=icon_tex(nm)
		if stx==null: continue
		var sr:=TextureRect.new(); sr.texture=stx; sr.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; sr.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED; sr.size=Vector2(20,20); sx-=26.0; sr.position=Vector2(sx,sc.position.y+4); phone_layer.add_child(sr); ph_st_icons.append(sr)
	phone_big=lbl("08:00",48,sc.position+Vector2(sc.size.x*0.5-66,44),Color(1,1,1)); phone_layer.add_child(phone_big); ph_lbls.append(phone_big)
	var ptag:=lbl("طوكيو · ربيع",16,sc.position+Vector2(sc.size.x*0.5-62,112),Color(1,1,1,0.9)); phone_layer.add_child(ptag); ph_lbls.append(ptag)
	var apps=[["الرسائل",Color(0.35,0.8,0.55),8,"msg"],["الخريطة",Color(1,0.75,0.35),0,"map"],["الكاميرا",Color(0.4,0.4,0.5),9,"cam"],["الذكاء",Color(0.6,0.45,0.95),10,"ai"],
		["المخزون",Color(0.45,0.7,1),1,"box"],["المتجر",Color(1,0.5,0.65),2,"bag"],["الإحصائيات",Color(0.3,0.8,0.7),3,"bars"],["العلاقات",Color(1,0.45,0.6),5,"heart"],
		["الدولاب",Color(0.9,0.7,0.35),6,"shirt"],["المهام",Color(0.55,0.8,0.35),7,"check"],["الإعدادات",Color(0.6,0.6,0.75),4,"gear"]]
	var ai:=0
	for a in apps:
		var cx:=sc.position.x+13.0+(ai%4)*76.0; var cy:=sc.position.y+172.0+int(ai/4)*100.0; ai+=1
		var ic:=Button.new(); ic.size=Vector2(56,56); ic.position=Vector2(cx,cy)
		var sbb:=StyleBoxFlat.new(); sbb.bg_color=a[1]; sbb.set_corner_radius_all(22); sbb.set_border_width_all(2); sbb.border_color=Color(1,1,1,0.55); sbb.shadow_size=7; sbb.shadow_color=Color(0,0,0,0.3); sbb.shadow_offset=Vector2(0,3); ph_tiles.append([sbb,a[1]])
		for st in ["normal","hover","pressed"]: ic.add_theme_stylebox_override(st,sbb)
		var kk:int=a[2]; ic.pressed.connect(func(): open_app(kk)); phone_layer.add_child(ic)
		var kind:String=a[3]
		var tst:=phk_style("app_tile_"+String(APP_TILE.get(kind,"blank")),0,0)
		if tst!=null:
			for st in ["normal","hover","pressed"]: ic.add_theme_stylebox_override(st,tst)
			ic.add_theme_stylebox_override("focus",StyleBoxEmpty.new()); ph_tile_btns.append(ic)
		else:
			var g:Control=Control.new(); g.size=Vector2(72,72); g.mouse_filter=Control.MOUSE_FILTER_IGNORE; ic.add_child(g)
			g.draw.connect(func(): draw_glyph(g,kind))
			g.queue_redraw()
		var t:=lbl(a[0],14,Vector2(cx-10,cy+64),Color(1,1,1)); t.size=Vector2(76,22); t.clip_text=true; t.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; t.add_theme_constant_override("outline_size",5); phone_layer.add_child(t); ph_lbls.append(t)
	phone_apply_theme()
	if phk("phone_body")!=null:
		var fr:=TextureRect.new(); fr.texture=phk("phone_body"); fr.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; fr.stretch_mode=TextureRect.STRETCH_SCALE; fr.size=body.size; fr.position=body.position; fr.mouse_filter=Control.MOUSE_FILTER_IGNORE
		phone_layer.add_child(fr)
	ph_build_nav(sc.position,sc.size)
	travel_note=lbl("",16,sc.position+Vector2(14,466),Color(0.1,0.1,0.3)); travel_note.size=Vector2(282,40); travel_note.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; travel_note.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT; phone_layer.add_child(travel_note)
	app_cont=SubViewportContainer.new(); app_cont.visible=false; ui.add_child(app_cont)
	app_svp=SubViewport.new(); app_svp.transparent_bg=false; app_svp.handle_input_locally=true; app_cont.add_child(app_svp)
	app_layer=Control.new(); app_svp.add_child(app_layer)
	phone_sc_pos=sc.position; phone_sc_size=sc.size
	app_apply_mode()
	pc_build()
	# map
	map_layer=Control.new(); map_layer.size=vs; map_layer.visible=false; ui.add_child(map_layer)
	var mbg:=ColorRect.new(); mbg.color=Color(0.96,0.93,0.85); mbg.size=vs; map_layer.add_child(mbg)
	var mh:=vs.y-90.0; var mw:=mh*595.0/600.0; var mp:=Vector2(vs.x/2-mw/2,70)
	var mt:=TextureRect.new(); mt.texture=img_tex("res://art/map.jpg"); mt.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; mt.size=Vector2(mw,mh); mt.position=mp; map_layer.add_child(mt)
	map_layer.add_child(lbl("خريطة طوكيو",40,Vector2(vs.x/2-150,8),Color(0.9,0.3,0.4)))
	var places=[["المدرسة","school",Vector2(160,70)],["البيت","home",Vector2(340,85)],["الكافيه","cafe",Vector2(180,315)],["السوبر ماركت","store",Vector2(500,380)],["الحديقة","park",Vector2(260,400)],["كونبيني","konbini",Vector2(330,290)],["المكتبة","library",Vector2(470,230)],["البوتيك","boutique",Vector2(105,235)]]
	for p in places:
		var b:=Button.new(); b.text=p[0]; b.size=Vector2(150,50); b.position=mp+p[2]*(mh/600.0)-Vector2(75,25)
		b.add_theme_font_override("font",ar); b.add_theme_font_size_override("font_size",24)
		var sbm:=StyleBoxFlat.new(); sbm.bg_color=Color(1,0.93,0.6,0.95); sbm.set_corner_radius_all(14); sbm.set_border_width_all(3); sbm.border_color=Color(0.35,0.2,0.3)
		for st in ["normal","hover","pressed"]: b.add_theme_stylebox_override(st,sbm)
		for st in ["font_color","font_hover_color","font_pressed_color"]: b.add_theme_color_override(st,Color(0.15,0.08,0.2))
		var pik:=icon_tex(ICON_FOR[p[1]]) if ICON_FOR.has(p[1]) else null
		if pik!=null:
			b.icon=pik; b.expand_icon=true; b.add_theme_constant_override("icon_max_width",30)
			for st in ["icon_normal_color","icon_hover_color","icon_pressed_color"]: b.add_theme_color_override(st,Color(0.35,0.2,0.3))
		var key:String=p[1]; b.pressed.connect(func(): travel(key)); map_layer.add_child(b)
	# city grid minimap
	var cm:=TextureRect.new(); cm.texture=img_tex("res://art/citymap.png"); cm.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	var cw:=vs.x-40.0; var ch:=cw*0.6
	cm.size=Vector2(cw,ch); cm.position=Vector2(20,(vs.y-ch)/2+20); cm.visible=false; map_layer.add_child(cm); city_map=cm
	var dot:=Control.new(); dot.size=cm.size; dot.mouse_filter=Control.MOUSE_FILTER_IGNORE; cm.add_child(dot); city_dot=dot
	dot.draw.connect(func():
		var px:=(player.position.x+116.0)/232.0*dot.size.x
		var pz:=(8.0-player.position.z)/232.0/0.99*dot.size.x
		dot.draw_circle(Vector2(px,pz),dot.size.x*0.012+3,Color(1,1,1)); dot.draw_circle(Vector2(px,pz),dot.size.x*0.009,Color(1,0.2,0.35)))
	var names=[["شارع الساكورا",0.0,-60.0],["شارع الأمل",-70.0,-60.0],["شارع النور",70.0,-60.0]]
	for nm in names:
		var l:=lbl(nm[0],22,Vector2((nm[1]+116.0)/232.0*cw-70,ch*0.015),Color(0.25,0.1,0.3)); l.size=Vector2(140,30); l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; cm.add_child(l)
	var tg:=Button.new(); tg.text="مدينتي"; tg.size=Vector2(170,52); tg.position=Vector2(vs.x-200,10); tg.add_theme_font_override("font",ar); tg.add_theme_font_size_override("font_size",26)
	tg.pressed.connect(func(): city_map.visible=not city_map.visible; tg.text=("الأماكن" if city_map.visible else "مدينتي")); map_layer.add_child(tg)
	var back:=Button.new(); back.text="رجوع"; back.size=Vector2(140,52); back.position=Vector2(30,10); back.add_theme_font_override("font",ar); back.add_theme_font_size_override("font_size",26)
	back.pressed.connect(func(): map_layer.visible=false; phone_layer.visible=true; mode='phone'); map_layer.add_child(back)
	var wb:=Button.new(); wb.text="العالم"; wb.size=Vector2(170,52); wb.position=Vector2(190,10); wb.add_theme_font_override("font",ar); wb.add_theme_font_size_override("font_size",26)
	wb.pressed.connect(func(): world_refresh(); world_layer.visible=true); map_layer.add_child(wb)
	build_worldmap(vs)
	# messages
	msg_layer=Control.new(); msg_layer.size=vs; msg_layer.visible=false; ui.add_child(msg_layer)
	var gbg:=ColorRect.new(); gbg.color=Color(0.85,0.95,0.9); gbg.size=vs; msg_layer.add_child(gbg)
	msg_layer.add_child(lbl("الرسائل",40,Vector2(vs.x/2-60,10),Color(0.1,0.3,0.25)))
	var back2:=Button.new(); back2.text="رجوع"; back2.size=Vector2(140,52); back2.position=Vector2(30,10); back2.add_theme_font_override("font",ar); back2.add_theme_font_size_override("font_size",26)
	back2.pressed.connect(func(): msg_layer.visible=false; phone_layer.visible=true; mode='phone'); msg_layer.add_child(back2)
	msgs=[
	{"id":"m1","from":"كايتو","text":"تيجي الكافيه بعد المدرسة؟ أنا حاجز لنا الترابيزة اللي جنب الشباك","after":0,"face":"youssef_smile","bg":"in_cafe","lines":[["كايتو","أخيراً جيت! اطلب أي حاجة، النهاردة عليّ.","youssef_joy",[["أطلب قهوة وأقعد معاه","العلاقات",8,-1],["أسأله لو في شغل هنا","الفلوس",5,-1]]]]},
	{"id":"m2","from":"أياني","text":"تنبيه مذاكرة: الامتحان بعد أسبوع. مش هسيبك تسبقني.","after":720,"face":"rana_think","bg":"school_hall","lines":[["أياني","فاكر الامتحان؟ أنا بذاكر من ٣ أيام.","rana_think",[["أذاكر معاها","الدراسة",10,-1],["أنا هتصرف","الصحة",3,0]]]]},
	{"id":"m3","from":"مومو","text":"مياو! القطة مومو واقفة قدام البيت وعايزة أكل","after":1500,"face":"youssef_joy","bg":"in_room","lines":[["أنا","مومو جت تسلم عليا. هديها شوية لبن.","%s","[]"]]},
	{"id":"m4","from":"أياني","text":"مهرجان المدرسة الأسبوع الجاي! محتاجة حد يساعدني في الزينة","after":4320,"face":"rana_smile","bg":"school_hall","lines":[["أياني","المهرجان بعد أسبوع، وأنا مسؤولة عن الزينة. مش هقدر أعملها لوحدي.","rana_calm"],["أياني","ممكن تساعدني؟ مش تفتكر إني محتاجاك، بس الشغل كتير.","rana_smile",[["أساعدها في الزينة","العلاقات",10],["أراجع للامتحان","الدراسة",8]]]]},
	{"id":"m5","from":"كايتو","text":"الصيف جه! تعالى نروح نلعب كورة في الحديقة","after":10080,"face":"youssef_joy","bg":"ex_hill","lines":[["كايتو","الصيف بدأ يا باشا! الجو حر بس الحديقة حلوة.","youssef_laugh"],["كايتو","هات مية وتعالى نلعب شوية.","youssef_joy",[["أروح ألعب","الصحة",10],["أقعد في الكافيه","العلاقات",6]]]]},
	{"id":"m6","from":"هدى","text":"وصل كتب جديدة في مكتبة النور. تعالى شوفهم","after":14400,"face":"rana_calm","bg":"in_room","lines":[["هدى","وصلتني كتب جديدة النهاردة، بتاعة حكايات وقصص.","rana_calm"],["هدى","لو جيت المكتبة هسيبلك تقرا الأول.","rana_smile",[["أروح أقرا","الدراسة",8],["بعدين","المجتمع",2]]]]},
	{"id":"m7","from":"مومو","text":"مياو مياو! مومو ضاعت في الخريف وسط الورق!","after":18000,"face":"youssef_joy","bg":"in_room","lines":[["أنا","مومو مش في مكانها. دورت عليها في الورق الأحمر والبرتقالي.","%s"],["أنا","لقيتها نايمة تحت الشجرة! 🐱","%s",[["أحملها وأرجعها","الصحة",6],["أصورها","المجتمع",5]]]]},
	{"id":"m8","from":"أياني","text":"أول تلج النهاردة! تعالى المدرسة نعمل رجل تلج","after":30240,"face":"rana_smile","bg":"school_front","lines":[["أياني","التلج نزل! أول مرة أشوفه بالشكل ده في طوكيو.","rana_smile"],["أياني","تعالى نعمل رجل تلج قدام المدرسة، من غير ما حد يشوفنا 😄","rana_smile",[["أروح معاها","العلاقات",10],["أستنى جوا","الصحة",3]]]]}]
	refresh_badge()
func new_msgs()->Array:
	var out:=[]
	for m in msgs:
		if hud_min>=480+m.after and not read_ids.has(m.id): out.append(m)
	return out
func refresh_badge():
	badge.visible=false
var phone_time:Label
var ph_wp:=0
var ph_dark:=false
var ph_wp_rect:TextureRect
var ph_tint:ColorRect
var ph_sbar:ColorRect
var ph_petals:Array=[]
var ph_st_icons:Array=[]
var ph_tiles:Array=[]
var ph_lbls:Array=[]
var wp_cache:={}
const WP_NAMES:=["غروب الساكورا","طوكيو بالليل","صباح هادي","نعناع","لافندر","منتصف الليل"]
func wp_tex(i:int)->Texture2D:
	if wp_cache.has(i): return wp_cache[i]
	var W:=120; var H:=240
	var img:=Image.create(W,H,false,Image.FORMAT_RGBA8)
	var cols:=[]; var offs:=[]
	match i:
		0: cols=[Color(0.42,0.5,0.9),Color(0.78,0.6,0.92),Color(1,0.72,0.8),Color(1,0.86,0.72)]; offs=[0.0,0.38,0.72,1.0]
		1: cols=[Color(0.04,0.04,0.14),Color(0.2,0.1,0.38),Color(0.62,0.2,0.5),Color(0.98,0.5,0.45)]; offs=[0.0,0.45,0.8,1.0]
		2: cols=[Color(0.6,0.82,1),Color(0.85,0.93,1),Color(1,0.95,0.88),Color(1,0.88,0.8)]; offs=[0.0,0.4,0.75,1.0]
		3: cols=[Color(0.55,0.9,0.85),Color(0.7,0.95,0.9),Color(0.9,1,0.95)]; offs=[0.0,0.5,1.0]
		4: cols=[Color(0.7,0.62,0.95),Color(0.88,0.75,0.97),Color(1,0.85,0.92)]; offs=[0.0,0.5,1.0]
		_: cols=[Color(0.02,0.02,0.07),Color(0.07,0.06,0.2),Color(0.2,0.12,0.35)]; offs=[0.0,0.55,1.0]
	for y in range(H):
		var f:=float(y)/float(H-1)
		var k:=0
		while k<offs.size()-2 and f>offs[k+1]: k+=1
		var t:=clampf((f-offs[k])/(offs[k+1]-offs[k]),0.0,1.0)
		var c:Color=cols[k].lerp(cols[k+1],t)
		for x in range(W): img.set_pixel(x,y,c)
	var rng:=RandomNumberGenerator.new(); rng.seed=100+i
	if i==0:
		for y in range(H):
			for x in range(W):
				var d:=Vector2(x-84,y-62).length()
				if d<16.0: img.set_pixel(x,y,img.get_pixel(x,y).lerp(Color(1,0.93,0.95),clampf((16.0-d)/6.0,0.0,0.85)))
	if i==1:
		var x0:=0
		while x0<W:
			var bw:=rng.randi_range(7,15); var bh:=rng.randi_range(int(H*0.12),int(H*0.4))
			for y in range(H-bh,H):
				for x in range(x0,mini(x0+bw,W)):
					var win:=((x-x0)%4==1 and (y%5)==2 and rng.randf()<0.55)
					img.set_pixel(x,y,Color(1,0.85,0.45) if win else Color(0.05,0.04,0.12))
			x0+=bw+rng.randi_range(0,2)
	if i==5 or i==1:
		for n in range(40 if i==5 else 18):
			var sx:=rng.randi_range(0,W-1); var sy:=rng.randi_range(0,int(H*0.55))
			img.set_pixel(sx,sy,Color(1,1,1))
	var tx:=ImageTexture.create_from_image(img)
	wp_cache[i]=tx
	return tx
func ph_fg()->Color:
	return Color(1,1,1) if ph_dark else Color(0.14,0.11,0.3)
func phone_apply_theme():
	if ph_wp_rect==null: return
	ph_wp_rect.texture=wp_tex(ph_wp)
	ph_tint.color=Color(0,0,0,0.38) if ph_dark else Color(1,1,1,0.1)
	ph_sbar.color=Color(0,0,0,0.35) if ph_dark else Color(1,1,1,0.3)
	var fg:=ph_fg()
	if ph_wp==1 or ph_wp==5: fg=Color(1,1,1)
	var ol:=Color(0.05,0.04,0.12,0.8) if fg.r>0.5 else Color(1,1,1,0.85)
	for l in ph_lbls:
		l.add_theme_color_override("font_color",fg); l.add_theme_color_override("font_outline_color",ol); l.add_theme_constant_override("outline_size",5)
	for ic in ph_st_icons: ic.modulate=fg
	for pt in ph_petals: pt.visible=(ph_wp==0)
	for tb in ph_tile_btns: tb.modulate=Color(0.72,0.72,0.8) if ph_dark else Color(1,1,1)
	if ph_clock_card!=null: ph_clock_card.modulate=Color(0.2,0.18,0.32,0.92) if fg.r>0.5 else Color(1,1,1,1)
	for tl in ph_tiles:
		var bgc:Color=tl[1]
		tl[0].bg_color=bgc.darkened(0.18) if ph_dark else bgc
func phone_prefs_save():
	ALSettings.phone_save(ph_wp,ph_dark)
var phone_big:Label
var app_cont:SubViewportContainer
var app_svp:SubViewport
var app_full:=false
var cur_app:=-1
var phone_sc_pos:=Vector2.ZERO
var phone_sc_size:=Vector2(310,558)
var ai_hist:="البوت: أهلاً! أنا صاحبك في طوكيو. اسألني أي حاجة."
func avs()->Vector2:
	return Vector2(app_svp.size)
# Phone navigation bar inside the screen: back (triangle), apps (square), home/close (circle). Temporary drawn shapes until Hotaru's icons arrive.
var ph_toast:Label
func ph_leave_app():
	app_layer.visible=false; app_cont.visible=false; app_full=false; cur_app=-1; phone_layer.visible=true; mode='phone'
func ph_nav_back():
	sfx('click')
	if cur_app>=0 and app_cont!=null and app_cont.visible: ph_leave_app()
	else: close_phone()
func ph_nav_apps():
	sfx('click')
	if cur_app>=0 and app_cont!=null and app_cont.visible: ph_leave_app()
	else: ph_say("قائمة التطبيقات المفتوحة قريباً")
func ph_say(t:String):
	if ph_toast==null: return
	ph_toast.text=t; ph_toast.modulate.a=1.0
	var tw:=create_tween(); tw.tween_interval(1.4); tw.tween_property(ph_toast,"modulate:a",0.0,0.4)
var ph_nav_bar:TextureRect
func ph_navtex(n:String)->Texture2D:
	var path:="res://ui/phone_nav/%s.png"%n
	if ResourceLoader.exists(path): return load(path) as Texture2D
	return null
func ph_nav_btn(par:Control,x:float,w:float,shape:String,cb:Callable):
	var nm:String={"tri":"nav_back","sq":"nav_recents","circ":"nav_home"}[shape]
	if ph_navtex(nm+"_normal")!=null:
		var tb:=TextureButton.new(); tb.texture_normal=ph_navtex(nm+"_normal"); tb.texture_pressed=ph_navtex(nm+"_pressed"); tb.ignore_texture_size=true; tb.stretch_mode=TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		tb.size=Vector2(48,48); tb.position=Vector2(x+w*0.5-24.0,4); tb.focus_mode=Control.FOCUS_NONE; tb.pressed.connect(cb); par.add_child(tb); return
	var b:=Button.new(); b.flat=true; b.size=Vector2(w,46); b.position=Vector2(x,2); b.focus_mode=Control.FOCUS_NONE
	for st in ["normal","hover","pressed","focus"]: b.add_theme_stylebox_override(st,StyleBoxEmpty.new())
	b.pressed.connect(cb); par.add_child(b)
	var g:=Control.new(); g.size=b.size; g.mouse_filter=Control.MOUSE_FILTER_IGNORE; b.add_child(g)
	g.draw.connect(func():
		var c:=Vector2(w*0.5,23.0); var col:=Color(1,1,1,0.92)
		if shape=="tri": g.draw_colored_polygon(PackedVector2Array([c+Vector2(8,-10),c+Vector2(8,10),c+Vector2(-9,0)]),col)
		elif shape=="sq": g.draw_rect(Rect2(c-Vector2(9,9),Vector2(18,18)),col,false,3.0)
		else: g.draw_arc(c,10.0,0.0,TAU,24,col,3.0))
	g.queue_redraw()
func ph_build_nav(pos:Vector2,sz:Vector2):
	var bar:=Panel.new(); bar.position=pos+Vector2(0,sz.y-56.0); bar.size=Vector2(sz.x,56)
	var st:=StyleBoxFlat.new(); st.bg_color=Color(0.08,0.07,0.16,0.92); st.corner_radius_bottom_left=24; st.corner_radius_bottom_right=24
	bar.add_theme_stylebox_override("panel",st); phone_layer.add_child(bar)
	if ph_navtex("nav_bar_bg_dark")!=null:
		bar.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
		ph_nav_bar=TextureRect.new(); ph_nav_bar.texture=ph_navtex("nav_bar_bg_dark"); ph_nav_bar.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; ph_nav_bar.stretch_mode=TextureRect.STRETCH_SCALE; ph_nav_bar.size=bar.size; ph_nav_bar.mouse_filter=Control.MOUSE_FILTER_IGNORE; bar.add_child(ph_nav_bar)
	var w:=sz.x/3.0
	ph_nav_btn(bar,0.0,w,"tri",ph_nav_back); ph_nav_btn(bar,w,w,"sq",ph_nav_apps); ph_nav_btn(bar,w*2.0,w,"circ",close_phone)
	ph_toast=lbl("",15,pos+Vector2(10,sz.y-90.0),Color(0.1,0.08,0.25)); ph_toast.size=Vector2(sz.x-20.0,26); ph_toast.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; ph_toast.modulate.a=0.0; ph_toast.mouse_filter=Control.MOUSE_FILTER_IGNORE; phone_layer.add_child(ph_toast)
func app_apply_mode():
	var vs:=get_viewport().get_visible_rect().size
	if app_full:
		app_cont.scale=Vector2.ONE; app_cont.position=Vector2.ZERO; app_svp.size=Vector2i(int(vs.x),int(vs.y)); app_cont.size=vs
	else:
		var k:=phone_sc_size.x/540.0; var h:=phone_sc_size.y-30.0-58.0
		app_svp.size=Vector2i(540,int(h/k)); app_cont.scale=Vector2(k,k); app_cont.position=phone_sc_pos+Vector2(0,30); app_cont.size=Vector2(540,h/k)
	app_layer.size=Vector2(app_svp.size)
func app_enter():
	app_apply_mode(); app_layer.visible=true; app_cont.visible=true; phone_layer.visible=not app_full; mode='phone'
func app_toggle():
	app_full=not app_full; sfx('click')
	if cur_app>=0: open_app(cur_app)
const ICON_FOR:={"msg":"ic_messages","map":"ic_map","cam":"ic_camera","ai":"ic_ai","box":"ic_inventory","bag":"ic_shop","bars":"ic_stats","heart":"ic_relationships","shirt":"ic_wardrobe","check":"ic_tasks","gear":"ic_settings","school":"pl_school","home":"pl_home","cafe":"pl_cafe","store":"pl_store","park":"pl_park","konbini":"pl_konbini"}
var icon_cache:={}
func icon_tex(name:String)->Texture2D:
	if icon_cache.has(name): return icon_cache[name]
	var path:="res://art/icons/%s.png"%name
	var t:Texture2D=null
	if ResourceLoader.exists(path): t=load(path) as Texture2D
	icon_cache[name]=t
	return t
func draw_glyph(g:Control,kind:String):
	var itx:=icon_tex(ICON_FOR[kind]) if ICON_FOR.has(kind) else null
	if itx!=null:
		g.draw_texture_rect(itx,Rect2(10,10,56,56),false)
		return
	var w:=Color(1,1,1); var c:=Vector2(38,38)
	match kind:
		"msg":
			g.draw_rect(Rect2(16,20,44,30),w,true); g.draw_colored_polygon(PackedVector2Array([Vector2(24,48),Vector2(24,60),Vector2(36,48)]),w)
		"map":
			g.draw_circle(Vector2(38,32),14,w); g.draw_colored_polygon(PackedVector2Array([Vector2(26,40),Vector2(50,40),Vector2(38,62)]),w); g.draw_circle(Vector2(38,32),6,Color(1,0.75,0.35))
		"cam":
			g.draw_rect(Rect2(14,26,48,32),w,true); g.draw_rect(Rect2(28,20,20,8),w,true); g.draw_circle(Vector2(38,42),11,Color(0.4,0.4,0.5)); g.draw_circle(Vector2(38,42),6,w)
		"ai":
			g.draw_colored_polygon(PackedVector2Array([Vector2(38,12),Vector2(46,30),Vector2(64,38),Vector2(46,46),Vector2(38,64),Vector2(30,46),Vector2(12,38),Vector2(30,30)]),w)
		"box":
			g.draw_rect(Rect2(16,26,44,34),w,true); g.draw_rect(Rect2(34,26,8,34),Color(0.45,0.7,1),true)
		"bag":
			g.draw_rect(Rect2(18,28,40,32),w,true); g.draw_arc(Vector2(38,28),9,PI,TAU,12,w,4.0)
		"bars":
			g.draw_rect(Rect2(16,42,10,18),w,true); g.draw_rect(Rect2(33,30,10,30),w,true); g.draw_rect(Rect2(50,18,10,42),w,true)
		"heart":
			g.draw_circle(Vector2(29,32),11,w); g.draw_circle(Vector2(47,32),11,w); g.draw_colored_polygon(PackedVector2Array([Vector2(19,38),Vector2(57,38),Vector2(38,62)]),w)
		"shirt":
			g.draw_colored_polygon(PackedVector2Array([Vector2(26,16),Vector2(50,16),Vector2(64,30),Vector2(55,38),Vector2(50,33),Vector2(50,60),Vector2(26,60),Vector2(26,33),Vector2(21,38),Vector2(12,30)]),w)
		"check":
			g.draw_polyline(PackedVector2Array([Vector2(18,40),Vector2(32,54),Vector2(58,24)]),w,8.0)
		"gear":
			g.draw_circle(c,20,w); g.draw_circle(c,9,Color(0.6,0.6,0.75))
			for i in range(8): g.draw_circle(c+Vector2(24,0).rotated(i*PI/4.0),5,w)
func open_phone():
	mode='phone'; phone_layer.visible=true; refresh_badge()
	if phone_time: var hm:=int(hud_min)%1440; phone_time.text='%02d:%02d'%[hm/60,hm%60]
	if phone_big: phone_big.text=phone_time.text
	var body:Control=phone_layer.get_node("body"); var y0:=body.position.y
	phone_layer.position.y=700; var tw:=create_tween(); tw.tween_property(phone_layer,"position:y",0.0,0.25)
func close_phone():
	if app_cont!=null: app_cont.visible=false
	if app_layer!=null: app_layer.visible=false
	app_full=false; cur_app=-1
	phone_layer.visible=false; mode='play'; phone_layer.position.y=0
func open_map():
	phone_layer.visible=false; map_layer.visible=true; mode='map'
var ai_log:Label
var ai_edit:LineEdit
func show_camera():
	app_enter(); app_head("الكاميرا",Color(0.18,0.18,0.25))
	var vs:=avs()
	app_layer.add_child(lbl("الكاميرا هتشتغل قريباً: هتصور أماكن طوكيو وتحفظ الصور.",30,Vector2(vs.x/2-300,vs.y/2-30),Color(1,1,0.9)))
func show_ai():
	app_enter(); app_head("البوت",Color(0.32,0.25,0.62))
	var vs:=avs()
	var lg:=Label.new(); lg.add_theme_font_override("font",ar); lg.add_theme_font_size_override("font_size",28); lg.add_theme_color_override("font_color",Color(1,1,1)); lg.position=Vector2(30,110); lg.size=Vector2(vs.x-60,vs.y-250); lg.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; lg.text_direction=Control.TEXT_DIRECTION_RTL; lg.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	lg.text=ai_hist
	app_layer.add_child(lg); ai_log=lg
	var ed:=LineEdit.new(); ed.size=Vector2(vs.x-190,60); ed.position=Vector2(170,vs.y-90); ed.placeholder_text="اكتب رسالتك..."; ed.add_theme_font_override("font",ar); ed.add_theme_font_size_override("font_size",28); ed.text_direction=Control.TEXT_DIRECTION_RTL; app_layer.add_child(ed); ai_edit=ed
	var sb2:=Button.new(); sb2.text="ارسل"; sb2.size=Vector2(120,60); sb2.position=Vector2(30,vs.y-90); sb2.add_theme_font_override("font",ar); sb2.add_theme_font_size_override("font_size",28)
	sb2.pressed.connect(ai_send); ed.text_submitted.connect(func(_t): ai_send()); app_layer.add_child(sb2)
func ar_norm(t:String)->String:
	var r:=t.to_lower()
	for p in ["أ","إ","آ"]: r=r.replace(p,"ا")
	r=r.replace("ى","ي").replace("ة","ه").replace("ؤ","و").replace("ئ","ي")
	for d in ["\u064b","\u064c","\u064d","\u064e","\u064f","\u0650","\u0651","\u0652","؟","?","!","،",".",","]: r=r.replace(d," ")
	return r
const AI_RULES:=[
	[["ازيك","عامل ايه","اخبارك","ايه الاخبار","عامله ايه"],["الحمد لله تمام! وانت عامل ايه النهارده؟","كويس جداً، الجو في طوكيو حلو. وانت؟","تمام يا صاحبي، مبسوط اني بكلمك."]],
	[["اهلا","مرحبا","هاي","السلام","صباح","مساء","هلا","hello","hi"],["اهلاً بيك! نورت طوكيو.","هاي! عامل ايه؟","اهلاً اهلاً! تحب نتكلم في ايه؟"]],
	[["اسمك","انت مين","انتي مين","مين انت","اسمك ايه"],["انا البوت بتاع الموبايل. صاحبك اللي في جيبك دايماً.","انا البوت، بعرف كل حاجة عن اللعبة وطوكيو شوية."]],
	[["طوكيو","اليابان","شيبويا"],["طوكيو مدينة كبيرة اوي. فيها أبراج وكونبيني ومحطات قطر في كل حتة.","شيبويا مشهورة بالمعبر الكبير. مرة تعدي فيه وسط ناس كتير هتحس انك في أنمي.","في طوكيو تقدر تلاقي كل حاجة: رامن، مكتبات، وكافيهات هادية."]],
	[["مدرسه","دراسه","مذاكره","امتحان","فصل"],["المدرسة هنا مهمة. ذاكر كويس وهتبقى الطالب المثالي.","لو تعبت من المذاكرة خد استراحة في الكافيه، بس متتأخرش عن الفصل.","الامتحانات صعبة بس انت قدها."]],
	[["نكته","اضحك","هزار","نكت","ضحكني"],["مرة ساكورا سألت القطة: انتي بتحبي ايه؟ قالت: ميو... طبعاً السمك!","ليه الطالب خد مظلة للمدرسة؟ علشان الدرس كان ممطر بالمعلومات!","قالوا للرامن: ليه انت دايماً سخن؟ قال: علشان بحب اللمة!"]],
	[["ساكورا"],["ساكورا طالبة جديدة في المدرسة، شعرها بني وبتحب الدراسة والكافيهات.","ساكورا بطلة اللعبة. ممكن تتكلم معاها في الشارع."]],
	[["كايتو"],["كايتو ولد رياضي ومرح، بيحب الكافيه وبيعرف يهدي الجو.","كايتو دايماً مبتسم. خليك صاحبه ومتزعلوش."]],
	[["اياني","أياني"],["أياني بنت ذكية بتلبس نضارة وبتحب القراءة. اتكلم معاها في المكتبة.","أياني هادية بس لما تعرفها هتحبها."]],
	[["هاروتو"],["هاروتو ولد لطيف وهادي. دايماً بيساعد اللي حواليه."]],
	[["مومو"],["مومو هي القطة الصغيرة! بتتمشى في الشارع وتحب الأكل."]],
	[["اكل","جعان","اكله","رامن","اونيجيري","قهوه","كيك"],["الأونيجيري في الكونبيني حلو وسعره قليل. القهوة في الكافيه هتديك طاقة.","جعان؟ روح المتجر واشتري أكل صحي، هتحس بطاقة اكتر.","الرامن اللذيذ في طوكيو لازم تجربه."]],
	[["فلوس","مصروف","اشتري","شراء","سعر"],["هتجمع فلوس من المهام اليومية. افتح تطبيق المهام وشوف.","الفلوس بتيجي من المهام، وتقدر تشتري بيها اكل وهدايا."]],
	[["مهمه","مهام","كويست"],["افتح تطبيق المهام في الموبايل. بتتجدد كل يوم.","المهام اليومية بتديك فلوس. اكمل كلها وهتبقى مبسوط."]],
	[["صديق","اصحاب","علاقات","حب","هديه"],["اتكلم مع الشخصيات كل يوم وهتبقى صحابك أقرب. الهدية الصغيرة بتفرق كتير.","العلاقات بتقوى لما تتكلم وتدي هدايا. افتح تطبيق العلاقات وشوف القلوب."]],
	[["طقس","جو","مطر","ثلج","شمس","برد"],["الجو في طوكيو بيتغير. لما تمطر خد مظلتك!","لما التلج ينزل الشارع بيبقى جميل اوي."]],
	[["قطر","محطه","مترو"],["محطة شيبويا على يمين الشارع. القطر لسه مش شغال بس قريب هيبقى في.","القطر هيوصلك لقرى ومدن تانية في الإصدارات الجاية."]],
	[["شكرا","تسلم","متشكر","ميرسي"],["العفو! ده واجبي.","تسلم انت كمان!","في أي وقت."]],
	[["تعبان","زهقان","حزين","مضايق","وحيد"],["معلش، خد نفس عميق وروح الكافيه تشرب حاجة دافية. انا معاك.","لو زهقان، اتمشى في الشارع وكلم صحابك. هتحس بتحسن.","انا هنا لو عايز تتكلم. كل يوم وله حاجة حلوة."]],
	[["مبسوط","فرحان","سعيد"],["حلو اوي! خليك كده.","فرحتك بتفرحني."]],
	[["باي","سلام","مع السلامه","تصبح","نايم"],["مع السلامة! نتقابل قريب.","تصبح على خير! نام كويس علشان بكرة يوم جديد.","باي باي!"]],
	[["لعبه","اللعبه","انمي"],["اللعبة عن يوم جديد في طوكيو. كل يوم فيه حاجة جديدة.","أنا بحب الأنمي زيك. اللعبة معمولة بنفس الجو."]]]
func ai_reply(t:String)->String:
	var n:=ar_norm(t); var best:=-1; var bs:=0
	for i in range(AI_RULES.size()):
		var sc:=0
		for k in AI_RULES[i][0]:
			var kn:=ar_norm(k).strip_edges()
			if kn.contains(" "):
				if n.contains(kn): sc+=2
			else:
				for w in n.split(" ",false):
					if w.begins_with(kn) or (w.length()>2 and w.substr(1).begins_with(kn)): sc+=1; break
		if sc>bs: bs=sc; best=i
	if best<0: return "مش فاهم قصدك، اسألني حاجة تانية."
	var rs:Array=AI_RULES[best][1]; return rs[randi()%rs.size()]
func ai_send():
	var t:=ai_edit.text.strip_edges()
	if t=="": return
	ai_edit.text=""
	var lines:=ai_log.text.split("\n"); lines.append("أنا: "+t); lines.append("البوت: "+ai_reply(t))
	while lines.size()>8: lines.remove_at(0)
	ai_log.text="\n".join(lines); ai_hist=ai_log.text; sfx('blip',1.1)
func open_msgs():
	phone_layer.visible=false; msg_layer.visible=true; mode='phone'
	for c in msg_layer.get_children():
		if c.has_meta("row"): c.queue_free()
	var vs:=get_viewport().get_visible_rect().size; var y:=90.0
	var shown:=[]
	for m in msgs:
		if hud_min>=480+m.after: shown.append(m)
	shown.reverse(); shown=shown.slice(0,5)
	for m in shown:
		var b:=Button.new(); b.set_meta("row",true); b.size=Vector2(vs.x-120,74); b.position=Vector2(60,y); y+=84
		var done=read_ids.has(m.id)
		b.text=m.from+": "+m.text+("" if done else "  ●")
		b.add_theme_font_override("font",ar); b.add_theme_font_size_override("font_size",24); b.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		var sbb:=StyleBoxFlat.new(); sbb.bg_color=Color(1,1,1) if done else Color(1,0.95,0.7); sbb.set_corner_radius_all(18); sbb.set_border_width_all(3); sbb.border_color=Color(0.3,0.5,0.4)
		for st in ["normal","hover","pressed"]: b.add_theme_stylebox_override(st,sbb)
		for st in ["font_color","font_hover_color","font_pressed_color"]: b.add_theme_color_override(st,Color(0.1,0.15,0.2))
		var mm=m; b.pressed.connect(func(): open_msg(mm)); msg_layer.add_child(b)
func open_msg(m):
	read_ids[m.id]=true; msg_layer.visible=false; mode='play'
	var lines=[]
	for l in m.lines:
		var ll=l.duplicate(true)
		if ll[2]=="%s": ll[2]=who_pick
		if typeof(ll[3])==TYPE_STRING: ll[3]=[]
		lines.append(ll)
	scene_done.erase("msg_"+m.id); start_scene("msg_"+m.id,m.bg,lines); refresh_badge()
func travel(key:String):
	if key!='home' and energy<1:
		map_layer.visible=false; phone_layer.visible=true; mode='phone'; travel_note.text="تعبان! روح البيت وخد نوم."; return
	map_layer.visible=false; mode='play'; phone_layer.visible=false; phone_layer.position.y=0
	if key=="park":
		qadd('park')
		hud_min+=20.0; hud_clock.queue_redraw(); energy=mini(5,energy+1); hearts.queue_redraw()
		if in_room!='': exit_room()
		player.position=Vector3(12.5,0,-5.5); player.rotation.y=-PI/2; return
	var rooms={"school":"class","home":"home","cafe":"cafe","store":"store","konbini":"konbini","library":"library","boutique":"boutique"}
	if rooms.has(key):
		hud_min+=30.0; hud_clock.queue_redraw(); enter_room(rooms[key]); return
	var bgs={"school":"school_front","home":"in_room","cafe":"in_cafe","store":"in_store","park":"ex_hill","konbini":"ex_konbini"}
	var lines=[]
	var f=who_pick
	match key:
		"school": lines=[["أنا","وصلت المدرسة. اليوم هيبقى طويل.",f,[["أدخل الفصل وأذاكر","الدراسة",6,-1],["أقعد مع الأصحاب في الساحة","العلاقات",6,-1]]]]
		"home": lines=[["أنا","كفاية النهاردة. أنام وأصحى بكرة بطاقة كاملة.",f,[]]]
		"cafe": lines=[["كايتو","شغل الباريستا ورديات نص ساعة. تحب تشتغل؟","youssef_smile",[["أشتغل ورديّة باريستا (+فلوس)","الفلوس",15,-2],["أشرب قهوة وأرتاح","الصحة",5,0]]]]
		"store": lines=[["البائع","السوبر ماركت شغال ٢٤ ساعة. اتفضل.","youssef_smile",[["أشتري أكل صحي (-٥ فلوس)","الصحة",8,-1],["أتفرج بس","المجتمع",2,0]]]]
		"park": lines=[["أنا","الحديقة هادية وشجرة الساكورا حلوة قوي.",f,[["أقعد وأفكّر","الصحة",6,0],["أقابل ناس","المجتمع",6,-1]]]]
		"konbini": lines=[["البائع","أهلاً! عروض النهاردة على الأونيجيري.","youssef_smile",[["أشتري أونيجيري","الصحة",4,0],["أمشي","المجتمع",1,0]]]]
	var cost=30.0 if key!='home' else 0.0
	scene_done.erase("tr_"+key)
	if key=='home':
		hud_min=(floor(hud_min/1440.0)+1)*1440.0+480.0; energy=5; hearts.queue_redraw()
	else: hud_min+=cost
	start_scene("tr_"+key,bgs[key],lines); refresh_badge(); hud_clock.queue_redraw()

func B(o:Vector3,sz:Vector3,c:Color,p:Vector3):
	box(self,sz,c,o+p+Vector3(0,sz.y/2,0))
func build_room(kind:String):
	var idx:=room_org.size()
	var o:=Vector3(300+idx*40,0,0); room_org[kind]=o
	batching=true
	if kind=='kyoto': build_kyoto(o); flush_batches(); batching=false; return
	if kind=='shinjuku': build_shinjuku(o); flush_batches(); batching=false; return
	if kind=='osaka': build_osaka(o); flush_batches(); batching=false; return
	if kind=='nagasaki': build_nagasaki(o); flush_batches(); batching=false; return
	if kind=='okinawa': build_okinawa(o); flush_batches(); batching=false; return
	if kind=='hiroshima': build_hiroshima(o); flush_batches(); batching=false; return
	if kind=='sendai': build_sendai(o); flush_batches(); batching=false; return
	if newint_ok(kind):
		hglb("res://models/interiors/%s.glb"%NEWINT[kind].g,o); room_walls[kind]=ic_walls(kind,o); win_glass(kind,o); flush_batches(); batching=false; return
	if kind=='homeg': hglb("res://models/interiors/home_ground_floor.glb",o); hglb("res://models/interiors/home_stairs_detail.glb",o); room_walls['homeg']=[Rect2(o.x-2.6,o.z-2.6,0.2,1.65),Rect2(o.x-4.0,o.z-1.0,1.65,0.12)]; flush_batches(); batching=false; return
	if kind=='home' and ResourceLoader.exists("res://models/interiors/home_upper_floor.glb"): build_home_v2(o); flush_batches(); batching=false; return
	var floor_c:=Color(0.72,0.5,0.32); var wall_c:=Color(1,0.93,0.82)
	if kind=='konbini' or kind=='store': floor_c=Color(0.92,0.94,0.98); wall_c=Color(0.85,0.95,1)
	if kind=='boutique': floor_c=Color(0.95,0.85,0.88); wall_c=Color(1,0.9,0.95)
	if kind=='library': floor_c=Color(0.6,0.42,0.3); wall_c=Color(0.95,0.88,0.75)
	if kind=='class': floor_c=Color(0.8,0.65,0.45); wall_c=Color(0.95,0.95,0.88)
	if kind=='home': floor_c=Color(0.85,0.7,0.55); wall_c=Color(1,0.88,0.92)
	B(o,Vector3(10.6,0.2,8.8),floor_c,Vector3(0,-0.2,0))
	B(o,Vector3(10.6,3.4,0.2),wall_c,Vector3(0,0,-4.3))
	B(o,Vector3(0.2,3.4,8.8),wall_c,Vector3(-5.3,0,0)); B(o,Vector3(0.2,3.4,8.8),wall_c,Vector3(5.3,0,0))
	B(o,Vector3(10.6,0.4,0.25),Color(0.55,0.35,0.25),Vector3(0,0,-4.2))
	B(o,Vector3(2.0,0.05,0.6),Color(1,0.85,0.4),Vector3(0,0.02,4.1))
	for x in [-3.3,0.0,3.3]: B(o,Vector3(1.8,1.3,0.06),Color(0.7,0.9,1),Vector3(x,1.2,-4.15))
	match kind:
		'cafe':
			pass
		'class':
			B(o,Vector3(5.5,1.6,0.1),Color(0.15,0.4,0.3),Vector3(0,1.0,-4.1))
		'home': pass
	flush_batches()
	batching=false
	prop_begin()
	match kind:
		'cafe': cafe_props(o)
		'konbini': konbini_props(o,false)
		'store': konbini_props(o,true)
		'home': home_props(o)
		'class': class_props(o)
		'library': library_props(o)
		'boutique': boutique_props(o)
	prop_end()
var pb:={}
var pb_mat:={}
var pb_on:=false
func prop_begin():
	pb.clear(); pb_mat.clear(); pb_on=true
func prop_end():
	pb_on=false
	for k in pb.keys():
		var n:=MeshInstance3D.new(); n.mesh=(pb[k] as SurfaceTool).commit(); n.material_override=pb_mat[k]; add_child(n)
	pb.clear()
func prop(pack:String,nm:String,pos:Vector3,ry:=0.0,sc:=1.0)->Node3D:
	var ps:=load("res://models/%s/%s.glb"%[pack,nm]) as PackedScene
	if ps==null: return null
	var n:=ps.instantiate() as Node3D
	var bb:AABB; var first:=true
	var ms:=n.find_children("*","MeshInstance3D",true,false)
	for m in ms:
		var a:AABB=(m as MeshInstance3D).get_aabb()
		bb=a if first else bb.merge(a); first=false
	var off:=Vector3(-(bb.position.x+bb.size.x/2),-bb.position.y,-(bb.position.z+bb.size.z/2))
	var root:=Transform3D(Basis(Vector3.UP,ry).scaled(Vector3(sc,sc,sc)),pos)*Transform3D(Basis(),off)
	for m in ms:
		var mi:=m as MeshInstance3D
		var t:=Transform3D.IDENTITY; var node:Node=mi
		while node!=n and node!=null:
			t=(node as Node3D).transform*t; node=node.get_parent()
		for sf in range(mi.mesh.get_surface_count()):
			var sm=mi.mesh.surface_get_material(sf)
			var col:Color=Color(1,0.8,0.5)
			if sm is BaseMaterial3D: col=(sm as BaseMaterial3D).albedo_color
			if pack=='mini-market' and col.r>0.96 and col.g>0.96 and col.b>0.96:
				var mc:={'shelf-boxes':Color(0.95,0.78,0.5),'shelf-bags':Color(0.6,0.85,0.92),'shelf-end':Color(0.92,0.6,0.62),'freezers-standing':Color(0.68,0.88,1),'cash-register':Color(0.6,0.62,0.75),'display-bread':Color(0.95,0.75,0.45),'display-fruit':Color(0.7,0.9,0.5),'shopping-basket':Color(1,0.5,0.4),'shopping-cart':Color(0.7,0.72,0.8)}
				col=mc.get(nm,Color(0.9,0.85,0.7))
			if pack=='food':
				var fc:={'cake':Color(1,0.75,0.8),'croissant':Color(0.9,0.6,0.25),'donut-sprinkles':Color(1,0.6,0.75),'cupcake':Color(0.7,0.85,1),'cup-coffee':Color(0.95,0.95,1)}
				col=fc.get(nm,Color(1,0.8,0.5))
			var key:=str(col)
			if not pb.has(key):
				pb[key]=SurfaceTool.new(); pb_mat[key]=mat(col,true,0.02)
			(pb[key] as SurfaceTool).append_from(mi.mesh,sf,root*t)
	n.queue_free(); return null
func konbini_props(o:Vector3,big:bool):
	var M:='mini-market'; var S:=2.5
	var rows:=[-0.6,1.2] if not big else [-1.2,0.4,2.0]
	for z in rows:
		for k in range(3): prop(M,'shelf-boxes' if int(z*10+k)%2==0 else 'shelf-bags',o+Vector3(-3.3+k*2.0,0,z),0.0,S)
		prop(M,'shelf-end',o+Vector3(-4.6,0,z),0.0,S)
	for z in [-2.6,-0.6,1.4]: prop(M,'freezers-standing',o+Vector3(4.5,0,z),-1.57,S)
	prop('furniture','kitchenCabinet',o+Vector3(-3.6,0,-3.3),0.0,S); prop('furniture','kitchenCabinet',o+Vector3(-2.4,0,-3.3),0.0,S)
	prop(M,'cash-register',o+Vector3(-3.0,1.12,-3.3),0.0,1.6)
	prop(M,'display-bread',o+Vector3(0.8,0,-3.2),0.0,S); prop(M,'display-fruit',o+Vector3(2.6,0,-3.2),0.0,S)
	prop(M,'shopping-basket',o+Vector3(3.4,0,2.8),0.0,S)
	if big: prop(M,'shopping-cart',o+Vector3(-4.2,0,3.0),0.5,S)
	prop('furniture','pottedPlant',o+Vector3(-4.6,0,3.0),0.0,S)
var home_v2:=false
var home_large:=false
var gq:MeshInstance3D=null   # the big grass quad under the street; hidden inside rooms
var yaw_flip:=false
# Hotaru interiors v1 (door on the -Z wall). g = glb, hx/hz = inner half size, dx = door x, sp = spawn, ex = exit trigger z
const NEWINT:={
	"cafe":{"g":"interior_cafe","hx":3.5,"hz":3.0,"dx":0.0,"sp":Vector3(0,0,-2.3),"ex":-2.75},
	"konbini":{"g":"interior_konbini","hx":4.0,"hz":3.5,"dx":1.0,"sp":Vector3(1.0,0,-2.8),"ex":-3.2},
	"library":{"g":"interior_library","hx":5.0,"hz":4.0,"dx":0.0,"sp":Vector3(0,0,-3.3),"ex":-3.7},
	"metro":{"g":"interior_metro_station","hx":8.0,"hz":6.0,"dx":-3.0,"sp":Vector3(-3.0,0,-5.3),"ex":-5.7}}
func newint_ok(kind:String)->bool:
	return NEWINT.has(kind) and ResourceLoader.exists("res://models/interiors/%s.glb"%NEWINT[kind].g)
const STAIR_A:=Vector3(-3.36,0.0,-3.3)    # foot of the stairs (Hotaru plan, ground-floor model coordinates)
const STAIR_B:=Vector3(-3.36,3.04,-1.45)  # top of the stairs
var climbing:=false
var stair_lock:=false
# Scripted climb: the character walks the stair run while rising 3.04 m; controls are off meanwhile.
func stair_move(up:bool):
	if climbing or not room_org.has('homeg'): return
	climbing=true; stair_lock=true
	var o:Vector3=room_org['homeg']
	var a:Vector3=o+(STAIR_A if up else STAIR_B); var b:Vector3=o+(STAIR_B if up else STAIR_A)
	player.position=a; pbody.velocity=Vector3.ZERO
	player.rotation.y=atan2(b.x-a.x,b.z-a.z)
	var tw:=create_tween()
	tw.tween_method(func(t:float): player.position=a.lerp(b,t); pbody.velocity=Vector3.ZERO; joy_vec=Vector2(0.0,-0.6),0.0,1.0,3.0)
	tw.tween_callback(func():
		joy_vec=Vector2.ZERO; climbing=false
		if up: fade_to(func(): home_from_up=false; enter_room('home'); door_cd=1.2))
var home_from_up:=true   # coming down the stairs (true) or in from the street (false)
func hglb(path:String,pos:Vector3,ry:=0.0):
	if not ResourceLoader.exists(path): return
	var inst:Node=inst3(path)
	var f:={}; _collect(inst,f)
	for k in f.values():
		var mi:=MeshInstance3D.new(); mi.mesh=(k as MeshInstance3D).mesh; mi.material_override=pmat(Color(1,1,1),Color(1,1,1),0.0)
		mi.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(ry)),pos)*(k as MeshInstance3D).transform; add_child(mi)
	inst.free()
# Player home v2 (Hotaru). Only the protagonist's bedroom on the upper floor is reachable for now. Shift puts the bedroom centre at o and the floor top at y=0.04.
func build_home_v2(o:Vector3):
	home_v2=true
	var big:="res://models/interiors/home_bedroom_large_"+("girl" if who_pick=='girl' else "boy")+".glb"
	if ResourceLoader.exists(big):
		home_large=true
		hglb(big,o)
		# solid furniture from Hotaru's notes (room centred on o, door wall at -Z)
		room_walls['home']=ic_walls('bedroom_v2',o)
		glow_box(Vector3(1.0,0.04,0.5),Color(0.5,1.0,0.7),o+Vector3(0,0.05,-1.75),1.8)
		return
	var sh:=o+Vector3(-1.69,-3.0,1.18)
	hglb("res://models/interiors/home_upper_floor.glb",sh)
	hglb("res://models/interiors/home_bedroom_"+("girl" if who_pick=='girl' else "boy")+".glb",sh)
	# the way out: a door in the north wall, walk onto the glowing mat to leave
	box(self,Vector3(1.3,2.2,0.12),Color(0.35,0.2,0.12),o+Vector3(0,1.1,-2.0))
	box(self,Vector3(1.0,2.0,0.08),Color(0.62,0.42,0.25),o+Vector3(0,1.0,-1.93))
	box(self,Vector3(0.1,0.1,0.1),Color(0.95,0.8,0.3),o+Vector3(0.36,1.0,-1.86))
	glow_box(Vector3(1.0,0.04,0.5),Color(0.5,1.0,0.7),o+Vector3(0,0.03,-1.6),1.8)
func home_props(o:Vector3):
	var F:='furniture'; var S:=2.5
	prop(F,'bedSingle',o+Vector3(-3.4,0,-2.4),1.57,1.6)
	prop(F,'sideTableDrawers',o+Vector3(-4.6,0,-0.4),1.57,S); prop(F,'lampRoundTable',o+Vector3(-4.6,0.9,-0.4),0.0,S)
	prop(F,'desk',o+Vector3(2.0,0,-3.2),0.0,S); prop(F,'chairDesk',o+Vector3(2.0,0,-2.1),3.14,S)
	prop(F,'computerScreen',o+Vector3(2.0,0.95,-3.3),0.0,S); prop(F,'computerKeyboard',o+Vector3(2.0,0.95,-2.9),0.0,S)
	prop(F,'bookcaseClosedWide',o+Vector3(4.2,0,-3.3),0.0,S); prop(F,'bookcaseClosedDoors',o+Vector3(4.7,0,-1.0),-1.57,S)
	prop(F,'rugRectangle',o+Vector3(0,0.02,1.0),0.0,3.4)
	prop(F,'loungeSofa',o+Vector3(-3.2,0,3.0),3.14,S)
	prop(F,'cabinetTelevision',o+Vector3(2.6,0,3.3),3.14,S); prop(F,'televisionModern',o+Vector3(2.6,0.9,3.3),3.14,S)
	prop(F,'pottedPlant',o+Vector3(4.5,0,3.0),0.0,S); prop(F,'pillow',o+Vector3(-3.4,0.8,-2.0),0.5,S)
func class_props(o:Vector3):
	var F:='furniture'; var S:=2.5
	for r in range(3):
		for c in range(3):
			var p:=Vector3(-3.2+c*3.2,0,-0.8+r*2.0)
			prop(F,'desk',o+p,0.0,S); prop(F,'chairDesk',o+p+Vector3(0,0,0.9),3.14,S)
	prop(F,'desk',o+Vector3(3.6,0,-3.2),0.0,3.0); prop(F,'chairDesk',o+Vector3(3.6,0,-2.2),3.14,S)
	prop(F,'bookcaseClosedWide',o+Vector3(-3.6,0,-3.7),0.0,S); prop(F,'pottedPlant',o+Vector3(-4.7,0,3.2),0.0,S)
	prop(F,'trashcan',o+Vector3(4.6,0,3.2),0.0,S)
	var lb:=Label3D.new(); lb.text="الفصل 2-أ"; lb.font=ar; lb.font_size=120; lb.pixel_size=0.006; lb.modulate=Color(1,1,0.9); lb.outline_modulate=Color(0.1,0.25,0.2); lb.outline_size=16
	lb.position=o+Vector3(0,1.8,-4.0); add_child(lb)
func boutique_props(o:Vector3):
	var F:='furniture'; var S:=2.5
	for k in range(5): prop(F,'coatRackStanding',o+Vector3(-3.6+k*1.8,0,-3.3),0.0,S)
	for x in [-3.0,3.0]: prop(F,'loungeSofa',o+Vector3(x,0,2.4),3.14,S*0.8)
	prop(F,'rugRound',o+Vector3(0,0.02,0.6),0.0,4.5)
	for z in [-1.2,0.6]: prop(F,'coatRackStanding',o+Vector3(-4.7,0,z),1.57,S); prop(F,'coatRackStanding',o+Vector3(4.7,0,z),-1.57,S)
	prop(F,'pottedPlant',o+Vector3(0,0,-1.2),0.0,S)
	prop(F,'lampWall',o+Vector3(-5.1,2.5,0.5),1.57,S); prop(F,'lampWall',o+Vector3(5.1,2.5,0.5),-1.57,S)
	var lb:=Label3D.new(); lb.text="بوتيك ساكورا"; lb.font=ar; lb.font_size=140; lb.pixel_size=0.006; lb.modulate=Color(1,0.7,0.85); lb.outline_modulate=Color(0.3,0.1,0.2); lb.outline_size=24
	lb.position=o+Vector3(0.0,2.9,-4.0); add_child(lb)
func library_props(o:Vector3):
	var F:='furniture'; var S:=2.5
	for k in range(4): prop(F,'bookcaseClosedWide',o+Vector3(-3.6+k*2.4,0,-3.7),0.0,S)
	for z in [-1.4,0.6]: prop(F,'bookcaseOpen',o+Vector3(-4.9,0,z),1.57,S); prop(F,'bookcaseOpen',o+Vector3(4.9,0,z),-1.57,S)
	for p in [Vector3(-1.6,0,1.6),Vector3(1.6,0,1.6)]:
		prop(F,'tableRound',o+p,0.0,S); prop(F,'chairCushion',o+p+Vector3(-1.1,0,0),1.57,S); prop(F,'chairCushion',o+p+Vector3(1.1,0,0),-1.57,S)
		prop(F,'books',o+p+Vector3(0,0.9,0),0.0,2.0)
	prop(F,'desk',o+Vector3(-3.4,0,-1.9),0.0,S)
	prop(F,'rugRectangle',o+Vector3(0,0.02,0.5),0.0,3.6)
	prop(F,'pottedPlant',o+Vector3(-4.5,0,3.0),0.0,S); prop(F,'pottedPlant',o+Vector3(4.5,0,3.0),0.0,S)
	prop(F,'lampWall',o+Vector3(-5.1,2.5,0.5),1.57,S); prop(F,'lampWall',o+Vector3(5.1,2.5,0.5),-1.57,S)
	var lb:=Label3D.new(); lb.text="مكتبة النور"; lb.font=ar; lb.font_size=140; lb.pixel_size=0.006; lb.modulate=Color(1,0.9,0.6); lb.outline_modulate=Color(0.3,0.15,0.1); lb.outline_size=24
	lb.position=o+Vector3(0.0,2.9,-4.0); add_child(lb)
func cafe_ware(p:Vector3):
	var k:=int(absf(p.x)*3.0)%3
	var sets:=[["teapot",Vector3(0.0,0.9,-0.45)],["tea_cup",Vector3(-0.55,0.9,0.25)]] if k==0 else ([["mug",Vector3(0.05,0.9,-0.45)],["plate",Vector3(0.0,0.9,0.5)]] if k==1 else [["ramen_full" if ResourceLoader.exists("res://props/ramen_full.glb") else "ramen_bowl",Vector3(0.0,0.9,-0.5)],["glass",Vector3(0.55,0.9,0.25)]])
	for st in sets:
		if ResourceLoader.exists("res://props/"+st[0]+".glb"): pglb(st[0],p+st[1],0.0,Color(1,1,1),Color(1,1,1),2.0)
func cafe_props(o:Vector3):
	var F:='furniture'; var S:=2.5
	for k in range(6): prop(F,'kitchenCabinet',o+Vector3(-3.1+k*1.25,0,-3.2),0.0,S)
	prop(F,'kitchenCoffeeMachine',o+Vector3(-2.5,1.12,-3.3),0.0,S)
	if ResourceLoader.exists('res://props/paper_cup.glb'): pglb('paper_cup',o+Vector3(-1.5,1.12,-3.0),0.0,Color(1,1,1),Color(1,1,1),2.0); pglb('mug',o+Vector3(-1.0,1.12,-3.0),0.0,Color(1,1,1),Color(1,1,1),2.0)
	prop('food','cake',o+Vector3(-0.3,1.12,-3.2),0.0,1.0); prop('food','croissant',o+Vector3(0.7,1.12,-3.2),0.0,2.0); prop('food','donut-sprinkles',o+Vector3(1.5,1.12,-3.2),0.0,2.0); prop('food','cupcake',o+Vector3(2.3,1.12,-3.2),0.0,2.0)
	for x in [-3.6,-1.8]: prop(F,'kitchenCabinetUpperDouble',o+Vector3(x,2.2,-3.95),0.0,S)
	prop(F,'kitchenFridge',o+Vector3(4.2,0,-3.4),0.0,S)
	for hf in [["bento_box",4.45,-3.0],["onigiri",4.9,-3.1],["taiyaki",4.75,-3.4],["can_coffee",5.2,-3.1],["can_soda",5.3,-3.3],["bottle_drink",5.1,-3.4]]:
		if ResourceLoader.exists("res://props/"+hf[0]+".glb"): pglb(hf[0],o+Vector3(hf[1]-1.6,1.12,hf[2]),0.0,Color(1,1,1),Color(1,1,1),2.0)
	for x in [-1.8,0.0,1.8]: prop(F,'stoolBar',o+Vector3(x,0,-1.9),0.0,S)
	var tp=[Vector3(-3.2,0,1.0),Vector3(0.2,0,1.6),Vector3(3.3,0,0.7)]
	for p in tp:
		prop(F,'tableRound',o+p,0.0,S)
		prop(F,'chairCushion',o+p+Vector3(-1.2,0,0),1.57,S); prop(F,'chairCushion',o+p+Vector3(1.2,0,0),-1.57,S)
		prop('food','cup-coffee',o+p+Vector3(-0.3,0.9,0),0.0,2.0); prop('food','cake',o+p+Vector3(0.3,0.9,0.1),0.0,0.9)
		cafe_ware(o+p)
	prop(F,'pottedPlant',o+Vector3(-4.5,0,2.9),0.0,S); prop(F,'pottedPlant',o+Vector3(4.5,0,2.9),0.0,S)
	prop(F,'bookcaseOpen',o+Vector3(-4.9,0,-1.0),1.57,S)
	prop(F,'rugRound',o+Vector3(0,0.02,1.2),0.0,4.0)
	prop(F,'coatRackStanding',o+Vector3(4.7,0,1.9),0.0,S)
	prop(F,'lampWall',o+Vector3(-5.1,2.5,0.5),1.57,S); prop(F,'lampWall',o+Vector3(5.1,2.5,0.5),-1.57,S)
	var lb:=Label3D.new(); lb.text="كافيه الهدوء"; lb.font=ar; lb.font_size=140; lb.pixel_size=0.006; lb.modulate=Color(1,0.85,0.5); lb.outline_modulate=Color(0.3,0.15,0.1); lb.outline_size=24
	lb.position=o+Vector3(0.9,2.9,-4.0); add_child(lb)
func spawn_room_npc(kind:String,node:Node3D,rel:Vector3,key:String,lines:Array,face:=0.0):
	node.position=room_org[kind]+rel; node.rotation.y=face
	if newint_ok(kind): node.rotation.y=atan2(float(NEWINT[kind].sp.x)-rel.x,float(NEWINT[kind].sp.z)-rel.z)   # turn to the door side
	add_child(node); room_pts.append({"n":node,"key":key,"bg":"","lines":lines,"r":(0.9 if (kind=="home" and home_v2) else 2.4)})
func room_extras(kind:String):
	no_outline=false
	match kind:
		'cafe':
			var ka:=make_boy(Color(0.9,0.68,0.52),Color(0.42,0.24,0.12),true)
			spawn_room_npc(kind,ka.root,(Vector3(-0.6,0,2.4) if newint_ok(kind) else Vector3(-3.2,0,1.8)),"r_cafe_k",[["كايتو","اتأخرت! اقعد، النهاردة عليّ. تحب تشتغل ورديّة هنا بعد القهوة؟","youssef_joy",[["أقعد معاه","العلاقات",8,-1],["أشتغل ورديّة باريستا","الفلوس",15,-2]]]],3.14)
		'konbini','store':
			var cs:=make_girl(Color(1,0.88,0.8),Color(0.3,0.25,0.2),Color(0.2,0.6,0.35),Color(0.2,0.6,0.35),Color(1,1,1),false)
			spawn_room_npc(kind,cs.root,(Vector3(3.1,0,-1.0) if newint_ok(kind) else Vector3(-3.5,0,-2.3)),"r_shop",[["البائعة","أهلاً وسهلاً! اتفضل، عروض النهاردة على الأونيجيري والعصير.","rana_smile",[["أشتري أكل (-٥ فلوس)","الصحة",8,-1],["أتفرج بس","المجتمع",2,0]]]],0.0)
		'boutique':
			var bu:=make_girl(Color(1,0.86,0.78),Color(0.15,0.1,0.15),Color(0.9,0.3,0.5),Color(0.9,0.3,0.5),Color(1,1,1),true)
			spawn_room_npc(kind,bu.root,Vector3(0.0,0,-1.9),"r_boutique",[["صاحبة البوتيك","أهلاً بيك! ستايلات جديدة كل أسبوع. افتح الدولاب في الهاتف وشوف الجديد.","rana_smile",[["أسألها عن الموضة","المجتمع",5],["أتفرج بس","العلاقات",2]]]])
		'library':
			var hu:=make_girl(Color(0.98,0.84,0.74),Color(0.55,0.3,0.15),Color(0.5,0.7,0.9),Color(0.9,0.9,0.95),Color(1,0.5,0.6),true)
			spawn_room_npc(kind,hu.root,(Vector3(-2.4,0,-2.1) if newint_ok(kind) else Vector3(0.0,0,-1.6)),"r_huda",[["هدى","أهلاً في مكتبة النور! الهدوء هنا بيخلي المذاكرة أسهل بكتير.","pt_w4",[["أذاكر ساعة","الدراسة",10,-1],["أقرا رواية","الصحة",4,0]]]])
		'boutique':
			var mr:=make_girl(Color(1,0.86,0.78),Color(0.2,0.12,0.1),Color(0.95,0.5,0.7),Color(0.9,0.9,0.95),Color(1,0.85,0.3),true)
			spawn_room_npc(kind,mr.root,Vector3(1.7,0,-1.9),"r_mira",[["ميرا","أهلاً في بوتيك ساكورا! كل فستان هنا اتصمم بإيد حد من الحي.","pt_w2",[["أسألها عن الموضة","المجتمع",4,0],["أقيس فستان","العلاقات",3,0]]]])
		'home':
			var cat:=Node3D.new()
			if not home_large:
				mesh(cat,ALUtil.sph(0.22),Color(1,0.95,0.9),Vector3(0,0.22,0)); mesh(cat,ALUtil.sph(0.15),Color(1,0.95,0.9),Vector3(0,0.42,0.2))
			if not home_large:
				for sx in [-1,1]: mesh(cat,ALUtil.sph(0.05),Color(1,0.7,0.5),Vector3(sx*0.09,0.58,0.2))
			spawn_room_npc(kind,cat,(Vector3(0.45,0,0.75) if home_large else (Vector3(-1.0,0,0.9) if home_v2 else Vector3(0.5,0,1.0))),"r_momo",[["مومو","مياو! (مومو جت تسلم عليك)","cat_momo",[["أحضنها","الصحة",5,0],["أديها لبن","العلاقات",4,0]]]],0.5)
			var bed:=Node3D.new(); spawn_room_npc(kind,bed,(Vector3(1.5,0,0.8) if home_v2 else Vector3(-2.2,0,-1.2)),"r_bed",[["أنا","كفاية النهاردة. أنام وأصحى بكرة بطاقة كاملة.",who_pick,[["أنام للصبح","الصحة",5,5]]]])
		'class':
			var ay:=make_girl(Color(1,0.88,0.8),Color(0.45,0.2,0.65),Color(0.17,0.3,0.6),Color(0.5,0.52,0.56),Color(0.85,0.1,0.15),true,true)
			spawn_room_npc(kind,ay.root,Vector3(0.0,0,-2.0),"r_ayane",[["أياني","ده فصلنا. أول امتحان بعد أسبوع. هتذاكر معايا؟","rana_think",[["أذاكر معاها","الدراسة",10,-1],["أنا هتصرف","الصحة",3,0]]]],0.0)
	no_outline=false
func enter_room(kind:String):
	if in_room=='' : street_ret=player.position
	if not room_org.has(kind):
		var before:=get_children().size()
		build_room(kind)
		if not (kind=='home' and home_large) and not newint_ok(kind): reg_walls(kind,before)
	# clear old points
	for p in room_pts: p.n.queue_free()
	room_pts.clear()
	room_extras(kind)
	in_room=kind; var o:Vector3=room_org[kind]
	bnd=Rect2(o.x-4.8,o.z-3.6,9.6,7.6)
	player.position=o+Vector3(0,0,3.2); cam.position=player.position+Vector3(0,5.6,5.6)
	if newint_ok(kind):
		var ni:Dictionary=NEWINT[kind]; var hx:float=ni.hx; var hz:float=ni.hz
		bnd=Rect2(o.x-hx+0.4,o.z-hz+0.2,hx*2.0-0.8,hz*2.0-0.4)
		if kind=='metro': bnd=Rect2(o.x-hx+0.4,o.z-hz+0.2,hx*2.0-0.8,8.7)   # walkable floor only, z -6..+2.9 (track pit is blocked)
		player.position=o+(ni.sp as Vector3); cam.position=player.position+Vector3(0,5.6,5.6)
		if cam_fp: cam_yaw=PI; yaw_flip=true   # these doors are on the -Z wall: first person must look into the room
	if kind=='home' and home_v2 and home_large: bnd=Rect2(o.x-2.6,o.z-2.3,5.2,4.6); player.position=o+Vector3(0,0,0.8); cam.position=player.position+Vector3(0,5.6,5.6)
	elif kind=='home' and home_v2: bnd=Rect2(o.x-1.95,o.z-1.8,3.9,3.7); player.position=o+Vector3(0,0,0.8); cam.position=player.position+Vector3(0,5.6,5.6)
	if kind=='homeg':
		bnd=Rect2(o.x-4.0,o.z-3.5,8.0,7.0); player.position=o+(STAIR_B if home_from_up else Vector3(-1.5,0,-2.5)); cam.position=player.position+Vector3(0,5.6,5.6)
		stair_lock=true
		if home_from_up: stair_move.call_deferred(false)
	if kind=='nagasaki': bnd=Rect2(o.x-11.0,o.z-24,22.0,26); player.position=o+Vector3(0,0,0.6); cam.position=player.position+Vector3(0,3.6,6.0)
	if kind=='okinawa': bnd=Rect2(o.x-10.5,o.z-24,21.0,26); player.position=o+Vector3(0,0,0.6); cam.position=player.position+Vector3(0,3.6,6.0)
	if kind=='hiroshima': bnd=Rect2(o.x-10.5,o.z-26,21.0,28); player.position=o+Vector3(0,0,0.6); cam.position=player.position+Vector3(0,3.6,6.0)
	if kind=='sendai': bnd=Rect2(o.x-9.0,o.z-42,18.0,44); player.position=o+Vector3(3.5,0,0.6); cam.position=player.position+Vector3(0,3.6,6.0)
	if kind=='osaka': bnd=Rect2(o.x-1.9,o.z-42,7.6,44); player.position=o+Vector3(1.5,0,0.6); cam.position=player.position+Vector3(0,3.6,6.0)
	if kind=='shinjuku': bnd=Rect2(o.x-5.2,o.z-42,10.4,44); player.position=o+Vector3(0,0,0.6); cam.position=player.position+Vector3(0,3.6,6.0)
	if kind=='kyoto': bnd=Rect2(o.x-10.5,o.z-34,21,36); player.position=o+Vector3(0,0,0.6); cam.position=player.position+Vector3(0,3.6,6.0)
	petals.visible=false; if petals_gpu: petals_gpu.visible=false
	# no street grass or sky behind a room: a dark warm backdrop so the camera never shows the outside
	if gq!=null: gq.visible=false
	if kind in ['home','homeg','cafe','konbini','store','library','boutique','class','metro']:
		env.background_mode=Environment.BG_COLOR; env.background_color=Color(0.36,0.28,0.32); env.background_energy_multiplier=1.0
	# small interiors do not need sun shadows or bloom; this is the biggest cost on a phone GPU
	if kind in ['home','homeg','cafe','konbini','store','library','boutique','class','metro']:
		sun.shadow_enabled=false; env.glow_enabled=false
	env.ambient_light_color=Color(1,0.86,0.68); env.ambient_light_energy=0.55; sun.light_energy=0.55
	if newint_ok(kind):
		env.ambient_light_color=Color(1,0.93,0.82); env.ambient_light_energy=0.8; sun.light_energy=0.5
		if get_node_or_null('hl_'+kind)==null:
			var NL:=OmniLight3D.new(); NL.name='hl_'+kind; NL.light_color=Color(1,0.92,0.8); NL.light_energy=0.75; NL.omni_range=float(NEWINT[kind].hx)*1.7; NL.shadow_enabled=false
			NL.position=room_org[kind]+Vector3(0,3.4,0); add_child(NL)
	if kind=='home' or kind=='homeg':
		env.ambient_light_color=Color(1,0.92,0.8); env.ambient_light_energy=0.9; sun.light_energy=0.8
		home_lights(kind); env.adjustment_saturation=1.12
	if kind=='nagasaki': env.ambient_light_color=Color(0.95,0.9,0.95); env.ambient_light_energy=0.4; sun.light_energy=0.7; sun.light_color=Color(1,0.85,0.7); petals.visible=false; env.adjustment_saturation=1.1; loc_lbl.text='ناغاساكي (نسخة أولى)'
	if kind=='okinawa': env.ambient_light_color=Color(1,0.96,0.9); env.ambient_light_energy=0.36; sun.light_energy=0.6; sun.light_color=Color(1,0.92,0.78); petals.visible=false; env.adjustment_saturation=1.12; loc_lbl.text='أوكيناوا (نسخة أولى)'
	if kind=='hiroshima': env.ambient_light_color=Color(0.95,0.9,0.95); env.ambient_light_energy=0.42; sun.light_energy=0.7; sun.light_color=Color(1,0.85,0.7); petals.visible=false; env.adjustment_saturation=1.08; loc_lbl.text='هيروشيما (نسخة أولى)'
	if kind=='sendai': env.ambient_light_color=Color(0.9,0.92,1.0); env.ambient_light_energy=0.4; sun.light_energy=0.7; sun.light_color=Color(1,0.9,0.75); petals.visible=false; env.adjustment_saturation=1.08; loc_lbl.text='سينداي (نسخة أولى)'
	if kind=='osaka': env.ambient_light_color=Color(0.85,0.7,0.8); env.ambient_light_energy=0.34; sun.light_energy=0.36; sun.light_color=Color(1,0.7,0.6); petals.visible=false; env.adjustment_saturation=1.12; loc_lbl.text='أوساكا (نسخة أولى)'
	if kind=='shinjuku': env.ambient_light_color=Color(0.78,0.76,0.95); env.ambient_light_energy=0.32; sun.light_energy=0.42; sun.light_color=Color(1,0.88,0.75); petals.visible=false; env.adjustment_saturation=1.12; loc_lbl.text='شينجوكو (اختبار مباني)'
	if kind=='kyoto' and petals_gpu: petals_gpu.visible=true
	if kind=='kyoto': env.ambient_light_color=Color(1,0.88,0.75); env.ambient_light_energy=0.42; sun.light_energy=0.62; sun.light_color=Color(1,0.78,0.55); petals.visible=true; env.adjustment_saturation=1.05; loc_lbl.text='كيوتو (نسخة أولى)'
	if kind in ZONE_KINDS: zone_base[kind]={'am':env.ambient_light_color,'ae':env.ambient_light_energy,'sc':sun.light_color,'se':sun.light_energy}; env_t=0.0
	if not zone_base.has(kind):
		# the street time-of-day tween is still running when we walk in: re-apply the room light once it has finished so rooms never open night-blue and black
		var rk:=kind; var ra:Color=env.ambient_light_color; var re:float=env.ambient_light_energy; var rs:float=sun.light_energy
		get_tree().create_timer(1.3).timeout.connect(func():
			if in_room==rk:
				env.ambient_light_color=ra; env.ambient_light_energy=re; sun.light_energy=rs; sun.light_color=Color(1,0.9,0.78)
				env.background_energy_multiplier=1.0)
	for p in room_pts: scene_done.erase(p.key)
	exit_btn.visible=not (kind=='home' and home_v2)
	if pc_btn!=null: pc_btn.visible=(in_room=='home' and ResourceLoader.exists('res://icons/pc/pc_start.png'))
	if not door_mats.has(kind) and not newint_ok(kind):
		door_mats[kind]=true; glow_box(Vector3(1.6,0.04,0.5),Color(0.5,1.0,0.7),o+Vector3(0,0.03,3.8),1.8)
	sfx('bong'); play_bg('cafe' if kind=='cafe' else 'street')
func home_lights(kind:String):
	# warm fill lights, one per home room (the rooms were dim and flat)
	if get_node_or_null('hl_'+kind)!=null: return
	var o:Vector3=room_org[kind]
	var L:=OmniLight3D.new(); L.name='hl_'+kind
	L.light_color=Color(1,0.9,0.75); L.light_energy=1.0; L.omni_range=(7.5 if kind=='homeg' else 5.5); L.shadow_enabled=false
	L.position=o+(Vector3(0,3.2,0) if kind=='homeg' else Vector3(0,2.0,0.3))
	add_child(L)
func exit_room():
	if gq!=null: gq.visible=true
	env.background_mode=Environment.BG_SKY
	if yaw_flip: cam_yaw=0.0; yaw_flip=false
	in_room=''; bnd=Rect2(-10.6,-120,21.2,126); player.position=street_ret; exit_btn.visible=false; if pc_btn!=null: pc_btn.visible=false
	petals.visible=true; if petals_gpu: petals_gpu.visible=true
	env_t=0.0; env.ambient_light_color=Color(0.86,0.9,1.0); env.ambient_light_energy=0.36; sun.light_energy=0.85; sun.light_color=Color(1,0.84,0.6); env.adjustment_saturation=1.08; loc_lbl.text='شيبويا، طوكيو'
	cam.position=player.position+Vector3(0,3.6,6.0); sfx('bong'); play_bg('street')
	cam.fov=(72.0 if cam_fp else 55.0)
	apply_gfx()   # brings sun shadows and bloom back after an interior

var app_layer:Control
var inv:={}
var snd_on:=true
var hq:=false
var gfx_mode:=0  # 0 auto, 1 high, 2 low
var fps_on:=false
var fps_lbl:Label
var fps_low:=0
var fps_note:=''
var items:={"أونيجيري":[5,1,'الصحة',3],"قهوة":[8,1,'الصحة',2],"كيكة":[12,2,'الصحة',4],"دبدوب هدية":[20,0,'العلاقات',8]}
func clear_app():
	for c in app_layer.get_children(): c.queue_free()
func app_head(title:String,col:Color,fg:=Color(1,1,1),raw:=false):
	clear_app(); var vs:=avs()
	if ph_dark and not raw: col=col.darkened(0.55)
	var bg:=ColorRect.new(); bg.color=col; bg.size=vs; app_layer.add_child(bg)
	if cur_app>=0 and APP_BAR.has(cur_app) and phk("titlebar_"+String(APP_BAR[cur_app]))!=null:
		var tbn:=NinePatchRect.new(); tbn.texture=phk("titlebar_"+String(APP_BAR[cur_app])); tbn.patch_margin_left=22; tbn.patch_margin_right=22; tbn.patch_margin_top=8; tbn.patch_margin_bottom=8
		tbn.size=Vector2(vs.x,72); tbn.mouse_filter=Control.MOUSE_FILTER_IGNORE; app_layer.add_child(tbn)
	var narrow:=vs.x<700.0
	var tl:=lbl(title,28 if narrow else 40,Vector2(vs.x/2-60 if narrow else vs.x/2-80,10 if not narrow else 12),fg); app_layer.add_child(tl)
	if narrow: tl.size=Vector2(240,50); tl.position.x=150; tl.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; tl.clip_text=true
	fit_pending=narrow
	var back:=Button.new(); back.text="رجوع"; back.size=Vector2(130,52); back.position=Vector2(14 if narrow else 30,10); back.add_theme_font_override("font",ar); back.add_theme_font_size_override("font_size",26)
	phk_button(back,"btn_secondary"); back.size=Vector2(110,48); back.position.y=12; back.add_theme_font_size_override("font_size",22)
	back.pressed.connect(func(): app_layer.visible=false; app_cont.visible=false; app_full=false; cur_app=-1; phone_layer.visible=true; mode='phone'); app_layer.add_child(back)
	if cur_app>=0:
		var ex:=Button.new(); ex.text="تصغير" if app_full else "تكبير"; ex.size=Vector2(130,52); ex.position=Vector2(vs.x-144,10) if narrow else Vector2(vs.x-170,10); ex.add_theme_font_override("font",ar); ex.add_theme_font_size_override("font_size",26)
		phk_button(ex,"btn_secondary"); ex.size=Vector2(110,48); ex.position.y=12; ex.add_theme_font_size_override("font_size",22); if narrow: ex.position.x=vs.x-124
		ex.pressed.connect(app_toggle); app_layer.add_child(ex)
	var m:=lbl("الفلوس: %d   الطاقة: %d/5"%[stats['الفلوس'],energy],20 if narrow else 26,Vector2(vs.x/2-170 if narrow else vs.x-500,76 if narrow else 16),fg); app_layer.add_child(m)
var fit_pending:=false
func fit_labels():
	var vs:=avs()
	for c in app_layer.get_children():
		if c is Label and c.position.y>90.0:
			var l:Label=c
			var w:=l.get_combined_minimum_size().x
			if l.position.x<6.0 or l.position.x+w>vs.x-6.0:
				var fs:int=l.get_theme_font_size("font_size")
				if fs>20: l.add_theme_font_size_override("font_size",20)
				l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; l.position.x=12; l.custom_minimum_size=Vector2(vs.x-24,0); l.size=Vector2(vs.x-24,l.size.y); l.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
func app_btn(txt:String,pos:Vector2,sz:Vector2,col:Color,cb:Callable)->Button:
	var vsx:=avs().x
	if pos.x<20.0 or pos.x+sz.x>vsx-20.0:
		sz.x=minf(sz.x,vsx-40.0); pos.x=(vsx-sz.x)*0.5
	var b:=Button.new(); b.text=txt; b.size=sz; b.position=pos; b.add_theme_font_override("font",ar); b.add_theme_font_size_override("font_size",26); b.clip_text=true
	var fsz:=26
	while fsz>15 and ar.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fsz).x>sz.x-26.0: fsz-=1
	b.add_theme_font_size_override("font_size",fsz)
	var kit:=""; var dk:=false
	if absf(col.r-col.g)<0.02 and absf(col.g-col.b)<0.02: kit="btn_secondary"
	elif col.b<0.6: kit="btn_warn"; dk=true
	elif col.r<col.g-0.1 and col.g>0.85: kit="btn_success"; dk=true
	elif col.r>col.g+0.15 and col.r>col.b: kit="btn_danger"
	else: kit="btn_primary"
	if kit!="" and phk_button(b,kit,dk):
		b.add_theme_font_size_override("font_size",mini(fsz,24))
		if kit=="btn_secondary": b.disabled=false
	else:
		var sbb:=StyleBoxFlat.new(); sbb.bg_color=(col.darkened(0.6) if ph_dark else col); sbb.set_corner_radius_all(14); sbb.set_border_width_all(3); sbb.border_color=(Color(0.7,0.65,0.95) if ph_dark else Color(0.2,0.15,0.3))
		for st in ["normal","hover","pressed"]: b.add_theme_stylebox_override(st,sbb)
		for st in ["font_color","font_hover_color","font_pressed_color"]: b.add_theme_color_override(st,Color(1,1,1) if ph_dark else Color(0.1,0.08,0.2))
	b.pressed.connect(cb); app_layer.add_child(b)
	return b
func open_app(k:int):
	sfx('click'); cur_app=k
	if k==0: open_map(); return
	if k==8: open_msgs(); return
	if k==9: show_camera(); return
	if k==10: show_ai(); return
	if k==3:
		phone_layer.visible=false; mode='stats'; stats_layer.visible=true; stats_layer.get_meta('pc').queue_redraw(); return
	app_enter()
	if k==1: show_inv()
	if k==2: show_shop()
	if k==4: show_settings()
	if k==5: show_rel()
	if k==6: show_wardrobe()
	if k==7: show_quests()

var aff:={"كايتو":0,"أياني":0,"مومو":0}
var aff_day:={}
var rel_seen:={}
var cur_key:=""
var rel_queue:=[]
var npc_of:={"gate":"أياني","class":"أياني","r_class_a":"أياني","front":"كايتو","cafe":"كايتو","r_cafe_k":"كايتو","momo":"مومو","m1":"كايتو","w1":"سعيد","w2":"ميرا","w3":"دودي","w4":"هدى","r_mira":"ميرا","r_huda":"هدى"}
func rel_title(v:int)->String:
	if v>=10: return "قريبين جداً"
	if v>=6: return "أعز أصحاب"
	if v>=3: return "صحاب"
	if v>=1: return "معارف"
	return "غرباء"
func add_aff(who:String,n:int):
	if not aff.has(who): return
	var old:int=aff[who]; aff[who]=clampi(old+n,0,10)
	for lv in [3,6,10]:
		if old<lv and aff[who]>=lv and not rel_seen.has(who+str(lv)):
			rel_seen[who+str(lv)]=true; rel_queue.append(rel_scene(who,lv))
func rel_scene(who:String,lv:int)->Array:
	var f:="youssef_smile"; var f2:="rana_smile"
	match who+str(lv):
		"كايتو3": return [["كايتو","عارف يا باشا؟ بقالي زمان ماليش صاحب أرتاح معاه كده.",f],["كايتو","من النهاردة انت صاحبي الأصلي. لو احتجت أي حاجة أنا موجود.",f]]
		"كايتو6": return [["كايتو","أنا مش بقول ده لحد: انت أعز صاحب ليّ هنا. هعملك مفاجأة في الكافيه قريب.","youssef_joy"],["كايتو","بس متقولش لأياني، هتسخر مني 😄","youssef_laugh"]]
		"كايتو10": return [["كايتو","لو مكنتش جيت طوكيو كنت لسه زي ما أنا. شكراً إنك بقيت جزء من يومي.","youssef_smile"],["كايتو","[نهاية الصداقة: ما بينكم رباط حقيقي]","youssef_joy"]]
		"أياني3": return [["أياني","بصراحة... اتفاجئت إنك مش زي ما توقعت. مش وحش.",f2],["أياني","لسه المنافسة قايمة، بس هسيبك تذاكر معايا لو حبيت.","rana_smile"]]
		"أياني6": return [["أياني","كنت فاكرة إني بحب أبقى الأولى لوحدي. بس معاك الدراسة بقت أحلى.","rana_calm"],["أياني","متفهمش غلط. ده مجرد اعتراف بالموهبة.","rana_think"]]
		"أياني10": return [["أياني","أنا... مش بعرف أقول حاجات زي دي. بس وجودك بقى حاجة مهمة في أيامي.","rana_close"],["أياني","[نهاية المنافسة اللطيفة: بقيتوا أقرب من أي حد]","rana_smile"]]
		"مومو3": return [["مومو","مياو~ (مومو بدأت تتبعك وتنام جنب رجلك)","cat_momo"]]
		"مومو6": return [["مومو","مياو! (مومو بتجيلك كل ما تعدي الشارع دلوقتي)","cat_momo"]]
		"مومو10": return [["مومو","مرررر... (مومو قررت إنك صاحبها للأبد)","cat_momo"],["أنا","[نهاية القطة: عندك رفيق مخلص]","youssef_smile"]]
	return [["أنا","...",f]]
var qday:=-1
var qp:={}
var qdone:={}
var qdefs:={"talk":["اتكلم مع ٢ من أصحابك",2,20],"park":["روح الحديقة",1,10],"buy":["اشتري حاجة من المتجر",1,10],"eat":["كُل أو اشرب حاجة",1,10],"rest":["ارتاح على كنبة في الحديقة",1,10],"greet":["سلّم على ٣ ناس في الشارع",3,15]}
func qadd(k:String,who:="")->void:
	var d:=int(hud_min/1440.0)
	if d!=qday: qday=d; qp={}; qdone={}
	if k=="talk":
		var l:Array=qp.get("talkw",[])
		if who in l: return
		l.append(who); qp["talkw"]=l; qp["talk"]=l.size()
	else: qp[k]=qp.get(k,0)+1
	var q:Array=qdefs[k]
	if not qdone.has(k) and qp.get(k,0)>=q[1]:
		qdone[k]=true; stats['الفلوس']=clampi(stats['الفلوس']+q[2],0,100); sfx('bong')
		if travel_note: travel_note.text="خلصت مهمة: %s (+%d فلوس)"%[q[0],q[2]]
func show_quests():
	var d:=int(hud_min/1440.0)
	if d!=qday: qday=d; qp={}; qdone={}
	app_head("مهام النهاردة",Color(0.4,0.65,0.35)); var vs:=avs(); var y:=110.0
	for k in qdefs.keys():
		var q:Array=qdefs[k]; var ok:=qdone.has(k)
		app_layer.add_child(lbl(("✓ " if ok else "• ")+q[0]+"  ("+str(mini(qp.get(k,0),q[1]))+"/"+str(q[1])+")  +"+str(q[2])+" فلوس",30,Vector2(vs.x/2-300,y),Color(0.8,1,0.8) if ok else Color(1,1,1)))
		y+=75
	app_layer.add_child(lbl("المهام بتتجدد كل يوم",24,Vector2(vs.x/2-120,y+20),Color(1,1,0.85)))
var year_shown:=false
func show_year_end():
	app_full=true; cur_app=-1; app_enter()
	app_head("السنة الأولى",Color(0.9,0.55,0.45)); var vs:=avs()
	var best:String="كايتو"; for k in aff.keys(): if aff[k]>aff[best]: best=k
	var bs:String="الدراسة"; for k in stats.keys(): if k!='الفلوس' and stats[k]>stats[bs]: bs=k
	var ttl:String={"الدراسة":"الطالب المثالي","العلاقات":"قلب الفصل","الصحة":"بطل الطاقة","المجتمع":"نجم الحي"}.get(bs,"طالب طوكيو")
	var y:=100.0
	app_layer.add_child(lbl("عدّت سنة كاملة في طوكيو!",36,Vector2(vs.x/2-230,y),Color(1,1,0.9))); y+=70
	app_layer.add_child(lbl("لقبك: "+ttl,40,Vector2(vs.x/2-170,y),Color(1,0.95,0.6))); y+=75
	app_layer.add_child(lbl("أقرب صاحب ليك: %s (%d/10 قلوب)"%[best,aff[best]],30,Vector2(vs.x/2-240,y),Color(1,1,1))); y+=60
	var epi:String={"كايتو":"كايتو وعدك إنكم تفضلوا أصحاب حتى بعد التخرج.","أياني":"أياني كتبتلك رسالة طويلة وقالتلك إنك أحسن حاجة حصلتلها السنة دي.","هاروتو":"هاروتو قالك: السنة الجاية أنا اللي هسبقك!","ساكورا":"ساكورا حطت ورقة ساكورا في كتابك عشان تفتكر السنة دي."}.get(best,"صحابك في الحي مش هينسوك.")
	app_layer.add_child(lbl(epi,24,Vector2(vs.x/2-300,y-4),Color(1,0.9,0.95))); y+=50
	for k in stats.keys(): if k!='الفلوس': app_layer.add_child(lbl("%s: %d"%[k,stats[k]],28,Vector2(vs.x/2-80,y),Color(1,1,1))); y+=44
	app_layer.add_child(lbl("ارجع واكمل سنة تانية!",26,Vector2(vs.x/2-120,y+10),Color(1,1,0.85)))
var outfit_i:=0
var owned:={0:true,1:true,2:true}
var ocost:={3:30,4:35,5:40}
var outfits:=[["يونيفورم المدرسة",Color(0.17,0.3,0.6),Color(0.17,0.3,0.6),Color(1,0.35,0.5)],["فستان الصيف",Color(0.3,0.8,0.7),Color(1,0.8,0.3),Color(0.3,0.8,0.7)],["كاجوال وردي",Color(0.35,0.4,0.6),Color(1,0.65,0.78),Color(1,1,1)],["ستايل أحمر",Color(0.15,0.15,0.2),Color(0.85,0.15,0.2),Color(1,0.9,0.4)],["أخضر هادي",Color(0.95,0.95,0.9),Color(0.4,0.75,0.5),Color(0.9,0.5,0.3)],["شتوي بنفسجي",Color(0.25,0.2,0.35),Color(0.55,0.35,0.8),Color(1,0.8,0.9)]]
func apply_outfit(i:int):
	outfit_i=i; var o=outfits[i]
	for mi in player.find_children("*","MeshInstance3D",true,false):
		var m=mi.material_override
		if m is ShaderMaterial and m.shader==cshader:
			if not m.has_meta("own"): m=m.duplicate(); m.set_meta("own",true); mi.material_override=m
			m.set_shader_parameter("p_top",Vector3(o[1].r,o[1].g,o[1].b)); m.set_shader_parameter("p_bot",Vector3(o[2].r,o[2].g,o[2].b)); m.set_shader_parameter("p_acc",Vector3(o[3].r,o[3].g,o[3].b))
func show_wardrobe():
	app_head("الدولاب",Color(0.75,0.6,0.3)); var vs:=avs()
	for i in range(outfits.size()):
		var ii:int=i
		var has:bool=owned.has(i)
		var tx:String=("✓ " if i==outfit_i else "")+outfits[i][0]
		if not has: tx+=" (%d فلوس)"%ocost[i]
		app_btn(tx,Vector2(vs.x/2-250+(i%2)*260,110+int(i/2)*90),Vector2(240,70),outfits[i][1].lightened(0.3) if has else Color(0.75,0.75,0.75),func():
			if owned.has(ii): apply_outfit(ii)
			elif stats['الفلوس']>=ocost[ii]: stats['الفلوس']-=ocost[ii]; owned[ii]=true; sfx('bong'); apply_outfit(ii)
			else: sfx('click')
			show_wardrobe())
	app_layer.add_child(lbl("اللبس الرمادي مقفول، اشتريه بالفلوس من المهام",24,Vector2(vs.x/2-130,400),Color(1,1,0.85)))
func show_rel():
	app_head("العلاقات",Color(0.85,0.5,0.65)); var vs:=avs(); var y:=100.0
	for nm in aff.keys():
		var v:int=aff[nm]
		var hs:=""
		for i in range(10): hs+=("♥" if i<v else "♡")
		app_layer.add_child(lbl("%s  —  %s"%[nm,rel_title(v)],34,Vector2(vs.x/2-250,y),Color(1,1,1)))
		app_layer.add_child(lbl(hs,40,Vector2(vs.x/2-250,y+50),Color(1,0.85,0.9)))
		y+=140
	app_layer.add_child(lbl("اتكلم معاهم كل يوم أو اديهم هدية من المخزون",24,Vector2(vs.x/2-230,y+10),Color(1,1,0.85)))
func gift_pick(nm:String):
	app_head("اختار هتهدي مين",Color(0.85,0.5,0.65)); var vs:=avs(); var y:=130.0
	for w in aff.keys():
		var ww:String=w
		app_btn(ww,Vector2(vs.x/2-200,y),Vector2(400,70),Color(1,0.9,0.95),func(): give_gift(nm,ww)); y+=90
func give_gift(nm:String,who:String):
	inv[nm]-=1; add_aff(who,3); sfx('bong'); show_inv()
func show_inv():
	app_head("المخزون",Color(0.45,0.55,0.8)); var vs:=avs(); var y:=90.0
	if inv.is_empty(): app_layer.add_child(lbl("المخزون فاضي. روح المتجر!",32,Vector2(vs.x/2-200,200)))
	for nm in inv.keys():
		if inv[nm]<=0: continue
		var it:Array=items[nm]; var n:String=nm
		app_btn("%s ×%d  (استخدم)"%[nm,inv[nm]],Vector2(vs.x/2-300,y),Vector2(600,64),Color(1,0.95,0.7),func(): (gift_pick(n) if n=="دبدوب هدية" else use_item(n))); y+=76
func use_item(nm:String):
	var it:Array=items[nm]; inv[nm]-=1; energy=clampi(energy+it[1],0,5); stats[it[2]]=clampi(stats[it[2]]+it[3],0,100); hearts.queue_redraw(); qadd('eat'); sfx('open'); show_inv()
func show_shop():
	app_head("المتجر",Color(0.85,0.5,0.65)); var vs:=avs(); var y:=90.0
	for nm in items.keys():
		var it:Array=items[nm]; var n:String=nm
		app_btn("%s  —  %d فلوس"%[nm,it[0]],Vector2(vs.x/2-300,y),Vector2(600,64),Color(1,0.95,0.7) if stats['الفلوس']>=it[0] else Color(0.8,0.8,0.8),func(): buy(n)); y+=76
func buy(nm:String):
	var it:Array=items[nm]
	if stats['الفلوس']<it[0]: sfx('click'); return
	stats['الفلوس']-=it[0]; inv[nm]=inv.get(nm,0)+1; qadd('buy'); sfx('bong'); show_shop()
const GFX_NAMES=["منخفض","متوسط","عالي","فوق العالي"]
var gfx_level:=1
var gfx_preset:=1
var gfx_cull:=[]
var gfx_lights:=[]
var gs:={}
const GFX_PRESETS:=[
	{"ol":0,"scale":0.6,"msaa":0,"sh":false,"shd":20.0,"fog":true,"glow":false,"npc":30.0,"prop":25.0,"lights":2,"cars":5,"petals":0,"tex":0,"far":110.0,"fps":30,"peds":2,"lodc":10.0},
	{"ol":1,"scale":0.75,"msaa":0,"sh":true,"shd":26.0,"fog":true,"glow":false,"npc":45.0,"prop":40.0,"lights":4,"cars":8,"petals":30,"tex":1,"far":160.0,"fps":60,"peds":4,"lodc":16.0},
	{"ol":2,"scale":0.9,"msaa":1,"sh":true,"shd":60.0,"fog":true,"glow":true,"npc":70.0,"prop":60.0,"lights":7,"cars":14,"petals":120,"tex":2,"far":240.0,"fps":60,"peds":6,"lodc":30.0},
	{"ol":2,"scale":1.0,"msaa":2,"sh":true,"shd":110.0,"fog":true,"glow":true,"npc":120.0,"prop":120.0,"lights":7,"cars":14,"petals":260,"tex":2,"far":330.0,"fps":60,"peds":6,"lodc":60.0}]
func gfx_name()->String:
	return GFX_NAMES[gfx_preset] if gfx_preset>=0 else "مخصص"
func gfx_set_preset(p:int):
	gfx_preset=p; gs=GFX_PRESETS[p].duplicate(); gfx_level=p
var gfx_auto:=true
var sky_nodes:=[]
var chunks:=[]
func gfx_save():
	ALSettings.gfx2_save(gs,gfx_preset,gfx_auto,fps_on)
var ctl_sens:=1.0
var ctl_invy:=false
var set_tab:=0
func gfx_load():
	var cl_:=ALSettings.ctl_load(); ctl_sens=float(cl_.sens); ctl_invy=bool(cl_.invy); cam_fp=bool(cl_.fp)
	var g:=ALSettings.gfx2_load()
	var phc:=ALSettings.phone_load(); ph_wp=int(phc.wp); ph_dark=bool(phc.dark)
	gfx_auto=g.auto; fps_on=g.fps
	# phones start on Low (30 fps cap, 60% scale); the desktop stays on Medium
	gfx_set_preset(0 if OS.has_feature('mobile') else 1)
	if g.has:
		var base:Dictionary=GFX_PRESETS[clampi(int(g.preset),0,3) if int(g.preset)>=0 else (0 if OS.has_feature('mobile') else 1)].duplicate()
		for k in g.s.keys():
			if base.has(k): base[k]=g.s[k]
		gs=base; gfx_preset=int(g.preset); gfx_level=clampi(int(gs.tex),0,2) if gfx_preset<0 else gfx_preset
func gfx_range(v:float)->float:
	return 0.0 if v>=120.0 else v
func apply_gfx():
	if gs.is_empty(): gfx_set_preset(1)
	var vp:=get_viewport(); var tx:=clampi(int(gs.tex),0,2); hq=(tx>=2)
	if gfx_preset<0: gfx_level=tx
	vp.scaling_3d_scale=clampf(float(gs.scale),0.5,1.0)
	apply_outlines()
	vp.msaa_3d=[Viewport.MSAA_DISABLED,Viewport.MSAA_2X,Viewport.MSAA_4X][clampi(int(gs.msaa),0,2)]
	vp.use_debanding=float(gs.scale)>=0.85
	vp.mesh_lod_threshold=[6.0,2.0,0.0][tx]
	Engine.max_fps=clampi(int(gs.fps),20,120)
	var far:float=float(gs.far)
	if sun:
		var shd:float=float(gs.shd)
		sun.shadow_enabled=bool(gs.sh)
		sun.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL if shd<=32.0 else (DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if shd<=70.0 else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS)
		sun.directional_shadow_max_distance=shd; sun.shadow_blur=clampf(shd/40.0,1.0,3.4)
		sun.directional_shadow_blend_splits=(shd>70.0); sun.shadow_bias=clampf(0.12-shd*0.0007,0.05,0.1)
	if env:
		env.glow_enabled=bool(gs.glow)
		env.glow_intensity=0.4; env.glow_bloom=0.08; env.glow_hdr_threshold=1.18
		env.fog_enabled=bool(gs.fog); env.fog_density=clampf(0.9/far,0.0028,0.009)
	if cam: cam.far=far
	if petals:
		petals.amount=maxi(1,int(gs.petals))
		petals.visible=(int(gs.petals)>0) and in_room==''
		if petals_gpu: petals_gpu.visible=(in_room=='' or petals.visible)
	for n in sky_nodes:
		if is_instance_valid(n):
			for mi in n.find_children('*','MeshInstance3D',true,false): (mi as MeshInstance3D).visibility_range_end=(0.0 if far>=320.0 else far*0.55)
	for n in chunks:
		if is_instance_valid(n): (n as MeshInstance3D).visibility_range_end=(0.0 if far>=320.0 else far*0.55)
	gfx_cull_apply()
	for i in range(cars.size()):
		if is_instance_valid(cars[i].n): cars[i].n.visible=(i<int(gs.cars))
	for i in range(peds.size()):
		var pr2=peds[i].d.root if peds[i].d is Dictionary else peds[i].d
		if is_instance_valid(pr2): (pr2 as Node3D).visible=(i<int(gs.peds))
	gfx_lights_tick()
# Distance culling for small loose meshes (props, NPCs, signs) and omni lights.
# Only meshes with no range set already (vehicle LODs, chunks, sky) are touched, and
# only objects under ~6 m: buildings and big ground pieces are never culled by distance.
func gfx_cull_build():
	gfx_cull=[]; gfx_lights=[]
	var vpt:=get_viewport(); var chars:={}; var roots:Array=[]
	for e in npcs:
		if is_instance_valid(e.n): roots.append(e.n)
	for e in peds:
		var r=e.d.root if e.d is Dictionary else e.d
		if is_instance_valid(r): roots.append(r)
	for root in roots:
		var ms:Array=(root as Node).find_children('*','MeshInstance3D',true,false); var surf:=0
		for m in ms:
			chars[m.get_instance_id()]=true
			if (m as MeshInstance3D).mesh: surf+=(m as MeshInstance3D).mesh.get_surface_count()
		if surf>=20:
			# detailed characters (many surfaces = many draw calls) are swapped for one cheap capsule when far away
			for m in ms: gfx_cull.append([m,3])
			var px:=MeshInstance3D.new(); var cm:=CapsuleMesh.new(); cm.radius=0.26; cm.height=1.6; px.mesh=cm; px.position=Vector3(0,0.85,0)
			var pm:=StandardMaterial3D.new(); pm.albedo_color=Color(0.55,0.5,0.62); pm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED; px.material_override=pm
			px.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; (root as Node3D).add_child(px); gfx_cull.append([px,4])
		else:
			for m in ms: gfx_cull.append([m,2])
	for m in find_children('*','MeshInstance3D',true,false):
		var mi:=m as MeshInstance3D
		if mi.mesh==null or mi.visibility_range_end>0.0 or mi.get_viewport()!=vpt or chars.has(mi.get_instance_id()): continue
		if player!=null and (mi==player or player.is_ancestor_of(mi)): continue
		var sz:=mi.get_aabb().size*mi.global_transform.basis.get_scale()
		var big:=maxf(sz.x,maxf(sz.y,sz.z))
		if big>=6.0: continue
		gfx_cull.append([mi,0 if big<2.0 else 1])
	for l in find_children('*','OmniLight3D',true,false): gfx_lights.append(l)
func gfx_cull_apply():
	if gs.is_empty(): return
	var npc_r:=gfx_range(float(gs.npc)); var pr:=float(gs.prop)
	var lo:=float(gs.lodc); lo=(0.0 if lo>=60.0 else lo)
	var hq_end:=npc_r
	if lo>0.0 and (npc_r==0.0 or lo<npc_r): hq_end=lo
	var rng:Array=[gfx_range(pr*0.7 if pr<120.0 else pr),gfx_range(pr*1.4 if pr<120.0 else pr),npc_r,hq_end]
	for e in gfx_cull:
		if not is_instance_valid(e[0]): continue
		var mi:=e[0] as MeshInstance3D
		if e[1]==4:
			mi.visible=(lo>0.0 and (npc_r==0.0 or lo<npc_r)); mi.visibility_range_begin=lo; mi.visibility_range_end=npc_r
		else: mi.visibility_range_end=rng[e[1]]
func gfx_lights_tick():
	if player==null or gs.is_empty(): return
	var pp:=player.global_position; var n:=int(gs.lights)
	var arr:=[]
	for l in gfx_lights:
		if is_instance_valid(l): arr.append([(l as OmniLight3D).global_position.distance_to(pp),l])
	arr.sort_custom(func(a,b): return a[0]<b[0])
	for i in range(arr.size()): (arr[i][1] as OmniLight3D).visible=(i<n and arr[i][0]<60.0)
func set_slider(label:String,val:float,lo:float,hi:float,stp:float,y:int,vs:Vector2,cb:Callable):
	var w:=vs.x-40.0
	var l:=lbl(label,22,Vector2(20,y),Color(1,1,1)); l.size=Vector2(w,34); l.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT; app_layer.add_child(l)
	var sl:=HSlider.new(); sl.min_value=lo; sl.max_value=hi; sl.step=stp; sl.value=val; sl.position=Vector2(20,y+38); sl.size=Vector2(w,32)
	sl.value_changed.connect(cb); app_layer.add_child(sl)
func set_note(t:String,y:int,vs:Vector2):
	var l:=lbl(t,20,Vector2(20,y),Color(1,1,1,0.9)); l.custom_minimum_size=Vector2(vs.x-40.0,0); l.size=Vector2(vs.x-40.0,300); l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; l.text_direction=Control.TEXT_DIRECTION_RTL; l.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT; app_layer.add_child(l)
var gx_state:Label=null
var gx_scroll:ScrollContainer=null
func set_view(fp:bool):
	cam_fp=fp; fp_pitch=0.0
	if player!=null: player.visible=not fp
	if cam!=null: cam.fov=(72.0 if fp else 55.0)
	if fp_btn!=null: fp_btn.text=("منظور: أول" if fp else "منظور: ثالث")
	ALSettings.ctl_save(ctl_sens,ctl_invy,cam_fp)
func gx_refresh():
	if gx_state: gx_state.text="الإعداد الحالي: "+gfx_name()
func gx_edit(k:String,v):
	gs[k]=v; gfx_preset=-1; fps_low=0; fps_note=''; apply_gfx(); gx_refresh()
func gx_toggle(box:Control,txt:String,key:String,w:float):
	var b:=app_btn(txt+": "+("شغال" if bool(gs[key]) else "مقفول"),Vector2(20,0),Vector2(w,52),Color(0.85,1,0.85) if bool(gs[key]) else Color(0.85,0.85,0.9),func(): gx_edit(key,not bool(gs[key])); gfx_save(); show_settings())
	app_layer.remove_child(b); b.custom_minimum_size=Vector2(w,52); box.add_child(b)
func gx_cycle(box:Control,txt:String,key:String,names:Array,w:float):
	var b:=app_btn(txt+": "+names[clampi(int(gs[key]),0,names.size()-1)],Vector2(20,0),Vector2(w,52),Color(1,0.95,0.7),func(): gx_edit(key,(int(gs[key])+1)%names.size()); gfx_save(); show_settings())
	app_layer.remove_child(b); b.custom_minimum_size=Vector2(w,52); box.add_child(b)
func gx_slider(box:Control,txt:String,key:String,lo:float,hi:float,stp:float,w:float,unit:String="",inf_at:float=-1.0,pct:=false):
	var v:=VBoxContainer.new(); v.custom_minimum_size=Vector2(w,76); v.add_theme_constant_override("separation",4)
	var l:=Label.new(); l.add_theme_font_override("font",ar); l.add_theme_font_size_override("font_size",21); l.add_theme_color_override("font_color",Color(1,1,1)); l.add_theme_color_override("font_outline_color",Color(0.15,0.1,0.25)); l.add_theme_constant_override("outline_size",6)
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT; l.text_direction=Control.TEXT_DIRECTION_RTL
	var fmt:=func(x:float)->String:
		if inf_at>0.0 and x>=inf_at: return txt+": بلا حد"
		return txt+": "+(str(int(round(x*100.0)))+"%" if pct else str(int(round(x)))+unit)
	l.text=fmt.call(float(gs[key])); v.add_child(l)
	var sl:=HSlider.new(); sl.min_value=lo; sl.max_value=hi; sl.step=stp; sl.value=float(gs[key]); sl.custom_minimum_size=Vector2(w-16,34)
	sl.value_changed.connect(func(x): l.text=fmt.call(x); gx_edit(key,(x if (stp<1.0 or key in ["shd","npc","prop","far","scale","lodc"]) else int(x))))
	sl.drag_ended.connect(func(_c): gfx_save())
	v.add_child(sl); box.add_child(v)
func show_gfx_tab(vs:Vector2,y0:int,w:float):
	var pw:=w/4.0
	for i in range(4):
		var pi:int=i
		var pb:=app_btn(GFX_NAMES[i],Vector2(vs.x-20.0-pw*float(i+1)+3.0,y0),Vector2(pw-6.0,52),Color(1,0.9,0.5) if gfx_preset==i else Color(0.85,0.85,0.95),func(): gfx_set_preset(pi); fps_low=0; fps_note=''; apply_gfx(); gfx_save(); show_settings())
		pb.add_theme_font_size_override("font_size",18)
	gx_state=lbl("الإعداد الحالي: "+gfx_name(),22,Vector2(20,y0+62),Color(1,0.95,0.7)); gx_state.size=Vector2(w,34); gx_state.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT; app_layer.add_child(gx_state)
	var top:=y0+106; var bot:=int(vs.y)-76
	var sc:=ScrollContainer.new(); sc.position=Vector2(20,top); sc.size=Vector2(w,bot-top); sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; sc.clip_contents=true; app_layer.add_child(sc); gx_scroll=sc
	var box:=VBoxContainer.new(); box.add_theme_constant_override("separation",14); sc.add_child(box)
	var bw:=w-20.0
	gx_slider(box,"حد الإطارات (قد تحدده الشاشة)","fps",20.0,120.0,5.0,bw," fps")
	gx_slider(box,"دقة الرسم","scale",0.5,1.0,0.05,bw,"",-1.0,true)
	gx_cycle(box,"التنعيم MSAA","msaa",["مقفول","2x","4x"],bw)
	gx_toggle(box,"الظلال","sh",bw)
	gx_slider(box,"مسافة الظلال","shd",10.0,120.0,5.0,bw," م")
	gx_toggle(box,"الضباب","fog",bw)
	gx_toggle(box,"الإضاءة المتوهجة (Bloom)","glow",bw)
	gx_slider(box,"مدى الرؤية","far",80.0,330.0,10.0,bw," م")
	gx_slider(box,"مسافة ظهور الشخصيات","npc",20.0,120.0,5.0,bw," م",120.0)
	gx_slider(box,"مسافة ظهور الأغراض","prop",20.0,120.0,5.0,bw," م",120.0)
	gx_slider(box,"عدد الإضاءات","lights",0.0,7.0,1.0,bw)
	gx_slider(box,"عدد المركبات","cars",0.0,14.0,1.0,bw)
	gx_slider(box,"عدد المارة","peds",0.0,6.0,1.0,bw)
	gx_slider(box,"تبسيط الشخصيات البعيدة من","lodc",5.0,60.0,5.0,bw," م",60.0)
	gx_slider(box,"جزيئات الورد","petals",0.0,260.0,10.0,bw)
	gx_cycle(box,"جودة الخامات","tex",["منخفضة","متوسطة","عالية"],bw)
	var ab:=app_btn("تخفيض تلقائي لو بطيء: "+("شغال" if gfx_auto else "مقفول"),Vector2(20,0),Vector2(bw,52),Color(0.85,1,0.85),func(): gfx_auto=not gfx_auto; gfx_save(); show_settings())
	app_layer.remove_child(ab); ab.custom_minimum_size=Vector2(bw,52); box.add_child(ab)
	var nt:=Label.new(); nt.text="لو عدّلت أي حاجة الإعداد يبقى مخصص، والتخفيض التلقائي بيشتغل بس مع الإعدادات الجاهزة.\nالتغييرات بتتحفظ وبتفضل بعد ما تقفل اللعبة."; nt.add_theme_font_override("font",ar); nt.add_theme_font_size_override("font_size",17); nt.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; nt.custom_minimum_size=Vector2(bw,70); nt.text_direction=Control.TEXT_DIRECTION_RTL; nt.add_theme_color_override("font_color",Color(1,1,1,0.85)); box.add_child(nt)
	var hw:=(w-10.0)*0.5
	app_btn("▼ لتحت",Vector2(20,bot+10),Vector2(hw,52),Color(0.85,0.85,0.95),func(): sc.scroll_vertical+=240)
	app_btn("▲ لفوق",Vector2(30.0+hw,bot+10),Vector2(hw,52),Color(0.85,0.85,0.95),func(): sc.scroll_vertical-=240)
func show_settings():
	app_head("الإعدادات",Color(0.55,0.5,0.75)); var vs:=avs()
	var tabs:=["عام","الجرافيك","الشكل","الصوت","التحكم","عن"]
	var tw:=(vs.x-40.0)/6.0
	for i in range(6):
		var ti:int=i
		var tb:=app_btn(tabs[i],Vector2(vs.x-20.0-tw*float(i+1)+4.0,124),Vector2(tw-8.0,52),Color(1,0.85,0.5) if i==set_tab else Color(0.85,0.85,0.95),func(): set_tab=ti; show_settings())
		tb.add_theme_font_size_override("font_size",17)
	var w:=vs.x-40.0
	var y0:=204
	if set_tab==0:
		app_btn("عداد الإطارات: "+("شغال" if fps_on else "مقفول"),Vector2(20,y0),Vector2(w,56),Color(0.8,0.95,1),func(): fps_on=not fps_on; fps_lbl.visible=fps_on; gfx_save(); show_settings())
		set_note("اللغة: العربية\n(الإنجليزي واليابانية لسه مش جاهزين)",y0+80,vs)
		app_btn("لعبة جديدة (يمسح التقدم)",Vector2(20,y0+190),Vector2(w,56),Color(1,0.75,0.75),func(): ALSave.erase(); get_tree().reload_current_scene())
	elif set_tab==1:
		show_gfx_tab(vs,y0,w)
	elif set_tab==2:
		app_btn("الوضع: "+("داكن" if ph_dark else "فاتح"),Vector2(20,y0),Vector2(w,56),Color(0.85,0.85,1),func(): ph_dark=not ph_dark; phone_prefs_save(); phone_apply_theme(); show_settings())
		set_note("خلفية التليفون",y0+76,vs)
		var cw:=(w-12.0)/3.0
		for wi in range(6):
			var wk:int=wi
			var wb:=TextureButton.new(); wb.texture_normal=wp_tex(wk); wb.ignore_texture_size=true; wb.stretch_mode=TextureButton.STRETCH_SCALE
			wb.size=Vector2(cw-6.0,104); wb.position=Vector2(12.0+float(wi%3)*cw,y0+118.0+float(wi/3)*132.0)
			wb.pressed.connect(func(): ph_wp=wk; phone_prefs_save(); phone_apply_theme(); show_settings()); app_layer.add_child(wb)
			var fr:=Panel.new(); var fs:=StyleBoxFlat.new(); fs.bg_color=Color(0,0,0,0); fs.set_border_width_all(5 if wk==ph_wp else 2); fs.border_color=Color(1,0.9,0.4) if wk==ph_wp else Color(1,1,1,0.5); fs.set_corner_radius_all(8)
			fr.add_theme_stylebox_override("panel",fs); fr.size=wb.size; fr.position=wb.position; fr.mouse_filter=Control.MOUSE_FILTER_IGNORE; app_layer.add_child(fr)
			var nl:=lbl(WP_NAMES[wk],14,wb.position+Vector2(0,106),Color(1,1,1)); nl.size=Vector2(cw-6.0,20); nl.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; nl.clip_text=true; app_layer.add_child(nl)
	elif set_tab==3:
		app_btn("الصوت: "+("شغال" if snd_on else "مقفول"),Vector2(20,y0),Vector2(w,56),Color(1,0.95,0.7),func(): snd_on=not snd_on; AudioServer.set_bus_mute(0,not snd_on); show_settings())
		var names_ar={"Music":"الموسيقى","Ambience":"الأجواء","SFX":"المؤثرات"}
		var yy:=y0+76
		for k in ["Music","Ambience","SFX"]:
			var kk:String=k
			set_slider(names_ar[k],vols[k],0.0,1.0,0.05,yy,vs,func(v): vols[kk]=v; apply_vol(kk); save_vols())
			yy+=84
	elif set_tab==4:
		set_slider("حساسية الكاميرا",ctl_sens,0.4,2.5,0.1,y0,vs,func(v): ctl_sens=v; ALSettings.ctl_save(ctl_sens,ctl_invy,cam_fp))
		app_btn("قلب اتجاه الكاميرا: "+("شغال" if ctl_invy else "مقفول"),Vector2(20,y0+96),Vector2(w,56),Color(0.85,1,0.85),func(): ctl_invy=not ctl_invy; ALSettings.ctl_save(ctl_sens,ctl_invy,cam_fp); show_settings())
		app_btn("منظور اللعب: "+("أول (من عيون الشخصية)" if cam_fp else "ثالث (من ورا الشخصية)"),Vector2(20,y0+166),Vector2(w,56),Color(1,0.95,0.7),func(): set_view(not cam_fp); show_settings())
		set_note("المشي: اسحب الدائرة على اليسار.\nالكاميرا: اسحب في أي مكان على اليمين.",y0+240,vs)
	else:
		set_note("Anime Life - حياة في طوكيو\n\nشكر وتقدير (كله مجاني):\nالشخصيات: VRoid Project / pixiv (CC0)\nالسيارات والمباني والصوت: Kenney (CC0)\nواجهات الشوارع اليابانية: 3DAssets.dev Izakaya Alley (CC0)\nمباني الأفق: Assets by Kobo Assets\nموسيقى المطر: WAFU Sound Works Vol.31 (ذكاء اصطناعي + تعديل بشري)\nالسما: Poly Haven – Belfast Sunset (CC0)",y0-10,vs)
# audio
var mus:AudioStreamPlayer; var amb:AudioStreamPlayer; var sfxp:Array=[]; var sfx_i:=0; var snd:={}
var foot_t:=0.0
var vols:={"Music":0.8,"Ambience":0.8,"SFX":0.8}
func setup_buses():
	vols=ALSettings.vol_load(vols)
	for k in vols.keys():
		if AudioServer.get_bus_index(k)<0:
			AudioServer.add_bus(); AudioServer.set_bus_name(AudioServer.bus_count-1,k)
		apply_vol(k)
func apply_vol(k:String):
	var i:=AudioServer.get_bus_index(k)
	AudioServer.set_bus_volume_db(i,linear_to_db(maxf(vols[k],0.0001))); AudioServer.set_bus_mute(i,vols[k]<=0.01)
func save_vols():
	ALSettings.vol_save(vols)
func build_audio():
	setup_buses()
	for n in ["music_street","music_cafe","music_rain","amb_cafe","amb_street","foot","bong","click1","click2","open","horn"]:
		if not ResourceLoader.exists("res://audio/%s.ogg"%n): continue
		var st=load("res://audio/%s.ogg"%n)
		if st==null: continue
		if n.begins_with("music") or n.begins_with("amb"): st.loop=true
		snd[n]=st
	mus=AudioStreamPlayer.new(); mus.volume_db=-13; mus.bus="Music"; add_child(mus); amb=AudioStreamPlayer.new(); amb.volume_db=-17; amb.bus="Ambience"; add_child(amb)
	for i in range(4):
		var p:=AudioStreamPlayer.new(); p.volume_db=-6; p.bus="SFX"; add_child(p); sfxp.append(p)
	var rst=load("res://audio/rain.ogg") if ResourceLoader.exists("res://audio/rain.ogg") else null
	if rst:
		rst.loop=true; rain_p=AudioStreamPlayer.new(); rain_p.stream=rst; rain_p.bus="Ambience"; rain_p.volume_db=-16; rain_p.autoplay=true; rain_p.stream_paused=true; add_child(rain_p)
	var fst=load("res://audio/fountain.ogg") if ResourceLoader.exists("res://audio/fountain.ogg") else null
	if fst:
		fst.loop=true; var fp:=AudioStreamPlayer3D.new(); fp.stream=fst; fp.position=Vector3(34.5,1.0,-10.5); fp.unit_size=5.0; fp.max_distance=32.0; fp.volume_db=-4; fp.bus="Ambience"; fp.autoplay=true; add_child(fp)
	play_bg('street')
func play_bg(kind:String):
	if snd.is_empty(): return
	var mk="music_cafe" if kind=='cafe' else ("music_rain" if (rain_on and snd.has("music_rain")) else "music_street"); var ak="amb_cafe" if kind=='cafe' else "amb_street"
	if mus.stream!=snd.get(mk): mus.stream=snd.get(mk); mus.play()
	if amb.stream!=snd.get(ak): amb.stream=snd.get(ak); amb.play()
func sfx(n:String,pitch:=1.0):
	if snd.is_empty(): return
	var key={"click":"click1","blip":"click2","foot":"foot","bong":"bong","open":"open"}.get(n,n)
	var p:AudioStreamPlayer=sfxp[sfx_i]; sfx_i=(sfx_i+1)%sfxp.size(); p.stream=snd.get(key); p.pitch_scale=pitch; p.play()

var sub_panel:PanelContainer=null
var sub_lbl:Label=null
func subtitle(t:String,secs:=3.0):
	if sub_panel==null:
		sub_panel=PanelContainer.new(); var sb:=StyleBoxFlat.new(); sb.bg_color=Color(0.1,0.08,0.2,0.82); sb.set_corner_radius_all(16); sb.set_border_width_all(2); sb.border_color=Color(1,0.75,0.88)
		sb.content_margin_left=28; sb.content_margin_right=28; sb.content_margin_top=10; sb.content_margin_bottom=12; sub_panel.add_theme_stylebox_override("panel",sb)
		sub_lbl=Label.new(); sub_lbl.add_theme_font_override("font",ar); sub_lbl.add_theme_font_size_override("font_size",32); sub_lbl.add_theme_color_override("font_color",Color(1,1,1)); sub_lbl.text_direction=Control.TEXT_DIRECTION_RTL; sub_lbl.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		sub_panel.add_child(sub_lbl); sub_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE; sub_lbl.mouse_filter=Control.MOUSE_FILTER_IGNORE; ui.add_child(sub_panel); sub_panel.visible=false
	sub_lbl.text=t; sub_panel.visible=true; bench_t=secs
	var vs:=get_viewport().get_visible_rect().size
	sub_panel.size=Vector2.ZERO; sub_panel.reset_size(); sub_panel.position=Vector2((vs.x-sub_panel.size.x)*0.5,vs.y-sub_panel.size.y-24.0)
	sub_t=secs
var sub_t:=0.0
func player_say(t:String):
	subtitle(t,3.5)

var zone_base:={}
const ZONE_KINDS:=['nagasaki','okinawa','hiroshima','sendai','osaka','shinjuku','kyoto']
func zone_night_factor(h:float)->float:
	# 0 = full day, 1 = full night, smooth dusk 17-20 and dawn 5-7
	if h>=7.0 and h<17.0: return 0.0
	if h>=17.0 and h<20.0: return (h-17.0)/3.0
	if h>=20.0 or h<5.0: return 1.0
	return 1.0-(h-5.0)/2.0
func apply_zone_tod(h:float):
	# City zones keep their own base look (set in enter_room); time of day is blended on top.
	var b:Dictionary=zone_base[in_room]
	var nf:=zone_night_factor(h)
	var night_am:=Color(0.5,0.55,0.85); var night_sc:=Color(0.5,0.55,0.95)
	var tw:=create_tween().set_parallel(true)
	tw.tween_property(sun,"light_color",(b.sc as Color).lerp(night_sc,nf),1.0)
	tw.tween_property(sun,"light_energy",lerpf(b.se,0.3,nf),1.0)
	tw.tween_property(env,"ambient_light_color",(b.am as Color).lerp(night_am,nf),1.0)
	tw.tween_property(env,"ambient_light_energy",lerpf(b.ae,0.42,nf),1.0)
	tw.tween_property(env,"background_energy_multiplier",lerpf(0.95,0.16,nf),1.0)
	RenderingServer.global_shader_parameter_set('night',1.0 if nf>0.7 else (0.5 if nf>0.3 else 0.0))

func apply_tod(dt:float):
	if rain_p!=null: rain_p.stream_paused=(in_room!='' or not rain_on)
	if rain!=null and player!=null: rain.position=player.position+Vector3(0,8,0)
	if in_room!='' and not zone_base.has(in_room): return
	env_t-=dt
	if env_t>0: return
	env_t=1.0
	var h:=fmod(hud_min/60.0,24.0)
	if in_room!='':
		apply_zone_tod(h); return
	var sc:Color; var se:float; var am:Color; var ae:float; var fog:Color
	if h>=6 and h<11: sc=Color(1,0.8,0.55); se=0.8; am=Color(0.62,0.74,1.0); ae=0.38; fog=Color(0.82,0.88,1.0)
	elif h>=11 and h<16: sc=Color(1,0.9,0.7); se=0.78; am=Color(0.7,0.8,1.0); ae=0.38; fog=Color(0.86,0.93,1)
	elif h>=16 and h<19.5: sc=Color(1,0.62,0.38); se=0.75; am=Color(1,0.78,0.72); ae=0.5; fog=Color(1,0.82,0.7)
	else: sc=Color(0.5,0.55,0.95); se=0.35; am=Color(0.5,0.55,0.85); ae=0.42; fog=Color(0.35,0.4,0.6)
	if h>=6 and h<11: set_sky("morning")
	elif h>=11 and h<16: set_sky("noon")
	elif h>=16 and h<19.5: set_sky("dusk")
	else: set_sky("night")
	var dday:=int(hud_min/1440.0)
	if dday!=last_dday:
		if last_dday>=0 and mode=='play' and in_room=='': player_say("يوم جديد: يوم %d"%(dday+1))
		last_dday=dday
	var rainy:bool=(dday%5==2 and h>=13.0 and h<19.0 and int(dday/7)%4!=3) or ('rain' in OS.get_cmdline_user_args())
	if rain==null:
		rain=CPUParticles3D.new(); rain.amount=260; rain.lifetime=0.8; rain.emission_shape=CPUParticles3D.EMISSION_SHAPE_BOX; rain.emission_box_extents=Vector3(12,0.5,12)
		rain.direction=Vector3(0.1,-1,0); rain.spread=2.0; rain.initial_velocity_min=16.0; rain.initial_velocity_max=19.0; rain.gravity=Vector3(0,-6,0)
		var qm:=QuadMesh.new(); qm.size=Vector2(0.02,0.55); var rm:=StandardMaterial3D.new(); rm.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED; rm.albedo_color=Color(0.85,0.92,1.0,0.55); rm.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA; rm.billboard_mode=BaseMaterial3D.BILLBOARD_PARTICLES; rm.disable_fog=true
		qm.material=rm; rain.mesh=qm; rain.local_coords=false; rain.emitting=false; add_child(rain)
	if rainy and not rain_on and mode=='play' and in_room=='': player_say('بدأت تمطر... الجو حلو النهاردة')
	rain.emitting=rainy; var was_rain:=rain_on; rain_on=rainy
	if was_rain!=rainy and in_room=='': play_bg('street')
	if rainy: sc=sc.darkened(0.25); am=am.darkened(0.15)
	var day:=int(hud_min/1440.0); var si:=int(day/7)%4
	var tint:Color=[Color(1,0.97,1),Color(1,1,0.94),Color(1,0.93,0.86),Color(0.92,0.96,1.04)][si]
	var tw:=create_tween().set_parallel(true)
	tw.tween_property(sun,"light_color",sc*tint,1.0); tw.tween_property(sun,"light_energy",se,1.0)
	var misty:bool=(dday%4==1 and h>=6.0 and h<10.0) or ('mist' in OS.get_cmdline_user_args())
	tw.tween_property(env,"fog_density",0.03 if misty else (0.014 if rainy else 0.005),1.5)
	var bgm:float=0.95 if (h>=6 and h<16) else (0.7 if (h>=16 and h<19.5) else 0.16)
	tw.tween_property(env,"background_energy_multiplier",bgm,1.0)
	RenderingServer.global_shader_parameter_set('night',1.0 if bgm<0.3 else (0.5 if bgm<0.8 else 0.0))
	tw.tween_property(env,"ambient_light_color",am*tint,1.0); tw.tween_property(env,"ambient_light_energy",ae,1.0); tw.tween_property(env,"fog_light_color",fog,1.0)
	if si!=season_i:
		season_i=si; RenderingServer.global_shader_parameter_set('snow',1.0 if si==3 else 0.0)
		var pc:Color=[Color(1,0.78,0.88),Color(0.8,1,0.7),Color(1,0.62,0.25),Color(1,1,1)][si]
		(petals.mesh.material as StandardMaterial3D).albedo_color=pc
		var tc:Color=[Color(1,0.78,0.88),Color(0.5,0.85,0.42),Color(1,0.55,0.2),Color(0.96,0.98,1.0)][si]
		if tree_mat: (tree_mat as ShaderMaterial).set_shader_parameter("accent",Vector3(tc.srgb_to_linear().r,tc.srgb_to_linear().g,tc.srgb_to_linear().b))

func spawn_petals():
	var p:=GPUParticles3D.new(); p.amount=120; p.lifetime=7.0; p.preprocess=7.0
	p.visibility_aabb=AABB(Vector3(-20,-12,-40),Vector3(40,24,45))
	var pm:=ParticleProcessMaterial.new()
	pm.emission_shape=ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents=Vector3(11,0.5,14)
	pm.direction=Vector3(0.3,-1,0); pm.spread=15.0; pm.initial_velocity_min=0.5; pm.initial_velocity_max=1.1
	pm.gravity=Vector3(0.25,-0.35,0); pm.angular_velocity_min=-120; pm.angular_velocity_max=120
	pm.turbulence_enabled=true; pm.turbulence_noise_strength=0.8; pm.turbulence_noise_scale=2.0
	pm.scale_min=0.6; pm.scale_max=1.3
	p.process_material=pm
	var q:=QuadMesh.new(); q.size=Vector2(0.09,0.06)
	var m:=StandardMaterial3D.new(); m.albedo_color=Color(1.0,0.72,0.84); m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED; m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.emission_enabled=true; m.emission=Color(1.0,0.7,0.85); m.emission_energy_multiplier=0.5
	q.material=m; p.draw_pass_1=q
	p.position=Vector3(0,5,-19); cam.add_child(p); petals_gpu=p

var world_layer:Control; var wi_name:Label; var wi_jp:Label; var wi_desc:Label; var wi_stats:Label; var wi_enter:Button; var wi_note:Label; var wi_sel:=0
const WCITIES=[
	["طوكيو","東京",Vector2(0.50,0.36),true,"أكبر مدن اليابان. شيبويا والشارع والمدرسة والبيت.","السكان: 37 مليون\nالمناطق: 9 (شيبويا مفتوحة)",1,["12500","02:45"]],
	["كيوتو","京都",Vector2(0.39,0.47),true,"مدينة المعابد والأضرحة. نسخة أولى صغيرة: شارع المعبد وبوابات توري وبجودا.","نسخة أولى صغيرة (مش المدينة كاملة)",10,["14200","02:15"]],
	["أوساكا","大阪",Vector2(0.34,0.60),true,"مدينة الأكل والملاهي. نسخة أولى صغيرة: شارع القناة بالنيون.","نسخة أولى صغيرة (مش المدينة كاملة)",5,["15000","02:30"]],
	["هيروشيما","広島",Vector2(0.28,0.73),true,"مدينة السلام والجزر. نسخة أولى صغيرة: ساحل وبوابة توري عائمة.","نسخة أولى صغيرة (مش المدينة كاملة)",15,["19500","04:00"]],
	["سينداي","仙台",Vector2(0.55,0.20),true,"مدينة الأشجار. نسخة أولى صغيرة: شارع كبير بأشجار الزلكوفا.","نسخة أولى صغيرة (مش المدينة كاملة)",20,["11000","01:30"]],
	["أوكيناوا","沖縄",Vector2(0.46,0.86),true,"جزر وشواطئ. نسخة أولى صغيرة: شاطئ بنخيل ومحلات.","نسخة أولى صغيرة (مش المدينة كاملة)",25,["18000","03:00"]],
	["ناغاساكي","長崎",Vector2(0.27,0.84),true,"مدينة الميناء والتلال. نسخة أولى صغيرة: ميناء وكوبري أحمر ومنازل على التل.","نسخة أولى صغيرة (مش المدينة كاملة)",18,["19000","04:30"]],
]
const WDIST=[
	["شينجوكو","新宿",Vector2(0.26,0.25),1,true,"مركز تسوق ومكاتب وحياة ليلية. اختبار مباني: شارع واحد بالليل."],
	["شيبويا","渋谷",Vector2(0.38,0.47),1,true,"الحي المفتوح دلوقتي: الشارع والمدرسة والبيت والمحلات."],
	["أساكوسا","浅草",Vector2(0.59,0.24),5,false,"معابد وأسواق قديمة. هتتفتح بعدين."],
	["إكيبوكورو","池袋",Vector2(0.23,0.60),5,false,"تسوق وأنمي. هتتفتح بعدين."],
	["أكيهابارا","秋葉原",Vector2(0.48,0.42),5,false,"إلكترونيات وأنمي وألعاب. هتتفتح بعدين."],
	["أوداييبا","お台場",Vector2(0.70,0.60),8,false,"ترفيه على الخليج. هتتفتح بعدين."],
	["ميجورو","目黒",Vector2(0.30,0.78),3,false,"حي هادي بحدائق. هتتفتح بعدين."],
	["تايتو","台東",Vector2(0.55,0.65),5,false,"متاحف وحدائق. هتتفتح بعدين."],
	["كوتو","江東",Vector2(0.66,0.42),8,false,"مصانع وبحر. هتتفتح بعدين."],
]
const WTRAVEL=[["قطار شينكانسن",1.0,"fast"],["قطار عادي",0.45,"slow"],["طيران داخلي",1.45,"air"],["عبّارة بحرية",0.3,"ferry"]]
var loc_lbl:Label; var mv_filter:=0; var mv_you:=false; var mv:Control; var mv_size:Vector2; var mv_zoom:=1.0; var mv_pan:=Vector2.ZERO; var mv_bg:Texture2D; var mv_lbl:Label; var mv_drag:=false; var mv_moved:=0.0; var district_note:Label; var district_layer:Control; var wd_name:Label; var wd_desc:Label; var wd_go:Button; var wd_sel:=1
var wi_travel_sel:=0; var wi_card:Label; var wi_money:Label; var wi_energy:Label; var wi_time:Label; var wi_weather:Label
var mf_cache:Font=null
func mf()->Font:
	if mf_cache==null:
		var fv:=FontVariation.new(); fv.base_font=load("res://fonts/cairo.ttf"); fv.variation_embolden=0.6; mf_cache=fv
	return mf_cache
func wpanel(pos:Vector2,size:Vector2)->Panel:
	var pn:=Panel.new(); pn.size=size; pn.position=pos
	var ps:=StyleBoxFlat.new(); ps.bg_color=Color(0.08,0.12,0.25,0.93); ps.set_corner_radius_all(16); ps.border_color=Color(0.4,0.7,0.9); ps.set_border_width_all(3); pn.add_theme_stylebox_override("panel",ps); return pn
func wbtn(txt:String,size:Vector2,pos:Vector2,fs:int,col:Color)->Button:
	var b:=Button.new(); b.text=txt; b.size=size; b.position=pos; b.clip_text=true; b.add_theme_font_override("font",mf()); b.add_theme_font_size_override("font_size",fs)
	var sb:=StyleBoxFlat.new(); sb.bg_color=col; sb.set_corner_radius_all(12); sb.border_color=Color(1,1,1); sb.set_border_width_all(2)
	for st in ["normal","hover","pressed","disabled"]: b.add_theme_stylebox_override(st,sb)
	return b
func wl(txt:String,fs:int,pos:Vector2,w:float,col:Color,h:=0.0)->Label:
	var l:=lbl(txt,fs,pos,col); l.add_theme_font_override("font",mf()); l.add_theme_constant_override("line_spacing",-12); l.size.x=w; l.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT; l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if h>0.0: l.size.y=h
	l.add_theme_constant_override("outline_size",0); return l
func build_worldmap(vs:Vector2):
	world_layer=Control.new(); world_layer.size=vs; world_layer.visible=false; map_layer.add_child(world_layer)
	var bg:=TextureRect.new(); bg.texture=img_tex("res://art/world.jpg"); bg.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; bg.size=vs; world_layer.add_child(bg)
	var H:=vs.y-64.0; var lw:=vs.x*0.19; var rx:=vs.x*0.72; var rw:=vs.x*0.275
	var pts:=[]
	for c in WCITIES: pts.append(c[2]*vs)
	for pr in [[0,1],[1,2],[2,3],[0,4],[2,5]]:
		var ln:=Line2D.new(); ln.width=5.0; ln.default_color=Color(1,1,1,0.9); ln.add_point(pts[pr[0]]); ln.add_point(pts[pr[1]]); world_layer.add_child(ln)
	world_layer.add_child(lbl("خريطة العالم",34,Vector2(vs.x*0.45-90,6),Color(1,0.9,0.5)))
	# left: player card
	var lp:=wpanel(Vector2(10,60),Vector2(lw,H*0.5)); world_layer.add_child(lp)
	world_layer.add_child(wl("هاروتو",30,Vector2(18,70),lw-16,Color(1,1,1)))
	wi_money=wl("",22,Vector2(18,120),lw-16,Color(1,0.9,0.5)); world_layer.add_child(wi_money)
	wi_energy=wl("",22,Vector2(18,160),lw-16,Color(1,0.7,0.8)); world_layer.add_child(wi_energy)
	wi_time=wl("",26,Vector2(18,215),lw-16,Color(1,1,1)); world_layer.add_child(wi_time)
	wi_weather=wl("",22,Vector2(18,260),lw-16,Color(0.8,0.9,1)); world_layer.add_child(wi_weather)
	var lg:=wpanel(Vector2(10,H*0.5+70),Vector2(lw,H*0.3)); world_layer.add_child(lg)
	world_layer.add_child(wl("دليل الخريطة",22,Vector2(18,H*0.5+78),lw-16,Color(1,0.9,0.5)))
	world_layer.add_child(wl("مفتوحة: أحمر\nمقفلة: أزرق\nخط أبيض: خط قطار\nالمستوى = الموصى به",18,Vector2(18,H*0.5+110),lw-16,Color(0.9,0.95,1)))
	for i in range(WCITIES.size()):
		var c=WCITIES[i]
		var b:=wbtn(c[0]+"  "+str(c[6])+"+",Vector2(160,42),pts[i]-Vector2(80,21),22,(Color(0.95,0.35,0.4) if c[3] else Color(0.25,0.3,0.45)))
		b.pressed.connect(func(): world_select(i)); world_layer.add_child(b)
	# right: city info
	world_layer.add_child(wpanel(Vector2(rx,10),Vector2(rw,H*0.5)))
	wi_name=wl("",34,Vector2(rx+10,16),rw-20,Color(1,1,1)); world_layer.add_child(wi_name)
	wi_jp=wl("",26,Vector2(rx+10,62),rw-20,Color(1,0.85,0.4)); wi_jp.add_theme_font_override("font",load("res://fonts/jp.ttf")); world_layer.add_child(wi_jp)
	wi_desc=wl("",19,Vector2(rx+10,104),rw-20,Color(0.9,0.95,1),70.0); world_layer.add_child(wi_desc)
	wi_stats=wl("",19,Vector2(rx+10,160),rw-20,Color(0.8,0.9,1),70.0); world_layer.add_child(wi_stats)
	wi_enter=wbtn("",Vector2(rw-20,46),Vector2(rx+10,H*0.5-44),24,Color(0.2,0.5,0.45)); wi_enter.pressed.connect(world_enter); world_layer.add_child(wi_enter)
	# right: travel card
	world_layer.add_child(wpanel(Vector2(rx,H*0.5+20),Vector2(rw,H*0.5-12)))
	world_layer.add_child(wl("وسائل السفر (من طوكيو)",21,Vector2(rx+10,H*0.5+26),rw-20,Color(1,0.9,0.5)))
	for k in range(4):
		var tb:=wbtn("",Vector2(rw-20,32),Vector2(rx+10,H*0.5+64+k*37),18,Color(0.2,0.28,0.45)); tb.name="tr"+str(k)
		tb.pressed.connect(func(): wi_travel_sel=k; world_select(wi_sel)); world_layer.add_child(tb)
	wi_note=wl("",17,Vector2(rx+10,H*0.5+212),rw-20,Color(1,0.8,0.5),50.0); world_layer.add_child(wi_note)
	var wback:=wbtn("رجوع",Vector2(140,46),Vector2(10,8),24,Color(0.1,0.15,0.3)); wback.pressed.connect(func(): world_layer.visible=false); world_layer.add_child(wback)
	build_districts(vs)
	build_nav(world_layer,vs)
	world_select(0)
func world_select(i:int):
	wi_sel=i; var c=WCITIES[i]
	wi_name.text=c[0]; wi_jp.text=c[1]; wi_desc.text=c[4]; wi_stats.text=c[5]+"\nالمستوى الموصى به: "+str(c[6])+"+"
	wi_enter.text=("استكشاف المدينة" if c[3] else "مقفلة"); wi_enter.disabled=not c[3]
	for k in range(4):
		var t=WTRAVEL[k]; var tb:Button=world_layer.get_node("tr"+str(k))
		var cost:=int(float(c[7][0])*(t[1] if k!=0 else 1.0)); var mins:=(int(c[7][1].split(":")[0])*60+int(c[7][1].split(":")[1]))
		if k==1: mins=int(mins*2.0)
		elif k==2: mins=int(mins*0.5)
		elif k==3: mins=int(mins*3.0)
		tb.text="%s  %02d:%02d  ¥%d"%[t[0],mins/60,mins%60,cost]
	wi_note.text=("السفر الفعلي لسه تحت التطوير. الأسعار والأوقات للعرض بس." if i>0 else "")
func world_refresh():
	wi_money.text="الفلوس: "+str(int(stats['الفلوس']))
	wi_energy.text="الطاقة: "+str(energy)+" / 5"
	var h:=int(fmod(hud_min,1440.0)/60.0); var m:=int(fmod(hud_min,60.0))
	wi_time.text="%02d:%02d"%[h,m]
	wi_weather.text=("الطقس: مطر" if rain_on else "الطقس: صافي")
func world_enter():
	if not WCITIES[wi_sel][3]: return
	if wi_sel==6:
		world_layer.visible=false; map_layer.visible=false; mode='play'; phone_layer.visible=false; phone_layer.position.y=0; enter_room('nagasaki'); return
	if wi_sel==5:
		world_layer.visible=false; map_layer.visible=false; mode='play'; phone_layer.visible=false; phone_layer.position.y=0; enter_room('okinawa'); return
	if wi_sel==3:
		world_layer.visible=false; map_layer.visible=false; mode='play'; phone_layer.visible=false; phone_layer.position.y=0; enter_room('hiroshima'); return
	if wi_sel==4:
		world_layer.visible=false; map_layer.visible=false; mode='play'; phone_layer.visible=false; phone_layer.position.y=0; enter_room('sendai'); return
	if wi_sel==2:
		world_layer.visible=false; map_layer.visible=false; mode='play'; phone_layer.visible=false; phone_layer.position.y=0; enter_room('osaka'); return
	if wi_sel==1:
		world_layer.visible=false; map_layer.visible=false; mode='play'; phone_layer.visible=false; phone_layer.position.y=0; enter_room('kyoto'); return
	district_layer.visible=true; district_select(1)
func build_districts(vs:Vector2):
	district_layer=Control.new(); district_layer.size=vs; district_layer.visible=false; world_layer.add_child(district_layer)
	var bg:=TextureRect.new(); bg.texture=img_tex("res://art/tokyo.jpg"); bg.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; bg.size=vs; district_layer.add_child(bg)
	var H:=vs.y-64.0; var rx:=vs.x*0.72; var rw:=vs.x*0.275
	district_layer.add_child(lbl("خريطة طوكيو: الأحياء",32,Vector2(vs.x*0.35-150,6),Color(1,0.9,0.5)))
	mv_size=Vector2(rx-20,H-54); mv_zoom=1.0; mv_pan=Vector2.ZERO; mv_bg=img_tex("res://art/tokyo.jpg")
	mv=Control.new(); mv.position=Vector2(10,48); mv.size=mv_size; mv.clip_contents=true; mv.mouse_filter=Control.MOUSE_FILTER_STOP
	mv.draw.connect(mv_draw); mv.gui_input.connect(mv_input); district_layer.add_child(mv)
	var zb=[["+",1.35],["-",1/1.35],["الكل",0.0]]
	for k in range(3):
		var zbt:=wbtn(zb[k][0],Vector2(54,44),Vector2(rx-84,60+k*50),24,Color(0.12,0.18,0.35)); var f=zb[k][1]
		zbt.pressed.connect(func(): mv_zoom_to(f)); district_layer.add_child(zbt)
	var fl=[["الكل",0],["أكل",1],["تسوق",2],["دراسة",3],["مواصلات",4]]
	for k in range(5):
		var fb:=wbtn(fl[k][0],Vector2(84,34),Vector2(20+k*90,54),17,Color(0.12,0.18,0.35)); var fv=fl[k][1]
		fb.pressed.connect(func(): mv_filter=fv; mv.queue_redraw()); district_layer.add_child(fb)
	var lb:=wbtn("موقعي",Vector2(84,34),Vector2(20,94),17,Color(0.2,0.5,0.45)); lb.pressed.connect(mv_locate); district_layer.add_child(lb)
	mv_lbl=wl("",16,Vector2(20,H-8),300,Color(1,1,0.8)); district_layer.add_child(mv_lbl)
	district_layer.add_child(wpanel(Vector2(rx,6),Vector2(rw,H*0.33)))
	wd_name=wl("",30,Vector2(rx+10,10),rw-20,Color(1,1,1)); district_layer.add_child(wd_name)
	wd_desc=wl("",17,Vector2(rx+10,52),rw-20,Color(0.9,0.95,1),H*0.18); district_layer.add_child(wd_desc)
	wd_go=wbtn("",Vector2(rw-20,40),Vector2(rx+10,H*0.33-42),22,Color(0.2,0.5,0.45)); wd_go.pressed.connect(district_go); district_layer.add_child(wd_go)
	# landmarks
	var y1:=H*0.33+12
	district_layer.add_child(wpanel(Vector2(rx,y1),Vector2(rw,H*0.2)))
	district_layer.add_child(wl("المعالم (لقطات من اللعبة)",16,Vector2(rx+8,y1+2),rw-16,Color(1,0.9,0.5)))
	var tw:=(rw-32)/3.0
	var nms:Array=["شارع شيبويا","الكافيه","الشارع"]
	for k in range(3):
		var cx:=rx+8+k*(tw+8); var ch:=H*0.2-34
		var fr:=Panel.new(); fr.position=Vector2(cx,y1+26); fr.size=Vector2(tw,ch)
		var fs:=StyleBoxFlat.new(); fs.bg_color=Color(0.05,0.08,0.18); fs.set_corner_radius_all(8); fs.border_color=Color(0.55,0.8,0.95); fs.set_border_width_all(2); fr.add_theme_stylebox_override("panel",fs); district_layer.add_child(fr)
		var t:=TextureRect.new(); t.texture=img_tex("res://art/lm"+str(k+1)+".png"); t.expand_mode=TextureRect.EXPAND_IGNORE_SIZE; t.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED; t.size=Vector2(tw-6,ch-24); t.position=Vector2(cx+3,y1+29); district_layer.add_child(t)
		var cl:=wl(nms[k],13,Vector2(cx,y1+26+ch-22),tw,Color(1,1,1)); cl.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER; cl.autowrap_mode=TextServer.AUTOWRAP_OFF; cl.clip_text=true; cl.size.y=20; district_layer.add_child(cl)
	# activities
	var y2:=y1+H*0.2+8
	district_layer.add_child(wpanel(Vector2(rx,y2),Vector2(rw,H*0.2)))
	district_layer.add_child(wl("الأنشطة المتاحة",17,Vector2(rx+8,y2+2),rw-16,Color(1,0.9,0.5)))
	var acts=["تصوير","تسوق","شغل","دراسة","مهرجانات","كاراوكي","رياضة","المزيد"]
	var aw:=(rw-16-18)/4.0
	for k in range(8):
		var ab:=wbtn(acts[k],Vector2(aw,(H*0.2-36)/2.0-4),Vector2(rx+8+(k%4)*(aw+6),y2+28+int(k/4)*((H*0.2-36)/2.0)),14,Color(0.2,0.28,0.45))
		ab.pressed.connect(func(): district_note.text="النشاط ده جاي بعدين (للعرض بس)."); district_layer.add_child(ab)
	# news
	var y3:=y2+H*0.2+8
	district_layer.add_child(wpanel(Vector2(rx,y3),Vector2(rw,H-y3+6)))
	district_layer.add_child(wl("أخبار المدينة (للعرض)",17,Vector2(rx+8,y3+2),rw-16,Color(1,0.9,0.5)))
	district_layer.add_child(wl("مهرجان الأضواء قريباً في أساكوسا",14,Vector2(rx+8,y3+26),rw-16,Color(0.9,0.95,1),H-y3-30))
	district_note=wl("",14,Vector2(rx+8,y3+H-y3-26),rw-16,Color(1,0.8,0.5),30.0); district_layer.add_child(district_note)
	var back:=wbtn("رجوع للعالم",Vector2(190,44),Vector2(10,8),22,Color(0.1,0.15,0.3)); back.pressed.connect(func(): district_layer.visible=false); district_layer.add_child(back)
	build_nav(district_layer,vs)
func build_nav(par:Control,vs:Vector2):
	var nb:=wpanel(Vector2(0,vs.y-58),Vector2(vs.x,58)); par.add_child(nb)
	var items=[["الرئيسية",-1],["خريطة العالم",-2],["المهام",7],["الهاتف",-3],["الحقيبة",1],["العلاقات",5],["العقارات",-4],["المتجر",2],["الإعدادات",4]]
	var bw:=(vs.x-20)/9.0
	for k in range(9):
		var it=items[k]
		var b:=wbtn(it[0],Vector2(bw-6,44),Vector2(10+k*bw,vs.y-51),17,(Color(0.2,0.5,0.6) if it[1]==-2 else Color(0.12,0.18,0.35)))
		b.pressed.connect(func(): nav_go(it[1])); par.add_child(b)
func nav_go(k:int):
	if k==-2: district_layer.visible=false; return
	if k==-4: wi_note.text="العقارات جاية بعدين."; district_note.text="العقارات جاية بعدين."; return
	district_layer.visible=false; world_layer.visible=false; map_layer.visible=false; mode='play'; phone_layer.visible=false; phone_layer.position.y=0
	if k==-1: return
	open_phone()
	if k>=0: open_app(k)
func district_select(i:int):
	wd_sel=i; var d=WDIST[i]
	wd_name.text=d[0]; wd_desc.text=d[5]+"\nالمستوى الموصى به: "+str(d[3])+"+ (للعرض)"
	wd_go.text=("انتقال إلى الحي" if d[4] else "مقفل"); wd_go.disabled=not d[4]
func district_go():
	if not WDIST[wd_sel][4]: return
	district_layer.visible=false; world_layer.visible=false; map_layer.visible=false; mode='play'; phone_layer.visible=false; phone_layer.position.y=0
	if wd_sel==0: enter_room('shinjuku')


func street_dressing():
	# close-range street dressing: potted plants, crates, bins and A-boards against the shopfronts.
	# batched with the rest of the street, so it costs nothing until you are near it.
	var pot_c:=[Color(0.74,0.48,0.36),Color(0.52,0.44,0.4),Color(0.82,0.64,0.46),Color(0.62,0.66,0.7)]
	var leaf_c:=[Color(0.26,0.6,0.32),Color(0.34,0.68,0.36),Color(0.22,0.52,0.38),Color(0.3,0.64,0.42)]
	var crate_c:=[Color(0.66,0.5,0.32),Color(0.58,0.44,0.3),Color(0.72,0.58,0.38)]
	var rng:=RandomNumberGenerator.new(); rng.seed=4477
	for i in range(10):
		for side in ([] if i==4 or i==5 else ([-1] if i==1 or i==2 else [-1,1])):
			var z0:float=-float(i)*9.5+4.0
			var x:float=side*9.55
			var pick:=rng.randi()%3
			var z:float=z0+2.2
			if pick==0:
				# three pots in a row
				for k in range(3):
					var pc:Color=pot_c[(i+k)%pot_c.size()]
					box(self,Vector3(0.42,0.5,0.42),pc,Vector3(x,0.47,z+k*0.62),false)
					mesh(self,ALUtil.sph(0.3),leaf_c[(i+k)%leaf_c.size()],Vector3(x,0.82,z+k*0.62),false,0.0)
			elif pick==1:
				# crates stacked by the door
				box(self,Vector3(0.62,0.5,0.62),crate_c[i%crate_c.size()],Vector3(x,0.47,z),false)
				box(self,Vector3(0.58,0.44,0.58),crate_c[(i+1)%crate_c.size()],Vector3(x,0.94,z+0.04),false)
				box(self,Vector3(0.5,0.4,0.5),crate_c[(i+2)%crate_c.size()],Vector3(x+0.06,1.36,z-0.02),false)
			else:
				# recycling bin and a standing menu board
				var bin_m:=CylinderMesh.new(); bin_m.top_radius=0.26; bin_m.bottom_radius=0.22; bin_m.height=0.85; bin_m.radial_segments=12
				mesh(self,bin_m,Color(0.3,0.42,0.34),Vector3(x,0.64,z),false)
				box(self,Vector3(0.06,1.05,0.62),Color(0.92,0.9,0.84),Vector3(x-side*0.35,0.74,z+1.5),false)
				box(self,Vector3(0.02,0.5,0.5),[Color(0.95,0.85,0.55),Color(0.85,0.9,0.95),Color(0.95,0.8,0.82)][i%3],Vector3(x-side*0.39,0.82,z+1.5),false)

var tw_cache:={}
# Textured world-projected material. nm="" for albedo only; normal map only on gfx_level>=2.
func tex_mat(al:String,nm:String,tile:float,tint:=Color(1,1,1))->Material:
	var key:=al+nm+str(tile)+str(tint)
	if tw_cache.has(key): return tw_cache[key]
	var p:="res://textures/"+al+"_alb.jpg"
	if not ResourceLoader.exists(p): return null
	var m:=ShaderMaterial.new(); m.shader=load("res://toon_world.gdshader")
	m.set_shader_parameter("tex",load(p)); m.set_shader_parameter("tile_m",tile); m.set_shader_parameter("tint",tint)
	var np:="res://textures/"+nm+"_nml.png"
	if nm!="" and gfx_level>=2 and ResourceLoader.exists(np):
		m.set_shader_parameter("nml",load(np)); m.set_shader_parameter("use_nml",true)
	tw_cache[key]=m
	return m
func wall_mat(c:Color,i:int)->Material:
	var k:=i%4
	var al:="wall_plaster"; var tile:=4.0; var tint:=Color(minf(c.r*1.12,1.0),minf(c.g*1.12,1.0),minf(c.b*1.12,1.0))
	if k==0: al="wall_brick"; tile=3.0; tint=Color(0.92,0.9,0.9)
	elif k==1: al="wall_tile_white"; tile=3.0
	var key:="wall"+al+str(tint)
	if tw_cache.has(key): return tw_cache[key]
	var m=tex_mat(al,"",tile,tint)
	if m==null: return null
	var mm:=(m as ShaderMaterial).duplicate() as ShaderMaterial
	if not no_outline:
		var o:=ShaderMaterial.new(); o.shader=outl; o.set_shader_parameter("thickness",0.04); mm.next_pass=o; reg_outl(mm,o,"w")
	tw_cache[key]=mm
	return mm
func wbox(g:Node,size:Vector3,pos:Vector3,c:Color,i:int):
	var wm:Material=wall_mat(c,i)
	if wm==null: box(g,size,c,pos); return
	var b:=MeshInstance3D.new(); var bm:=BoxMesh.new(); bm.size=size; b.mesh=bm; b.material_override=wm; b.position=pos; g.add_child(b)
func tbox(size:Vector3,pos:Vector3,al:String,nm:String,tile:float,fallback:Color,tint:=Color(1,1,1)):
	var tm:Material=tex_mat(al,nm,tile,tint)
	if tm==null: box(self,size,fallback,pos,false); return
	var b:=MeshInstance3D.new(); var bm:=BoxMesh.new(); bm.size=size; b.mesh=bm; b.material_override=tm; b.position=pos; add_child(b)
# Hotaru food/street batch 2: bins, mailboxes and cones on the sidewalks. Models face -Z, so ry 90 turns the front to the street on the right side, -90 on the left.
func street_props2():
	var spots:=[["trash_bin",8.7,-11.0],["mailbox_jp",8.7,-37.0],["trash_bin",8.7,-61.0],["traffic_cone",8.0,-47.0],["traffic_cone",8.0,-47.7],["mailbox_jp",8.7,-83.0],
		["mailbox_jp",-8.7,-17.0],["trash_bin",-8.7,-43.0],["trash_bin",-8.7,-71.0],["traffic_cone",-8.0,-91.0],["traffic_cone",-8.0,-91.7]]
	for sp in spots:
		if ResourceLoader.exists("res://props/"+sp[0]+".glb"):
			var rx:float=sp[1]
			pglb(sp[0],Vector3(rx,0.22,sp[2]),90.0 if rx>0.0 else -90.0,Color(1,1,1),Color(1,1,1),1.2)
func street_pets():
	# Hotaru street cats and a parked bicycle on the sidewalks (files in props/, guarded for clean builds)
	var eyes:=Color(0.75,1.0,0.55)
	var spots:=[["cat_calico_loaf",Vector3(7.4,0.22,-14.0),90.0],["cat_orange_sit",Vector3(-7.4,0.22,-26.0),-90.0],["cat_black_walk",Vector3(6.4,0.22,-34.0),80.0],["cat_grey_sit",Vector3(-7.2,0.22,-58.0),-100.0],["bicycle",Vector3(8.2,0.22,-24.0),0.0]]
	for sp in spots:
		if ResourceLoader.exists("res://props/"+sp[0]+".glb"): pglb(sp[0],sp[1],sp[2],Color(1,1,1),eyes)
func street_details():
	var asph:=Color(0.2,0.2,0.23); var wh:=Color(0.95,0.95,0.92); var yl:=Color(0.95,0.78,0.15)
	tbox(Vector3(8.6,0.012,118),Vector3(0,0.012,-53),"road_asphalt","",6.0,asph,Color(1.15,1.15,1.15))
	# edge lines and dashed center line
	for sx in [-4.0,4.0]: box(self,Vector3(0.14,0.014,118),wh,Vector3(sx,0.03,-53),false)
	var z:=3.0
	while z>-110.0:
		var near:=false
		for c in range(4):
			if absf(z-(-c*36.0-9.5))<5.0: near=true
		if not near: box(self,Vector3(0.18,0.014,2.0),yl,Vector3(0,0.03,z),false)
		z-=4.0
	# curbs and sidewalk tile grid
	for sx in [-1,1]:
		box(self,Vector3(0.35,0.2,118),Color(0.72,0.72,0.74),Vector3(sx*4.6,0.1,-53),false)
		if tex_mat("sidewalk_tile","sidewalk_tile",1.6)==null:
			box(self,Vector3(4.2,0.04,118),Color(0.62,0.6,0.62),Vector3(sx*6.9,0.2,-53),false)
			var k:=0.0
			while k>-112.0:
				box(self,Vector3(4.2,0.05,0.06),Color(0.46,0.45,0.48),Vector3(sx*6.9,0.22,k),false)
				k-=1.6
			for xx in [-1.0,1.0]:
				box(self,Vector3(0.05,0.05,118),Color(0.46,0.45,0.48),Vector3(sx*6.9+xx*1.0,0.22,-53),false)
		else:
			tbox(Vector3(4.2,0.04,118),Vector3(sx*6.9,0.2,-53),"sidewalk_tile","sidewalk_tile",1.6,Color(0.62,0.6,0.62))
		# tactile yellow guide strip along curb
		box(self,Vector3(0.5,0.05,118),yl,Vector3(sx*5.0,0.23,-53),false)
	# crosswalks wider and tactile pads
	for c in range(4):
		var zc:=-c*36.0-6
		for sx in [-1,1]: box(self,Vector3(1.0,0.05,6.2),yl,Vector3(sx*5.4,0.23,zc-3.5),false)
	# manholes, drains, patches
	for i in range(9):
		var zz:=-float(i)*13.0-4.0
		box(self,Vector3(0.9,0.015,0.9),Color(0.12,0.12,0.14),Vector3(-1.5+float(i%3)*1.5,0.04,zz),false)
		box(self,Vector3(0.7,0.016,0.7),Color(0.3,0.3,0.33),Vector3(-1.5+float(i%3)*1.5,0.045,zz),false)
		box(self,Vector3(0.6,0.03,0.12),Color(0.1,0.1,0.12),Vector3(3.9,0.04,zz-5),false)
		box(self,Vector3(2.4,0.012,1.6),Color(0.15,0.15,0.18),Vector3(-2.2+float((i*5)%4),0.03,zz-8.0),false)
	# bollards and signs
	for i in range(0,10):
		var zz:=-float(i)*11.0+2
		for sx in [-1,1]:
			var b:=MeshInstance3D.new(); var cm:=CylinderMesh.new(); cm.top_radius=0.1; cm.bottom_radius=0.1; cm.height=0.75; b.mesh=cm
			var bm:=StandardMaterial3D.new(); bm.albedo_color=Color(0.85,0.85,0.88); b.material_override=bm; b.position=Vector3(sx*4.75,0.55,zz); add_child(b)
	for i in range(1,8,2):
		var zz:=-float(i)*14.0
		box(self,Vector3(0.1,2.4,0.1),Color(0.6,0.6,0.64),Vector3(8.4,1.4,zz),false)
		box(self,Vector3(0.75,0.75,0.06),Color(0.15,0.4,0.85),Vector3(8.4,2.8,zz),false)
		box(self,Vector3(0.45,0.1,0.07),Color(1,1,1),Vector3(8.4,2.8,zz),false)


func mv_clamp():
	mv_zoom=clampf(mv_zoom,1.0,4.0)
	mv_pan.x=clampf(mv_pan.x,mv_size.x-mv_size.x*mv_zoom,0.0); mv_pan.y=clampf(mv_pan.y,mv_size.y-mv_size.y*mv_zoom,0.0)
func mv_zoom_to(f:float):
	var c:=mv_size*0.5; var base:=(c-mv_pan)/mv_zoom
	if f==0.0: mv_zoom=1.0
	else: mv_zoom=mv_zoom*f
	mv_zoom=clampf(mv_zoom,1.0,4.0); mv_pan=c-base*mv_zoom; mv_clamp(); mv.queue_redraw()
func mv_input(e:InputEvent):
	if e is InputEventMouseButton:
		if e.button_index==MOUSE_BUTTON_WHEEL_UP and e.pressed: mv_zoom_to(1.2)
		elif e.button_index==MOUSE_BUTTON_WHEEL_DOWN and e.pressed: mv_zoom_to(1/1.2)
		elif e.button_index==MOUSE_BUTTON_LEFT:
			if e.pressed: mv_drag=true; mv_moved=0.0
			else:
				mv_drag=false
				if mv_moved<10.0:
					var best:=-1; var bd:=60.0
					for i in range(WDIST.size()):
						var p:Vector2=WDIST[i][2]*mv_size*mv_zoom+mv_pan
						var dd:=p.distance_to(e.position)
						if dd<bd: bd=dd; best=i
					if best>=0: district_select(best)
	elif e is InputEventMouseMotion and mv_drag:
		mv_pan+=e.relative; mv_moved+=e.relative.length(); mv_clamp(); mv.queue_redraw()
	elif e is InputEventMagnifyGesture: mv_zoom_to(e.factor)
func mv_draw():
	var z:=mv_zoom; var F:=mf()
	mv.draw_texture_rect(mv_bg,Rect2(mv_pan,mv_size*z),false)
	mv.draw_rect(Rect2(mv_pan,mv_size*z),Color(0.03,0.05,0.12,clampf((z-1.5)*0.18,0.0,0.45)))
	var lod:="الحي" if z<1.7 else ("الشوارع" if z<2.5 else "المباني")
	if mv_lbl: mv_lbl.text="التكبير: x"+str(snappedf(z,0.1))+"  ("+lod+")"
	var R:=70.0
	for i in range(WDIST.size()):
		var d=WDIST[i]; var c:Vector2=d[2]*mv_size*z+mv_pan; var r:=R*z
		if c.x<-r-80 or c.x>mv_size.x+r+80 or c.y<-r-80 or c.y>mv_size.y+r+80: continue
		var open:bool=d[4]
		if z>=1.7:
			var sp:=20.0*z; var n:=int(R*2/20.0)
			mv.draw_rect(Rect2(c-Vector2(r,r),Vector2(r,r)*2),Color(0.15,0.17,0.24,0.8 if open else 0.45))
			if z>=2.5:
				for gx in range(n):
					for gy in range(n):
						var rg:=RandomNumberGenerator.new(); rg.seed=i*7919+gx*131+gy
						var o:=Vector2(gx,gy)*sp+c-Vector2(r,r)+Vector2(4,4)*z
						var bw:=sp-8.0*z; var h:=rg.randf()
						var col:=Color.from_hsv(rg.randf_range(0.0,0.12)+(0.55 if h>0.6 else 0.0),0.25,rg.randf_range(0.75,0.95),0.95 if open else 0.55)
						if h<0.12: col=Color(0.35,0.6,0.35,0.9)
						mv.draw_rect(Rect2(o,Vector2(bw,bw)),col)
						if z>=3.2 and h>0.12: mv.draw_rect(Rect2(o+Vector2(bw*0.15,bw*0.15),Vector2(bw*0.7,bw*0.22)),Color(1,1,1,0.45))
			for g in range(n+1):
				var k:=-r+g*sp
				mv.draw_line(c+Vector2(k,-r),c+Vector2(k,r),Color(0.8,0.82,0.9,0.9),maxf(2.0,3.0*z*0.5))
				mv.draw_line(c+Vector2(-r,k),c+Vector2(r,k),Color(0.8,0.82,0.9,0.9),maxf(2.0,3.0*z*0.5))
		if z>=2.5: mv_icons(i,c,r,z,20.0*z,int(R*2/20.0),open)
		if i==1 and z>=1.7: mv_shibuya(c,r,z)
		var sel:=(i==wd_sel)
		var txt:String=str(i+1)+"  "+d[0]+"  "+str(d[3])+"+"
		var fs:=16 if z<2.0 else 20
		var sz:=F.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs)
		var pill:=Rect2(c-Vector2(sz.x*0.5+10,sz.y*0.5+4),sz+Vector2(20,8))
		mv.draw_rect(pill,(Color(0.95,0.35,0.4) if open else Color(0.2,0.28,0.45)),true)
		mv.draw_rect(pill,(Color(1,1,0.6) if sel else Color(1,1,1,0.85)),false,2.0 if not sel else 4.0)
		mv.draw_string(F,Vector2(pill.position.x+10,pill.position.y+sz.y-2),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color(1,1,1))
		if i==1 and mv_you:
			var yp:=c+Vector2(0,-pill.size.y-14)
			mv.draw_circle(yp,13,Color(1,1,1)); mv.draw_circle(yp,9,Color(0.2,0.55,1.0))
			var yt:="أنت هنا"; var ys:=F.get_string_size(yt,HORIZONTAL_ALIGNMENT_LEFT,-1,16)
			mv.draw_rect(Rect2(yp+Vector2(-ys.x*0.5-5,-ys.y-24),ys+Vector2(10,4)),Color(0.2,0.55,1.0)); mv.draw_string(F,yp+Vector2(-ys.x*0.5,-24),yt,HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color(1,1,1))

const MV_CATS=[["كافيه",1,Color(0.75,0.5,0.3)],["مطعم",1,Color(0.95,0.5,0.2)],["متجر",2,Color(0.3,0.6,0.95)],["كونبيني",2,Color(0.3,0.8,0.6)],["مدرسة",3,Color(0.95,0.85,0.25)],["مكتبة",3,Color(0.65,0.5,0.9)],["محطة",4,Color(0.95,0.3,0.35)],["موقف",4,Color(0.6,0.65,0.75)]]
func mv_locate():
	mv_you=true; mv_zoom=3.0; var c:Vector2=WDIST[1][2]*mv_size*3.0; mv_pan=mv_size*0.5-c; mv_clamp(); mv_district_sel(1); mv.queue_redraw()
func mv_district_sel(i:int): district_select(i)
func mv_icons(i:int,c:Vector2,r:float,z:float,sp:float,n:int,open:bool):
	var F:=mf()
	for gx in range(n):
		for gy in range(n):
			var rg:=RandomNumberGenerator.new(); rg.seed=i*7919+gx*131+gy
			var h:=rg.randf()
			if h<0.12 or h>0.55: continue
			var cat=MV_CATS[rg.randi()%MV_CATS.size()]
			if mv_filter!=0 and cat[1]!=mv_filter: continue
			var p:=c-Vector2(r,r)+Vector2(gx+0.5,gy+0.5)*sp
			var rad:=7.0+z*1.6
			mv.draw_circle(p,rad+2,Color(1,1,1,0.95)); mv.draw_circle(p,rad,cat[2] if open else cat[2].darkened(0.4))
			mv_glyph(cat[0],p,rad)
			if z>=3.4:
				var sz:=F.get_string_size(cat[0],HORIZONTAL_ALIGNMENT_LEFT,-1,14)
				mv.draw_rect(Rect2(p+Vector2(-sz.x*0.5-3,rad+3),sz+Vector2(6,2)),Color(0,0,0,0.65))
				mv.draw_string(F,p+Vector2(-sz.x*0.5,rad+3+sz.y-3),cat[0],HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color(1,1,1))

func mv_you_draw():
	pass

func mv_glyph(nm:String,p:Vector2,r:float):
	var w:=Color(1,1,1); var u:=r*0.45
	match nm:
		"كافيه":
			mv.draw_rect(Rect2(p+Vector2(-u,-u*0.6),Vector2(u*1.6,u*1.4)),w); mv.draw_arc(p+Vector2(u*0.75,u*0.1),u*0.5,-1.5,1.5,8,w,1.6)
		"مطعم":
			mv.draw_line(p+Vector2(-u*0.5,-u),p+Vector2(-u*0.5,u),w,2.0); mv.draw_line(p+Vector2(u*0.5,-u),p+Vector2(u*0.5,u),w,2.0); mv.draw_line(p+Vector2(-u*0.9,-u),p+Vector2(-u*0.1,-u),w,2.0)
		"متجر":
			mv.draw_colored_polygon(PackedVector2Array([p+Vector2(-u,-u*0.3),p+Vector2(u,-u*0.3),p+Vector2(u*0.8,u),p+Vector2(-u*0.8,u)]),w); mv.draw_arc(p+Vector2(0,-u*0.3),u*0.5,PI,TAU,8,w,1.6)
		"كونبيني":
			mv.draw_rect(Rect2(p+Vector2(-u,-u*0.7),Vector2(u*2,u*1.6)),w); mv.draw_rect(Rect2(p+Vector2(-u,-u*0.7),Vector2(u*2,u*0.5)),Color(0.9,0.2,0.3))
		"مدرسة":
			mv.draw_colored_polygon(PackedVector2Array([p+Vector2(-u*1.1,-u*0.1),p+Vector2(0,-u*1.1),p+Vector2(u*1.1,-u*0.1)]),w); mv.draw_rect(Rect2(p+Vector2(-u*0.8,-u*0.1),Vector2(u*1.6,u*1.1)),w)
		"مكتبة":
			mv.draw_rect(Rect2(p+Vector2(-u,-u*0.8),Vector2(u*0.9,u*1.6)),w); mv.draw_rect(Rect2(p+Vector2(u*0.1,-u*0.8),Vector2(u*0.9,u*1.6)),w.darkened(0.15))
		"محطة":
			mv.draw_rect(Rect2(p+Vector2(-u*0.8,-u),Vector2(u*1.6,u*1.6)),w); mv.draw_circle(p+Vector2(-u*0.4,u*0.9),u*0.25,w); mv.draw_circle(p+Vector2(u*0.4,u*0.9),u*0.25,w)
		_:
			mv.draw_rect(Rect2(p+Vector2(-u*0.7,-u),Vector2(u*0.4,u*2)),w); mv.draw_circle(p+Vector2(u*0.2,-u*0.3),u*0.6,w)

func mv_shibuya(c:Vector2,r:float,z:float):
	var sp:=20.0*z; var o:=c-Vector2(r,r)
	# rail line along the south side with sleepers
	var ry:=o.y+sp*5.0; var rl:=Vector2(o.x-sp,ry); var rr:=Vector2(o.x+r*2+sp,ry)
	mv.draw_line(rl,rr,Color(0.1,0.1,0.12),maxf(10.0,3.6*z)); mv.draw_line(rl,rr,Color(0.9,0.9,0.95),maxf(3.0,1.2*z))
	if z>=2.5:
		var k:=0.0
		while k<r*2+2*sp:
			mv.draw_line(Vector2(o.x-sp+k,ry-3.0*z*0.6),Vector2(o.x-sp+k,ry+3.0*z*0.6),Color(0.35,0.3,0.25),2.0); k+=sp*0.18
	# park block (cells 1-2 x 1-2) with trees and pond
	var pr:=Rect2(o+Vector2(sp*1.0,sp*1.0),Vector2(sp*2.0,sp*2.0))
	if z>=2.5:
		mv.draw_rect(pr,Color(0.3,0.62,0.32)); mv.draw_circle(pr.position+pr.size*0.62,sp*0.38,Color(0.35,0.65,0.9)); mv.draw_arc(pr.position+pr.size*0.62,sp*0.38,0,TAU,24,Color(1,1,1,0.7),2.0)
		for t in range(7):
			var tp:=pr.position+Vector2(fposmod(t*0.37+0.15,1.0)*pr.size.x,fposmod(t*0.53+0.1,1.0)*pr.size.y*0.6)
			mv.draw_circle(tp,sp*0.12,Color(0.16,0.45,0.22)); mv.draw_circle(tp+Vector2(-1,-1),sp*0.07,Color(0.3,0.7,0.35))
	# scramble crossing at the middle intersection: zebra on 4 sides plus diagonals
	var X:=o+Vector2(sp*5.0,sp*2.0)
	if z>=1.7:
		var w:=maxf(1.5,0.5*z)
		mv.draw_rect(Rect2(X-Vector2(sp*1.15,sp*1.15),Vector2(sp*2.3,sp*2.3)),Color(0.08,0.08,0.1,0.92))
		for side in range(4):
			for q in range(-3,4):
				var d:=Vector2(1,0).rotated(side*PI*0.5); var nrm:=Vector2(-d.y,d.x)
				var base:=X+d*sp*0.7+nrm*q*sp*0.2
				mv.draw_line(base,base+d*sp*0.75,Color(1,1,1,0.95),w*1.6)
		mv.draw_line(X+Vector2(-sp*0.6,-sp*0.6),X+Vector2(sp*0.6,sp*0.6),Color(1,1,1,0.6),w*0.8)
		mv.draw_line(X+Vector2(-sp*0.6,sp*0.6),X+Vector2(sp*0.6,-sp*0.6),Color(1,1,1,0.6),w*0.8)
	if z>=2.5:
		var F:=mf(); var tx:="تقاطع شيبويا"; var tsz:=F.get_string_size(tx,HORIZONTAL_ALIGNMENT_LEFT,-1,15)
		mv.draw_rect(Rect2(X+Vector2(-tsz.x*0.5-4,-sp*1.5),tsz+Vector2(8,2)),Color(0,0,0,0.7)); mv.draw_string(F,X+Vector2(-tsz.x*0.5,-sp*1.5+tsz.y-3),tx,HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color(1,1,1))
		tx="الحديقة"; tsz=F.get_string_size(tx,HORIZONTAL_ALIGNMENT_LEFT,-1,15)
		mv.draw_rect(Rect2(pr.position+Vector2(pr.size.x*0.5-tsz.x*0.5-4,pr.size.y*0.1),tsz+Vector2(8,2)),Color(0,0,0,0.6)); mv.draw_string(F,pr.position+Vector2(pr.size.x*0.5-tsz.x*0.5,pr.size.y*0.1+tsz.y-3),tx,HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color(1,1,1))


func kb(o:Vector3,sz:Vector3,c:Color,p:Vector3,rotz:=0.0):
	var n:=box(self,sz,c,o+p+Vector3(0,sz.y/2,0)); return n
func kyoto_torii(o:Vector3,z:float):
	var red:=Color(0.85,0.15,0.1); var blk:=Color(0.1,0.08,0.08)
	for sx in [-1,1]:
		var cy:=CylinderMesh.new(); cy.top_radius=0.2; cy.bottom_radius=0.24; cy.height=4.4; cy.radial_segments=10
		mesh(self,cy,red,o+Vector3(sx*2.3,2.2,z),true,0.03); solids.append([Vector2(o.x+sx*2.3,o.z+z),0.4])
	kb(o,Vector3(6.6,0.3,0.45),blk,Vector3(0,4.4,z)); kb(o,Vector3(6.2,0.16,0.5),red,Vector3(0,4.2,z)); kb(o,Vector3(5.2,0.22,0.3),red,Vector3(0,3.5,z))
	kb(o,Vector3(0.5,0.7,0.12),Color(0.12,0.1,0.1),Vector3(0,3.55,z+0.1))
func kyoto_tree(o:Vector3,x:float,z:float,i:int):
	var cy:=CylinderMesh.new(); cy.top_radius=0.14; cy.bottom_radius=0.22; cy.height=1.8; cy.radial_segments=8
	mesh(self,cy,Color(0.35,0.22,0.15),o+Vector3(x,0.9,z))
	var cols:=[Color(0.9,0.25,0.12),Color(0.95,0.5,0.15),Color(0.8,0.15,0.15),Color(0.95,0.7,0.2)]
	var kind:int=i%3
	if kind==0:
		for k in range(3): mesh(self,ALUtil.sph(0.9-k*0.1),cols[(i+k)%4],o+Vector3(x+(k-1)*0.5,2.2+k*0.35,z+(k%2)*0.4-0.2))
	elif kind==1:
		# pine: stacked dark-green cones
		for k in range(4):
			var cn:=CylinderMesh.new(); cn.top_radius=0.0; cn.bottom_radius=1.15-k*0.22; cn.height=1.0; cn.radial_segments=9
			mesh(self,cn,Color(0.14,0.36+k*0.03,0.2),o+Vector3(x,1.7+k*0.7,z))
	else:
		# ginkgo: tall golden oval crown
		var gk:=ALUtil.sph(1.0)
		for k in range(3): mesh(self,gk,Color(0.98,0.8-0.05*k,0.2),o+Vector3(x+(k-1)*0.25,2.6+k*0.55,z+(k%2)*0.3-0.15))
	solids.append([Vector2(o.x+x,o.z+z),0.3])
func kyoto_lantern(o:Vector3,x:float,z:float):
	var gr:=Color(0.62,0.62,0.6)
	kb(o,Vector3(0.5,0.18,0.5),gr,Vector3(x,0,z)); kb(o,Vector3(0.22,0.8,0.22),gr,Vector3(x,0.18,z)); kb(o,Vector3(0.5,0.4,0.5),gr.lightened(0.1),Vector3(x,0.98,z)); glow_box(Vector3(0.26,0.2,0.26),Color(1,0.8,0.4),o+Vector3(x,1.18,z),2.0); kb(o,Vector3(0.7,0.14,0.7),gr.darkened(0.2),Vector3(x,1.38,z))
	solids.append([Vector2(o.x+x,o.z+z),0.3])
func kyoto_machiya(o:Vector3,side:int,z:float,i:int):
	var wood:Color=[Color(0.45,0.28,0.17),Color(0.52,0.33,0.2),Color(0.38,0.24,0.15)][i%3]
	var x:=side*8.2
	kb(o,Vector3(4.6,3.6,5.6),wood,Vector3(x,0,z)); kb(o,Vector3(4.9,0.25,5.9),Color(0.15,0.15,0.18),Vector3(x-side*0.0,3.6,z)); kb(o,Vector3(5.2,0.3,6.2),Color(0.2,0.2,0.24),Vector3(x,3.85,z)); kb(o,Vector3(3.6,0.25,4.8),Color(0.15,0.15,0.18),Vector3(x,4.1,z))
	var fx:=x-side*2.35
	kb(o,Vector3(0.1,1.7,4.6),Color(0.92,0.86,0.7),Vector3(fx,0.3,z))
	for k in range(5): kb(o,Vector3(0.14,1.7,0.08),Color(0.25,0.15,0.1),Vector3(fx-side*0.05,0.3,z-2.0+k*1.0))
	kb(o,Vector3(1.2,0.9,0.12),Color(0.15,0.2,0.4),Vector3(fx-side*0.12,2.1,z)).rotation_degrees.y=90
	var nc:Color=[Color(0.15,0.2,0.4),Color(0.5,0.1,0.15),Color(0.15,0.3,0.25)][i%3]
	kb(o,Vector3(0.1,0.6,1.8),nc,Vector3(fx-side*0.1,2.35,z))
	for k in range(2): mesh(self,ALUtil.sph(0.28),Color(1,0.3,0.2),o+Vector3(fx-side*0.5,3.0,z-1.6+k*3.2),false); glow_box(Vector3(0.16,0.16,0.16),Color(1,0.7,0.3),o+Vector3(fx-side*0.5,3.0,z-1.6+k*3.2),1.2)
	solids.append([Vector2(o.x+fx+side*0.2,o.z+z),2.4])
func kyoto_pagoda(o:Vector3,z:float):
	var red:=Color(0.65,0.12,0.1); var dk:=Color(0.16,0.14,0.16)
	kb(o,Vector3(9,0.6,9),Color(0.6,0.6,0.58),Vector3(0,0,z))
	var y:=0.6; var w:=5.6
	for t in range(5):
		kb(o,Vector3(w,1.9,w),red,Vector3(0,y,z)); kb(o,Vector3(w+1.8,0.28,w+1.8),dk,Vector3(0,y+1.9,z)); kb(o,Vector3(w+1.0,0.2,w+1.0),Color(0.5,0.4,0.3),Vector3(0,y+1.7,z))
		y+=2.2; w-=0.75
	kb(o,Vector3(0.18,2.2,0.18),Color(0.85,0.7,0.2),Vector3(0,y,z))
	solids.append([Vector2(o.x,o.z+z),3.2])
	tag("五重塔",o+Vector3(0,2.3,z+3.0),0,0.012,Color(1,0.95,0.7),jp)
func build_kyoto(o:Vector3):
	var path:=Color(0.48,0.46,0.46); var gravel:=Color(0.5,0.45,0.38); var grass:=Color(0.42,0.58,0.3)
	box(self,Vector3(60,0.2,90),grass,o+Vector3(0,-0.1,-16),false)
	kb(o,Vector3(21,0.05,36),gravel,Vector3(0,0,-16))
	kb(o,Vector3(5.2,0.08,36),path,Vector3(0,0.05,-16))
	for k in range(36): kb(o,Vector3(5.2,0.09,0.05),Color(0.4,0.38,0.36),Vector3(0,0.05,0.8-k*1.0))
	for z in [-8.0,-18.0,-27.5]: kyoto_torii(o,z)
	var i:=0
	for k in range(4):
		for side in [-1,1]:
			kyoto_machiya(o,side,-3.0-k*7.5,i); i+=1
	for k in range(6):
		for side in [-1,1]: kyoto_lantern(o,side*3.2,-2.0-k*5.0)
	for k in range(5):
		for side in [-1,1]: kyoto_tree(o,side*(5.4+float((k*3)%2)*0.9),-6.0-k*6.5,k+(side+1))
	kyoto_pagoda(o,-32.0)
	for q in [["low-poly-shinto-shrine",-8.5,-21.0,90.0],["japanese-tea-house",8.5,-14.0,-90.0],["japanese-machiya-townhouse",8.2,-23.0,-90.0]]:
		var sh:Node3D=inst3("res://models/shuriken/"+q[0]+".glb"); sh.scale=Vector3(0.25,0.25,0.25); sh.position=o+Vector3(q[1],0,q[2]); sh.rotation_degrees.y=q[3]; add_child(sh)
	# exit marker and signs
	glow_box(Vector3(1.6,0.04,0.5),Color(0.5,1.0,0.7),o+Vector3(0,0.1,1.6),1.8)
	tag("京都",o+Vector3(0,5.6,-8.0),0,0.02,Color(1,0.9,0.7),jp)
	tag("伏見稲荷風 (نسخة أولى)",o+Vector3(0,0.9,1.0),0,0.006,Color(1,1,1),ar)
	tag("清水",o+Vector3(-8.2+2.3,2.3,-3.0),90,0.008,Color(1,1,1),jp)
	tag("茶屋",o+Vector3(8.2-2.3,2.3,-10.5),-90,0.008,Color(1,1,1),jp)


func build_shinjuku(o:Vector3):
	var names:=["tb_tenant_building_7f_01","tb_shop_house_3f_01","tb_pencil_building_6f_01","tb_kanban_shop_2f_01","tb_office_building_8f_01","tb_shop_house_3f_01","tb_pencil_building_6f_01","tb_tenant_building_7f_01","tb_kanban_shop_2f_01","tb_shop_house_3f_01"]
	var widths:=[8.09,7.0,5.09,6.98,16.12,7.0,5.09,8.09,6.98,7.0]
	var pal:=[Color(0.98,0.78,0.62),Color(0.66,0.8,0.96),Color(0.96,0.68,0.76),Color(0.7,0.88,0.74),Color(0.97,0.86,0.55),Color(0.76,0.72,0.96)]
	var signs:=["ラーメン","カラオケ","居酒屋","薬","ゲーム","新宿","焼肉","喫茶","弁当","書店"]
	var scol:=[Color(1,0.3,0.4),Color(0.3,0.9,1),Color(1,0.85,0.2),Color(0.6,1,0.5),Color(1,0.5,0.9)]
	box(self,Vector3(80,0.2,120),Color(0.2,0.2,0.24),o+Vector3(0,-0.1,-20),false)
	box(self,Vector3(6.4,0.04,46),Color(0.17,0.17,0.2),o+Vector3(0,0.02,-20),false)
	var z:=-1.0
	while z>-40.0:
		box(self,Vector3(0.16,0.03,1.6),Color(0.95,0.8,0.2),o+Vector3(0,0.05,z),false); z-=3.5
	for sx in [-1,1]:
		box(self,Vector3(3.2,0.2,46),Color(0.5,0.48,0.52),o+Vector3(sx*4.8,0.1,-20),false)
		box(self,Vector3(0.3,0.25,46),Color(0.7,0.7,0.72),o+Vector3(sx*3.2,0.12,-20),false)
	var k:=0
	for side in [-1,1]:
		var cur:=2.0 if side<0 else -40.0
		var i:=0
		while true:
			var idx:=(i*3+(0 if side<0 else 4))%names.size(); var w:float=widths[idx]
			if side<0:
				if cur-w<-41.0: break
			else:
				if cur+w>1.5: break
			var n:Node3D=inst3("res://models/kobo/"+names[idx]+".glb")
			var pz:float=(cur-w) if side<0 else cur
			# side<0: width extends toward -z from the front-left corner, so the corner sits at cur
			n.position=o+Vector3(side*6.3,0,cur if side<0 else cur)
			n.rotation_degrees.y=90.0 if side<0 else -90.0
			add_child(n)  # natural Kobo palette colours, no tint
			var zc:float=(cur-w*0.5) if side<0 else (cur+w*0.5)
			var sc:Color=scol[(k+i)%scol.size()]
			var fy:float=3.2+float((i*5)%3)*0.9
			tag(signs[(i+k*3)%signs.size()],o+Vector3(side*5.95,fy,zc),90.0*side if side>0 else 90.0,0.014,sc.lightened(0.3),jp,sc.darkened(0.5))
			box(self,Vector3(0.12,1.8,0.5),sc.darkened(0.2),o+Vector3(side*5.5,fy+0.9,zc+(0.0 if side>0 else 0.0)),false)
			glow_box(Vector3(0.08,1.5,0.3),sc,o+Vector3(side*5.42,fy+0.9,zc),1.4)
			if side<0: cur-=w+0.3
			else: cur+=w+0.3
			i+=1
		k+=1
	for q in range(6):
		for side in [-1,1]: pglb("lamp",o+Vector3(side*3.5,0.1,-3.0-q*7.0),0.0)
	glow_box(Vector3(1.6,0.04,0.5),Color(0.5,1.0,0.7),o+Vector3(0,0.1,1.6),1.8)
	tag("新宿",o+Vector3(0,5.2,-41.5),0,0.03,Color(1,0.9,0.7),jp)


func fps_tick():
	gfx_lights_tick()
	var f:=Engine.get_frames_per_second()
	if fps_lbl: fps_lbl.text=("FPS "+str(int(f))+"  ["+gfx_name()+"]"+("  "+fps_note if fps_note!='' else ""))
	if 'shot' in OS.get_cmdline_user_args(): return
	if gfx_auto and gfx_preset>0 and mode=='play':
		if f<24.0: fps_low+=1
		else: fps_low=maxi(0,fps_low-1)
		if fps_low>=3:
			gfx_set_preset(gfx_preset-1); apply_gfx(); gfx_save(); fps_low=0; fps_note="(نزل تلقائي)"


func build_osaka(o:Vector3):
	var names:=["tb_shop_house_3f_01","tb_kanban_shop_2f_01","tb_tenant_building_7f_01","tb_pencil_building_6f_01","tb_shop_house_3f_01","tb_office_building_8f_01","tb_kanban_shop_2f_01","tb_pencil_building_6f_01"]
	var widths:=[7.0,6.98,8.09,5.09,7.0,16.12,6.98,5.09]
	var signs:=["たこ焼き","かに","お好み焼き","串カツ","ラーメン","居酒屋","ぐりこ","なんば"]
	var scol:=[Color(1,0.3,0.35),Color(1,0.85,0.2),Color(0.3,0.9,1),Color(1,0.5,0.9),Color(0.6,1,0.5)]
	box(self,Vector3(90,0.2,130),Color(0.18,0.17,0.22),o+Vector3(0,-0.1,-20),false)
	# canal in the middle with railings, promenades each side
	var wm:=StandardMaterial3D.new()
	box(self,Vector3(5.0,0.1,46),Color(0.12,0.3,0.5),o+Vector3(-5.0,-0.02,-20),false)
	glow_box(Vector3(4.8,0.02,46),Color(0.15,0.4,0.7),o+Vector3(-5.0,0.04,-20),0.5)
	box(self,Vector3(8.4,0.3,46),Color(0.55,0.52,0.56),o+Vector3(2.0,0.15,-20),false)
	box(self,Vector3(3.0,0.3,46),Color(0.55,0.52,0.56),o+Vector3(-9.0,0.15,-20),false)
	box(self,Vector3(0.12,0.9,46),Color(0.85,0.85,0.9),o+Vector3(-2.35,0.75,-20),false)
	# bridges every 14 m
	for q in range(2):
		var zb:=-12.0-q*18.0
		box(self,Vector3(5.6,0.3,2.6),Color(0.6,0.5,0.45),o+Vector3(-5.0,0.35,zb),false)
		for sx in [-1,1]: box(self,Vector3(5.6,0.12,0.12),Color(0.9,0.2,0.25),o+Vector3(-5.0,1.2,zb+sx*1.25),false)
	var k:=0
	for side in [-1,1]:
		var cur:=2.0 if side<0 else -40.0
		var i:=0
		while true:
			var idx:=(i*3+(1 if side<0 else 5))%names.size(); var w:float=widths[idx]
			if side<0:
				if cur-w<-41.0: break
			else:
				if cur+w>1.5: break
			var n:Node3D=inst3("res://models/kobo/"+names[idx]+".glb")
			n.position=o+Vector3(7.2 if side>0 else -10.4,0,cur)
			n.rotation_degrees.y=90.0 if side<0 else -90.0
			add_child(n)
			var zc:float=(cur-w*0.5) if side<0 else (cur+w*0.5)
			var sc:Color=scol[(k+i)%scol.size()]
			var fy:float=3.0+float((i*5)%3)*0.8
			# big kanban sign box sticking out over the promenade, with text on both faces
			var sx:float=6.4 if side>0 else -9.6
			var fx:float=5.55 if side>0 else -8.75
			box(self,Vector3(1.6,1.4,1.8),sc.darkened(0.3),o+Vector3(sx,fy+0.7,zc),false)
			glow_box(Vector3(0.1,1.2,1.6),sc,o+Vector3(fx,fy+0.7,zc),1.6)
			tag(signs[(i+k*3)%signs.size()],o+Vector3(fx+(-0.1 if side>0 else 0.1),fy+0.7,zc),-90.0 if side>0 else 90.0,0.012,Color(1,1,1),jp,sc.darkened(0.6))
			tag(signs[(i+k*3)%signs.size()],o+Vector3(sx,fy+0.7,zc+0.95),0.0,0.014,Color(1,1,1),jp,sc.darkened(0.6))
			if side<0: cur-=w+0.3
			else: cur+=w+0.3
			i+=1
		k+=1
	for q in range(7):
		pglb("lamp",o+Vector3(-2.0,0.3,-2.0-q*6.0),0.0); pglb("lamp",o+Vector3(5.2,0.3,-5.0-q*6.0),0.0)
	glow_box(Vector3(1.6,0.04,0.5),Color(0.5,1.0,0.7),o+Vector3(0,0.4,1.6),1.8)
	tag("大阪",o+Vector3(0,5.2,-41.5),0,0.03,Color(1,0.9,0.7),jp)

func zelkova(p:Vector3,sc:float):
	var tr:=MeshInstance3D.new(); var cm:=CylinderMesh.new(); cm.top_radius=0.16*sc; cm.bottom_radius=0.22*sc; cm.height=3.0*sc; tr.mesh=cm
	var tm:=StandardMaterial3D.new(); tm.albedo_color=Color(0.35,0.26,0.2); tr.material_override=tm; tr.position=p+Vector3(0,1.5*sc,0); add_child(tr)
	for q in range(4):
		var cr:=MeshInstance3D.new(); var sm:=SphereMesh.new(); var r:float=(1.5-q*0.12)*sc; sm.radius=r; sm.height=r*1.7; sm.radial_segments=10; sm.rings=5; cr.mesh=sm
		var gm:=StandardMaterial3D.new(); gm.albedo_color=Color(0.3+0.05*q,0.58+0.04*q,0.28); cr.material_override=gm
		cr.position=p+Vector3(sin(q*2.1)*0.9*sc,3.3*sc+q*0.5*sc,cos(q*2.1)*0.9*sc); add_child(cr)

func build_sendai(o:Vector3):
	var names:=["tb_office_building_8f_01","tb_shop_house_3f_01","tb_tenant_building_7f_01","tb_kanban_shop_2f_01","tb_mansion_5f_01","tb_pencil_building_6f_01","tb_shop_house_3f_01"]
	var widths:=[16.12,7.0,8.09,6.98,21.05,5.09,7.0]
	var signs:=["牛タン","ずんだ","仙台","笹かま","喫茶","書店","薬局"]
	var scol:=[Color(0.4,0.9,0.5),Color(1,0.85,0.3),Color(0.35,0.85,1),Color(1,0.55,0.6)]
	box(self,Vector3(90,0.2,130),Color(0.3,0.5,0.3),o+Vector3(0,-0.1,-20),false)
	box(self,Vector3(24,0.12,46),Color(0.2,0.2,0.26),o+Vector3(0,0.0,-20),false)
	box(self,Vector3(3.2,0.3,46),Color(0.52,0.5,0.54),o+Vector3(0,0.15,-20),false)
	for sx in [-1,1]: box(self,Vector3(3.0,0.25,46),Color(0.55,0.52,0.56),o+Vector3(sx*10.5,0.13,-20),false)
	for q in range(12): box(self,Vector3(0.14,0.02,2.0),Color(1,1,0.9),o+Vector3(-5.2,0.07,-q*3.8),false); box(self,Vector3(0.14,0.02,2.0),Color(1,1,0.9),o+Vector3(5.2,0.07,-q*3.8),false)
	for q in range(9):
		zelkova(o+Vector3(0,0.3,-1.5-q*5.0),1.0)
		for sx in [-1,1]: zelkova(o+Vector3(sx*10.5,0.25,-3.0-q*5.0),0.85)
	var k:=0
	for side in [-1,1]:
		var cur:=2.0 if side<0 else -40.0
		var i:=0
		while true:
			var idx:=(i*3+(1 if side<0 else 4))%names.size(); var w:float=widths[idx]
			if idx==4: idx=1; w=widths[1]
			if side<0:
				if cur-w<-41.0: break
			else:
				if cur+w>1.5: break
			var n:Node3D=inst3("res://models/kobo/"+names[idx]+".glb")
			n.position=o+Vector3(side*12.3,0,cur)
			n.rotation_degrees.y=90.0 if side<0 else -90.0
			add_child(n)  # natural Kobo palette colours, no tint
			var zc:float=(cur-w*0.5) if side<0 else (cur+w*0.5)
			var sc:Color=scol[(k+i)%scol.size()]
			var fy:float=3.0+float((i*5)%3)*0.8
			tag(signs[(i+k*3)%signs.size()],o+Vector3(side*11.9,fy,zc),90.0*side if side>0 else 90.0,0.014,sc.lightened(0.3),jp,sc.darkened(0.5))
			if side<0: cur-=w+0.3
			else: cur+=w+0.3
			i+=1
		k+=1
	for q in range(6):
		pglb("lamp",o+Vector3(-8.8,0.3,-2.0-q*7.0),0.0); pglb("lamp",o+Vector3(8.8,0.3,-5.0-q*7.0),0.0)
	glow_box(Vector3(1.6,0.04,0.5),Color(0.5,1.0,0.7),o+Vector3(0,0.4,1.6),1.8)
	tag("仙台",o+Vector3(0,6.0,-41.5),0,0.03,Color(0.8,1,0.8),jp)

func shu(nm:String,p:Vector3,ry:float,sc:float=0.25):
	var n:Node3D=inst3("res://models/shuriken/"+nm+".glb"); n.scale=Vector3(sc,sc,sc); n.position=p; n.rotation_degrees.y=ry; add_child(n); return n

func build_hiroshima(o:Vector3):
	var names:=["tb_shop_house_3f_01","tb_kanban_shop_2f_01","tb_tenant_building_7f_01","tb_shop_house_3f_01","tb_pencil_building_6f_01"]
	var widths:=[7.0,6.98,8.09,7.0,5.09]
	var signs:=["お好み焼き","広島","牡蠣","もみじ","平和"]
	box(self,Vector3(90,0.2,130),Color(0.45,0.42,0.38),o+Vector3(0,-0.1,-20),false)
	# sea on the far side with a floating torii, promenade in front
	var sea:=MeshInstance3D.new(); var pm:=PlaneMesh.new(); pm.size=Vector2(80,40); sea.mesh=pm
	var sm:=StandardMaterial3D.new(); sm.albedo_color=Color(0.2,0.42,0.58); sm.metallic=0.3; sm.roughness=0.25; sea.material_override=sm; sea.position=o+Vector3(0,0.02,-36); add_child(sea)
	box(self,Vector3(24,0.3,40),Color(0.58,0.55,0.55),o+Vector3(0,0.15,-8),false)
	shu("torii-shrine-gate-set",o+Vector3(0,0.1,-30),0.0,0.25)
	shu("red-arched-garden-bridge",o+Vector3(-9,0.3,-14),90.0,0.25)
	shu("low-poly-shinto-shrine",o+Vector3(9.5,0.3,-17),-90.0,0.25)
	var k:=0
	for side in [-1,1]:
		var cur:=2.0 if side<0 else -26.0
		var i:=0
		while true:
			var idx:=(i*2+(1 if side<0 else 3))%names.size(); var w:float=widths[idx]
			if side<0:
				if cur-w<-27.0: break
			else:
				if cur+w>1.5: break
			var n:Node3D=inst3("res://models/kobo/"+names[idx]+".glb")
			n.position=o+Vector3(side*12.3,0,cur) if side<0 else o+Vector3(12.3,0,cur)
			n.position.x=o.x+(-12.3 if side<0 else 12.3)
			n.rotation_degrees.y=90.0 if side<0 else -90.0
			add_child(n)  # natural Kobo palette colours, no tint
			var zc:float=(cur-w*0.5) if side<0 else (cur+w*0.5)
			tag(signs[(i+k*2)%signs.size()],o+Vector3(side*11.9,3.4,zc),90.0*side if side>0 else 90.0,0.014,Color(1,0.9,0.7),jp,Color(0.3,0.1,0.1))
			if side<0: cur-=w+0.3
			else: cur+=w+0.3
			i+=1
		k+=1
	for q in range(5):
		pglb("lamp",o+Vector3(-8.0,0.3,-2.0-q*5.5),0.0); pglb("lamp",o+Vector3(8.0,0.3,-4.0-q*5.5),0.0)
	glow_box(Vector3(1.6,0.04,0.5),Color(0.5,1.0,0.7),o+Vector3(0,0.4,1.6),1.8)
	tag("広島",o+Vector3(0,6.0,-27.0),0,0.03,Color(1,0.9,0.8),jp)

func palm(p:Vector3,sc:float,seed:int):
	var tr:=MeshInstance3D.new(); var cm:=CylinderMesh.new(); cm.top_radius=0.12*sc; cm.bottom_radius=0.2*sc; cm.height=4.2*sc; tr.mesh=cm
	var tm:=StandardMaterial3D.new(); tm.albedo_color=Color(0.5,0.38,0.26); tr.material_override=tm; tr.position=p+Vector3(0.3*sc,2.1*sc,0); tr.rotation_degrees.z=-6; add_child(tr)
	for q in range(7):
		var lf:=MeshInstance3D.new(); var bm:=BoxMesh.new(); bm.size=Vector3(2.4*sc,0.06,0.5*sc); lf.mesh=bm
		var gm:=StandardMaterial3D.new(); gm.albedo_color=Color(0.2+0.03*(q%3),0.55,0.25); lf.material_override=gm
		lf.position=p+Vector3(0.5*sc,4.2*sc,0); lf.rotation_degrees=Vector3(0,q*51.0+seed*17.0,-22); lf.position+=Vector3(cos(deg_to_rad(q*51.0+seed*17.0))*1.0*sc,0,-sin(deg_to_rad(q*51.0+seed*17.0))*1.0*sc); add_child(lf)

func build_okinawa(o:Vector3):
	var names:=["tb_kanban_shop_2f_01","tb_shop_house_3f_01","tb_kanban_shop_2f_01","tb_shop_house_3f_01"]
	var widths:=[6.98,7.0,6.98,7.0]
	var signs:=["沖縄そば","海","ちんすこう","守礼"]
	box(self,Vector3(90,0.2,130),Color(0.78,0.68,0.5),o+Vector3(0,-0.1,-20),false)
	var sea:=MeshInstance3D.new(); var pm:=PlaneMesh.new(); pm.size=Vector2(90,44); sea.mesh=pm
	var sm:=StandardMaterial3D.new(); sm.albedo_color=Color(0.1,0.62,0.7); sm.metallic=0.2; sm.roughness=0.2; sea.material_override=sm; sea.position=o+Vector3(0,0.03,-38); add_child(sea)
	box(self,Vector3(26,0.12,34),Color(0.8,0.7,0.5),o+Vector3(0,0.0,-8),false)
	box(self,Vector3(5.0,0.14,34),Color(0.7,0.66,0.62),o+Vector3(0,0.02,-8),false)
	for q in range(8):
		for sx in [-1,1]: palm(o+Vector3(sx*4.4,0.1,-1.5-q*3.8),1.0,q+sx)
	shu("japanese-snack-shop",o+Vector3(-10.5,0.1,-20.0),90.0,0.22)
	shu("japanese-street-market",o+Vector3(10.5,0.1,-18.0),-90.0,0.22)
	var k:=0
	for side in [-1,1]:
		var cur:=2.0 if side<0 else -12.0
		var i:=0
		while i<2:
			var idx:=(i*2+(0 if side<0 else 1))%names.size(); var w:float=widths[idx]
			var n:Node3D=inst3("res://models/kobo/"+names[idx]+".glb")
			n.position=Vector3(o.x+(-12.3 if side<0 else 12.3),0,o.z+cur)
			n.rotation_degrees.y=90.0 if side<0 else -90.0
			add_child(n)  # natural Kobo palette colours, no tint
			var zc:float=(cur-w*0.5) if side<0 else (cur+w*0.5)
			tag(signs[(i+k*2)%signs.size()],o+Vector3(side*11.9,3.2,zc),90.0*side if side>0 else 90.0,0.014,Color(1,0.95,0.7),jp,Color(0.1,0.25,0.3))
			if side<0: cur-=w+0.3
			else: cur+=w+0.3
			i+=1
		k+=1
	glow_box(Vector3(1.6,0.04,0.5),Color(0.5,1.0,0.7),o+Vector3(0,0.4,1.6),1.8)
	tag("沖縄",o+Vector3(0,6.0,-26.0),0,0.03,Color(1,1,0.8),jp)

func build_nagasaki(o:Vector3):
	var names:=["tb_shop_house_3f_01","tb_kanban_shop_2f_01","tb_tenant_building_7f_01","tb_pencil_building_6f_01"]
	var widths:=[7.0,6.98,8.09,5.09]
	var signs:=["長崎","ちゃんぽん","カステラ","出島"]
	box(self,Vector3(90,0.2,130),Color(0.4,0.38,0.36),o+Vector3(0,-0.1,-20),false)
	var sea:=MeshInstance3D.new(); var pm:=PlaneMesh.new(); pm.size=Vector2(90,30); sea.mesh=pm
	var sm:=StandardMaterial3D.new(); sm.albedo_color=Color(0.14,0.34,0.5); sm.metallic=0.3; sm.roughness=0.25; sea.material_override=sm; sea.position=o+Vector3(0,0.02,-34); add_child(sea)
	box(self,Vector3(26,0.3,28),Color(0.55,0.52,0.52),o+Vector3(0,0.15,-5),false)
	shu("red-arched-garden-bridge",o+Vector3(0,0.3,-16.5),0.0,0.3)
	shu("traditional-japanese-inn",o+Vector3(-3.0,0.1,-24.0),0.0,0.18)
	# terraces rising up the hill on both sides
	var k:=0
	for side in [-1,1]:
		for t in range(3):
			var h:float=0.8+t*1.2
			box(self,Vector3(11,h*2.0,26),Color(0.5,0.46,0.4),o+Vector3(side*(18.0+t*8.0),h-1.0,-6.0),false)
			var cur:=2.0 if side<0 else -22.0
			var i:=0
			while i<3:
				var idx:=(i+t*2+(0 if side<0 else 1))%names.size(); var w:float=widths[idx]
				var n:Node3D=inst3("res://models/kobo/"+names[idx]+".glb")
				n.position=Vector3(o.x+side*(14.0+t*8.0),h*2.0-1.0,o.z+cur)
				n.rotation_degrees.y=90.0 if side<0 else -90.0
				add_child(n)  # natural Kobo palette colours, no tint
				if t==0: tag(signs[(i+k)%signs.size()],o+Vector3(side*13.7,3.3,cur-w*0.5 if side<0 else cur+w*0.5),90.0*side if side>0 else 90.0,0.014,Color(1,0.9,0.7),jp,Color(0.3,0.1,0.1))
				if side<0: cur-=w+0.3
				else: cur+=w+0.3
				i+=1
		k+=1
	for q in range(5):
		pglb("lamp",o+Vector3(-8.0,0.3,-1.0-q*4.5),0.0); pglb("lamp",o+Vector3(8.0,0.3,-3.0-q*4.5),0.0)
	glow_box(Vector3(1.6,0.04,0.5),Color(0.5,1.0,0.7),o+Vector3(0,0.4,1.6),1.8)
	tag("長崎",o+Vector3(0,6.0,-25.0),0,0.03,Color(1,0.9,0.8),jp)
