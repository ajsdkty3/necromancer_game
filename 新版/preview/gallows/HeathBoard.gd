extends Node3D

const HEATH := preload("res://preview/gallows/heath.png")
const FIELD := preload("res://preview/gallows/armed.png")
const SWORD_GUARD := preload("res://preview/gallows/sword_guard.png")
const LOW_FIELD := preload("res://preview/gallows/armed_low.png")
const LOW_FOOT := {
	"hollow_skeleton_sword":Vector2(1284,767), "pale_lady":Vector2(895,612),
	"scavenger":Vector2(339,1147), "vagrant":Vector2(920,1147)
}
var low_view := false

func switch_angle():
	var at_limit := relief_test and is_equal_approx(zoom,road_min_zoom())
	low_view = not low_view
	if at_limit: zoom = road_min_zoom()
	for model in pieces.values():
		model.free()
	pieces.clear()
	update_view()
# Projected centres of each base underside.
const FOOT := {
	"hollow_skeleton_sword":Vector2(422,644), "pale_lady":Vector2(902,510),
	"scavenger":Vector2(344,1081), "vagrant":Vector2(918,1081)
}
var sun := DirectionalLight3D.new()
var moonlight := false
var light_test := false
var flat_paint := false
var relief_test := false
var material_test := false
var framed_field := false
var campaign_figures := false
var play_obstacles: Array = []
const CampaignPieces = preload("res://scripts/visual/CampaignPieces.gd")
var reserved_ground := {} # Vector2i cells where scenery must yield to gameplay.

func switch_light():
	if relief_test: return
	if ash_figures: return
	if light_test:
		flat_paint = not flat_paint
		for model in pieces.values():
			model.get_node("Bust").material_override.set_shader_parameter("flat_paint",flat_paint)
		return
	moonlight = not moonlight
	sun.light_color = Color("b3c9f0") if moonlight else (Color("fff0d7") if dusk else Color("eee8dc"))
	sun.light_energy = 0.57 if moonlight else (0.84 if dusk else 0.79)
	camera.environment.ambient_light_energy = 0.34 if moonlight else 0.44

const CAST := preload("res://preview/gallows/cast.png")
# Centre of each waist in atlas pixels.
const ANCHORS := {
	"hollow_skeleton_sword":Vector2(183,408), "hollow_skeleton_spear":Vector2(600,408),
	"hollow_skeleton_bow":Vector2(993,408), "hollow_skeleton":Vector2(177,798),
	"pale_lady":Vector2(594,798), "scavenger":Vector2(1082,798),
	"ambusher":Vector2(267,1220), "raider":Vector2(675,1220), "butcher":Vector2(1070,1220)
}
var side := 6
var rows := 6
var half := 3.0
var center := Vector2(3,3)
var large := false
var classic := false
var dusk := false
var moor_figures := false
var ash_figures := false
var carved := false
var outlaw_road := false
var painted_busts := false
# Left edge, right edge, plinth centre x and diameter in ash.png.
const ASH_REGIONS := {
	"pale_lady": Vector4(45,420,232,345),
	"hollow_skeleton_sword": Vector4(435,845,629,352),
	"scavenger": Vector4(920,1310,1111,354),
	"vagrant": Vector4(1360,1740,1550,346)
}
# The cut line and centre of the torso, independent of weapons and raised arms.
const MARCH_WAIST := {
	"pale_lady":Vector2(350,530), "scavenger":Vector2(978,530),
	"hollow_skeleton_sword":Vector2(314,1120), "vagrant":Vector2(916,1116)
}
const MOOR_WAIST := {
	"pale_lady":Vector2(302,592), "scavenger":Vector2(942,586),
	"hollow_skeleton_sword":Vector2(306,1210), "vagrant":Vector2(878,1210)
}
const HOST := preload("res://preview/gallows/host.png")
# Waist anchors in the new sheet, ordered by rows. Each cell is 418px square.
const HOST_ANCHORS := {
	"hollow_skeleton_sword":Vector2(183,392), "hollow_skeleton_spear":Vector2(590,393),
	"hollow_skeleton_bow":Vector2(985,392), "hollow_skeleton":Vector2(176,781),
	"pale_lady":Vector2(590,782), "scavenger":Vector2(1080,780),
	"ambusher":Vector2(265,1198), "raider":Vector2(665,1198), "butcher":Vector2(1043,1198)
}

var wall_cells: Array = []
const BREACH_FOOT := {
	"hollow_skeleton_sword":Vector2(321,515), "pale_lady":Vector2(931,516),
	"scavenger":Vector2(330,1141), "vagrant":Vector2(926,1144)
}

func _init(width:=6,height:=0):
	rows = height if height>0 else width
	side = width
	half = width*0.5
	center = Vector2(half,rows*0.5)
	large = width>6

func has_plinth(kind:String) -> bool:
	return ASH_REGIONS.has(kind) if ash_figures else large and not classic and FOOT.has(kind)

func supports(kind:String) -> bool:
	return campaign_figures or ANCHORS.has(kind) or has_plinth(kind)

var camera := Camera3D.new()
var pieces := {}
var entanglement_chains := {}
var bone_piles := {}
var bone_material: StandardMaterial3D
var bone_mesh: PlaneMesh
const EntanglementChain = preload("res://scripts/visual/EntanglementChain.gd")
var fills := PackedColorArray()
var edges := PackedVector4Array()
var ink := PackedColorArray()
var lens := ColorRect.new()
var soil := ShaderMaterial.new()
var zoom := 1.0
var focus := Vector3.ZERO
var rng := RandomNumberGenerator.new()

func _ready():
	fills.resize(375)
	edges.resize(375)
	ink.resize(375)
	var optics := ShaderMaterial.new()
	optics.shader = preload("res://preview/gallows/optics.gdshader")
	optics.set_shader_parameter("battlefield",large)
	optics.set_shader_parameter("sharp_battle",campaign_figures)
	optics.set_shader_parameter("open_field",classic)
	optics.set_shader_parameter("graded",not wall_cells.is_empty())
	optics.set_shader_parameter("dusk",dusk)
	lens.material = optics
	lens.z_index = -2
	lens.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lens.top_level = true
	add_child(lens)
	rng.seed = 1821
	add_child(camera)
	camera.current = true
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c3d5f7")
	env.ambient_light_energy = 0.44
	camera.environment = env
	add_child(sun)
	sun.look_at(Vector3(0.34,-1.4,0.94) if large and not classic else Vector3(0.95,-1.4,0.24))
	sun.light_color = Color("eee8dc")
	sun.light_energy = 0.79
	if dusk:
		env.ambient_light_color = Color("b9bfdf")
		sun.light_color = Color("fff0d7")
		sun.light_energy = 0.84
	if light_test:
		sun.look_at(Vector3(-0.98,-1.65,0.58))
		sun.light_color = Color("fff1c4")
		sun.light_energy = 1.15
		env.ambient_light_color = Color("c5bed4")
		env.ambient_light_energy = 0.78
	sun.shadow_enabled = not ash_figures
	if ash_figures:
		sun.visible = false
		env.ambient_light_color = Color.WHITE
		env.ambient_light_energy = 1.0
	sun.directional_shadow_max_distance = 68 if dusk else 55
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 0.6
	var ground := PlaneMesh.new()
	ground.size = Vector2.ONE*(100 if large else 20)
	ground.subdivide_width = 160 if campaign_figures else (500 if large else 140)
	ground.subdivide_depth = ground.subdivide_width
	soil.shader = preload("res://preview/gallows/earth.gdshader")
	soil.set_shader_parameter("dirt",preload("res://preview/gallows/moor.png") if large and not classic else HEATH)
	soil.set_shader_parameter("half_size",half)
	soil.set_shader_parameter("extent",center)
	soil.set_shader_parameter("dusk",dusk)
	put(self,ground,soil,Vector3.ZERO)
	if carved:
		soil.set_shader_parameter("carved_field",true)
		soil.set_shader_parameter("material_test",material_test)
		if relief_test: soil.set_shader_parameter("road_half_width",half)
		if framed_field:
			preload("res://preview/gallows/FramedField.gd").new().build(self)
		elif material_test:
			preload("res://preview/gallows/WaylayField.gd").new().build(self)
		elif outlaw_road:
			preload("res://preview/gallows/OutlawField.gd").new().build(self)
		else:
			preload("res://preview/gallows/CarvedField.gd").new().build(self)
	elif ash_figures:
		soil.set_shader_parameter("wilderness",true)
		soil.set_shader_parameter("grassland",preload("res://preview/gallows/grassland.png"))
		preload("res://preview/gallows/Wilderness.gd").new().build(self)
	elif light_test:
		soil.set_shader_parameter("grassland",preload("res://preview/gallows/twilight.png"))
		soil.set_shader_parameter("twilight",true)
	elif classic:
		soil.set_shader_parameter("grassland",preload("res://preview/gallows/heather.png"))
		meadow()
	elif wall_cells.is_empty():
		decorate()
	else:
		soil.set_shader_parameter("felt",true)
		preload("res://preview/gallows/Masonry.gd").new().build(self)
	soil.set_shader_parameter("classic",classic)
	if large and not classic:
		soil.set_shader_parameter("grassland",preload("res://preview/gallows/grassland.png"))
		build_scenery()
	if relief_test:
		soil.set_shader_parameter("key_side",1.0)
		get_viewport().size_changed.connect(update_view)
	if campaign_figures:
		for i in play_obstacles.size():
			var obstacle := Node3D.new()
			add_child(obstacle)
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://preview/gallows/carved.gdshader")
			mat.set_shader_parameter("grain",HEATH)
			mat.set_shader_parameter("scenery",true)
			put(obstacle,CampaignPieces.new().model("rock" if i%2 == 0 else "log",false),mat,Vector3.ZERO)
			obstacle.position = world(Vector2(play_obstacles[i][0]+0.5,play_obstacles[i][1]+0.5))
	if campaign_figures and side == 14 and rows == 10:
		soil.set_shader_parameter("baked_ground",load("res://assets/environment/campaign_ground.png"))
		soil.set_shader_parameter("baked_field",true)
	reset_view()

func put(parent:Node3D, mesh:Mesh, mat:Material, at:Vector3) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = mat
	part.position = at
	parent.add_child(part)
	return part

func finish(color:Color,metal:=0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metal
	mat.roughness = 0.64
	return mat

func rod(parent:Node3D,a:Vector3,b:Vector3,r:float,top:float,mat:Material):
	var shape := CylinderMesh.new()
	shape.radial_segments = 8
	shape.bottom_radius = r
	shape.top_radius = top
	shape.height = a.distance_to(b)
	var node := put(parent,shape,mat,(a+b)*0.5)
	node.quaternion = Quaternion(Vector3.UP,(b-a).normalized())

# One mesh of wind-bent blades around the clearing.
func meadow():
	add_prop(4,Vector2(-2.85,-center.y-1.1),3.4)
	add_prop(5,Vector2(center.x+1.3,2.4),3.25)
	add_prop(5,Vector2(-center.x-1.35,0.3),1.62)
	if dusk:
		add_prop(0,Vector2(-6.45,-center.y-1.4),3.3)
		add_prop(2,Vector2(-4.6,-center.y-0.79),1.18)
		add_prop(1,Vector2(center.x+1.55,5.6),3.85)
		add_prop(4,Vector2(-center.x-1.48,-3.1),2.68)
		add_prop(2,Vector2(center.x+0.93,4.1),1.03)
	var contacts := PackedVector3Array()
	for prop in scenery:
		var foot:Vector3 = prop.get_meta("foot")
		contacts.append(Vector3(foot.x,foot.z,prop.mesh.size.x))
	contacts.resize(8)
	soil.set_shader_parameter("contacts",contacts)
	var grass := SurfaceTool.new()
	grass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var reach := center+Vector2.ONE*7
	for i in (6400 if rows!=side else 3800):
		var point := Vector3(rng.randf_range(-reach.x,reach.x),0,rng.randf_range(-reach.y,reach.y))
		var edge := maxf(absf(point.x)-center.x,absf(point.z)-center.y)+6.0
		if edge<6.22 or edge<7.4+sin(point.x+point.z)*0.93 and rng.randf()<0.85: continue
		point.y = smoothstep(6.04,7.6,edge)*(0.12+0.08*sin(point.x*4+point.z)*cos(point.z*3))-0.02
		var hue := Color("867042").lerp(Color("d3af72"),rng.randf())
		if dusk: hue = hue.lerp(Color("493846"),0.32).darkened(0.54)
		var height := rng.randf_range(0.10,0.33)
		for j in 26:
			var v := Vector3(rng.randf_range(-1,1),0,rng.randf_range(-1,1))
			var a := point+v*0.13
			var b := a+Vector3.UP*height*rng.randf_range(0.5,1.1)+v*0.13+Vector3.RIGHT*0.12
			var w := Vector3(0.008,0,0.008)
			grass.set_color(hue.darkened(0.58))
			grass.add_vertex(a-w)
			grass.add_vertex(a+w)
			grass.set_color(hue)
			grass.add_vertex(b)
	grass.generate_normals()
	var mat := finish(Color.WHITE)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo = true
	put(self,grass.commit(),mat,Vector3.ZERO)

func weathered_wood() -> StandardMaterial3D:
	var bark := finish(Color("947859"))
	bark.albedo_texture = HEATH
	bark.uv1_scale = Vector3(0.55,0.085,1.0)
	return bark

func decorate():
	var stone := finish(Color("85858a"))
	stone.albedo_texture = HEATH
	var rock := SphereMesh.new()
	rock.radial_segments = 7
	rock.rings = 3
	var grit := SurfaceTool.new()
	grit.begin(Mesh.PRIMITIVE_TRIANGLES)
	var limit := half+(4.3 if large else 2.5)
	for i in (740 if large else 235):
		var p := Vector3(rng.randf_range(-limit,limit),0,rng.randf_range(-limit,limit))
		var edge := maxf(absf(p.x),absf(p.z)+half-center.y)
		if edge < half+0.12: continue
		p.y = smoothstep(half+0.04,half+1.6,edge)*(0.12+0.08*sin(p.x*4+p.z)*cos(p.z*3))
		if i%4 == 0:
			var size := rng.randf_range(0.05,0.29)
			var pebble := put(self,rock,stone,p)
			pebble.scale = Vector3(size,size*0.34,size*0.8)
			pebble.rotation = Vector3(0.3,rng.randf()*TAU,0.2)
		else:
			for j in 22:
				var v := Vector3(rng.randf()-0.5,0,rng.randf()-0.5)
				var base := p+v*0.23
				var side := Vector3(0.005,0,0.005)
				grit.set_color(Color("322820"))
				grit.add_vertex(base-side)
				grit.add_vertex(base+side)
				grit.set_color(Color("7d704c"))
				grit.add_vertex(base+v*0.29+Vector3.UP*rng.randf_range(0.045,0.19))
	grit.generate_normals()
	var straw := finish(Color.WHITE)
	straw.vertex_color_use_as_albedo = true
	straw.cull_mode = BaseMaterial3D.CULL_DISABLED
	put(self,grit.commit(),straw,Vector3.ZERO)
	if large: return
	# Broken split rail fence and the roadside gibbet are outside the playable area.
	split_fence(Vector3(half+0.45,0,center.y-2.35))
	gibbet(Vector3(0.9-half,0,-center.y-0.46))

func split_fence(start:Vector3):
	var bark := weathered_wood()
	for i in 4:
		var a := start+Vector3.BACK*i*0.88
		rod(self,a,a+Vector3(0.06,0.69,0.04),0.055,0.043,bark)
		if i<3:
			for h in [0.27,0.49]:
				rod(self,a+Vector3.UP*h,a+Vector3(0,h-0.03 if i!=1 else 0.09,0.9),0.043,0.031,bark)
func gibbet(post:Vector3):
	var bark := weathered_wood()
	rod(self,post,post+Vector3.UP*1.6,0.09,0.073,bark)
	rod(self,post+Vector3(-0.18,1.49,0),post+Vector3(1.04,1.49,0),0.075,0.065,bark)
	rod(self,post+Vector3.UP,post+Vector3(0.52,1.48,0),0.043,0.04,bark)
	var rope := finish(Color("926d43"))
	rod(self,post+Vector3(0.87,1.5,0),post+Vector3(0.87,1.05,0),0.014,0.014,rope)
	var ring := TorusMesh.new()
	ring.outer_radius = 0.105
	ring.inner_radius = 0.079
	var loop := put(self,ring,rope,post+Vector3(0.87,0.91,0))
	loop.rotation.x = PI/2
	loop.scale.z = 1.58

var scenery: Array[MeshInstance3D] = []

func build_scenery():
	if not wall_cells.is_empty():
		add_prop(1,Vector2(-1,-6.65),3.4)
		add_prop(0,Vector2(6.65,1.0),3.4)
		add_prop(2,Vector2(6.55,-1.9),1.34)
		add_prop(2,Vector2(-3.5,6.65),1.16)
		add_prop(1,Vector2(-7.8,1.55),2.5)
		add_prop(3,Vector2(6.55,4.3),2.0)
		add_prop(2,Vector2(5.2,-6.5),1.24)
		add_prop(3,Vector2(-4.3,-6.6),2.0)
	else:
		# All accessories stand outside the playable 12 x 12 area.
		add_prop(0,Vector2(-1.19,-7.02),2.8)
		add_prop(1,Vector2(7.06,1.0),2.92)
		add_prop(2,Vector2(1.18,-6.95),1.32)
		add_prop(3,Vector2(7.02,-2.42),2.12)
		add_prop(2,Vector2(-7.02,-3.72),1.02)
		add_prop(3,Vector2(-7.0,-1.5),1.8)
		add_prop(2,Vector2(3.85,7.0),1.17)
		add_prop(1,Vector2(-7.34,3.8),1.45)
	var contacts := PackedVector3Array()
	for prop in scenery:
		var foot:Vector3 = prop.get_meta("foot")
		contacts.append(Vector3(foot.x,foot.z,prop.mesh.size.x))
	soil.set_shader_parameter("contacts",contacts)

func add_prop(index:int, location:Vector2, width:float):
	var rect:Rect2 = [Rect2(0,0,603,645),Rect2(604,0,650,650),Rect2(0,649,593,520),Rect2(596,730,658,440),Rect2(0,0,851,887),Rect2(865,399,909,488)][index]
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://preview/gallows/sculpt.gdshader")
	mat.set_shader_parameter("figures",preload("res://preview/gallows/kit.png") if index<4 else preload("res://preview/gallows/slate.png"))
	mat.set_shader_parameter("region",Vector4(rect.position.x,rect.position.y,rect.size.x,rect.size.y))
	mat.set_shader_parameter("mounted",true)
	mat.set_shader_parameter("ruin",index==0)
	mat.set_shader_parameter("tint",Color("aba69e"))
	var quad := QuadMesh.new()
	quad.size = rect.size*(width/rect.size.x)
	quad.center_offset.y = quad.size.y*0.42
	var foot := Vector3(location.x,0.036 if wall_cells.is_empty() else 0.008,location.y)
	if index>=4:
		foot.y = 0.015
		mat.set_shader_parameter("root_blend",0.78 if index==4 else 0.65)
		quad.center_offset.y = quad.size.y*(0.31 if index==4 else 0.22)
		if index==4: quad.center_offset.x = -width*0.17
		mat.set_shader_parameter("tint",Color("dedbda") if index==4 else Color("c6c4c0"))
		mat.set_shader_parameter("flipped",index==5 and location.x<0)
	if dusk: mat.set_shader_parameter("tint",Color("817e85") if index!=5 else Color("75717a"))
	var prop := put(self,quad,mat,foot)
	prop.set_meta("foot",foot)
	prop.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scenery.append(prop)
	var cast := put(self,quad,mat,foot)
	cast.rotation.y = sun.rotation.y
	cast.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

const MEADOW_MIN_ZOOM := 0.70

func meadow_min() -> float:
	if rows==side: return MEADOW_MIN_ZOOM
	var viewport_size := get_viewport().get_visible_rect().size
	return minf(0.399,0.226*viewport_size.x/viewport_size.y)

func road_back() -> Vector3:
	return Vector3(-0.48,0.515 if low_view else 0.85,1).normalized()

func road_aim() -> Vector3:
	# Centre the projected corners, compensating for the nearer edge.
	var down := Vector3(-0.48,0,1).normalized()
	return down+Vector3.UP.cross(down)*0.24

const ROAD_OVERVIEW_SCALE := 0.91

func road_min_zoom() -> float:
	return road_overview_zoom() / (1.10 if framed_field else 1.0)

func road_overview_zoom() -> float:
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var basis := Basis.looking_at(-road_back())
	var span := 0.0
	for x in [-center.x,center.x]:
		for z in [-center.y,center.y]:
			var p := basis.inverse()*(Vector3(x,0,z)-road_aim())
			span = maxf(span,maxf(absf(p.x)/aspect,absf(p.y))*45.0/(45.0-p.z))
	# Widen the full-board shot to reserve room above play for the HUD.
	return ROAD_OVERVIEW_SCALE*0.92*3.63/span

func road_headroom() -> float:
	# Anchor the bottom corner at its previous screen height in both views.
	var basis := Basis.looking_at(-road_back())
	var near_corner := basis.inverse()*(Vector3(-center.x,0,center.y)-road_aim())
	var overview := road_overview_zoom()
	var span := 3.63*ROAD_OVERVIEW_SCALE/overview
	var offset := clampf(near_corner.y+0.96*span*(45.0-near_corner.z)/45.0,0.0,0.09*span)
	var extra := (offset-near_corner.y)*(1.0/ROAD_OVERVIEW_SCALE-1.0)
	return offset+extra*(1.0-smoothstep(1.0,1.5,zoom/overview))

const OPENING_ZOOM_FACTOR := 1.25

func reset_view(opening: bool = false):
	zoom = 1.01 if not wall_cells.is_empty() else (meadow_min() if classic else (0.55 if large else 1.05))
	if rows!=side: zoom = meadow_min()*(1.08 if painted_busts else 1.38)
	if painted_busts and side==14 and rows==10: zoom = road_min_zoom() if relief_test else meadow_min()*1.55
	if opening and relief_test:
		zoom = road_overview_zoom()*OPENING_ZOOM_FACTOR
	focus = Vector3.ZERO
	update_view()

func update_view():
	if relief_test: zoom = maxf(zoom,road_min_zoom())
	var aim := focus+Vector3.UP*0.35
	if classic: aim += Vector3(-0.6,0,0.6)
	if relief_test: aim = focus+road_aim()+Basis.looking_at(-road_back()).y*road_headroom()
	elif rows!=side: aim += Vector3(-0.69,0,1.44)*(1.0-smoothstep(meadow_min(),0.55,zoom))
	var back := road_back() if rows!=side else Vector3(-1,0.515 if low_view else 1.05,1).normalized()
	camera.position = aim+back*45.0
	camera.look_at(aim)
	var previous := focus
	limit_focus()
	camera.position += focus-previous
	for prop in scenery:
		var foot:Vector3 = prop.get_meta("foot")
		prop.rotation = camera.rotation
		prop.position = foot+(camera.position-foot).normalized()*0.96
	camera.fov = rad_to_deg(2*atan(3.63/(45.0*zoom)))

func world(p:Vector2) -> Vector3:
	return Vector3(p.x-center.x,0,p.y-center.y)

func project(p:Vector2) -> Vector2:
	return camera.unproject_position(world(p))

func pick(pixel:Vector2) -> Vector2:
	var ray := camera.project_ray_normal(pixel)
	var start := camera.project_ray_origin(pixel)
	var point := start-ray*(start.y/ray.y)
	return Vector2(point.x,point.z)+center

func limit_focus():
	if relief_test:
		limit_road_view()
		return
	if rows!=side:
		var travel := Vector3(center.x,0,center.y)*clampf((zoom-meadow_min())/0.53,0.0,1.0)
		focus = focus.clamp(-travel,travel)
		return
	if not classic:
		focus = focus.limit_length(half*1.25 if large else 3.5)
		return
	# Limit the two screen axes separately. At close range also stay
	# inside the diamond, so diagonal dragging cannot leave the board.
	var size := get_viewport().get_visible_rect().size
	var span := 3.63/zoom
	var radius := half*sqrt(2.0)
	var right := Vector3(1,0,1).normalized()
	var down := Vector3(-1,0,1).normalized()
	var dx := maxf(0.0,radius+0.65-span*size.x/size.y)
	var dy := maxf(0.0,radius+1.0-span/absf(camera.global_basis.z.y))
	var x := clampf(focus.dot(right),-dx,dx)
	var y := clampf(focus.dot(down),-dy,dy)
	focus = right*x+down*y
	var inset := 0.6+1.0/zoom
	focus = focus.clamp(Vector3(-half+inset,0,-half+inset),Vector3(half-inset,0,half-inset))

func limit_road_view():
	# Keep the visible ground trapezoid within the widest shot. Its near
	# corners leave the least horizontal clearance when panning sideways.
	var right := camera.basis.x
	var back := camera.basis.z
	var down := Vector3(back.x,0,back.z).normalized()
	var wide := 3.63/(45.0*road_min_zoom())
	var current := 3.63/(45.0*zoom)
	var slope := down.dot(back)
	var height := camera.position.y
	var near_depth := height/(back.y+current*slope)
	var far_depth := height/(back.y-current*slope)
	var toward := near_depth*(wide-current)/(back.y+wide*slope)
	var away := far_depth*(wide-current)/(back.y-wide*slope)
	focus = focus.clamp(Vector3(-center.x,0,-center.y),Vector3(center.x,0,center.y))
	# At board scale allow only small framing adjustments. Return the
	# cropped distance to the pan budget as the player zooms in.
	var aspect := get_viewport().get_visible_rect().size.aspect()
	var span := 3.63/zoom
	var board_span := 3.63/0.74
	var trim := smoothstep(road_min_zoom(),maxf(0.74,road_min_zoom()+0.01),zoom)
	var vertical := (0.38*trim+maxf(0.0,board_span-span))/back.y
	var horizontal := 0.52*trim+maxf(0.0,board_span*16.0/9.0-span*aspect)
	var y := clampf(focus.dot(down),-minf(away,vertical),minf(toward,vertical))
	var width := minf(horizontal,(near_depth*(wide-current)-y*slope*wide)*aspect)
	focus = down*y+right*clampf(focus.dot(right),-width,width)

func pan(delta:Vector2):
	focus += world(pick(Vector2.ZERO))-world(pick(delta))
	update_view()

func magnify(factor:float, cursor:Vector2):
	var before := pick(cursor)
	var minimum := meadow_min() if classic else (0.46 if large else 0.85)
	zoom = clampf(zoom*factor,road_min_zoom() if relief_test else minimum,2.6)
	update_view()
	focus += world(before)-world(pick(cursor))
	update_view()

func mount_piece(base:Node3D, sheet:Texture2D, rect:Rect2, foot:Vector2, unit:float, black_cloth:bool) -> Node3D:
	var card := QuadMesh.new()
	card.size = rect.size*unit
	var offset := (rect.get_center()-foot)*unit
	card.center_offset = Vector3(offset.x,-offset.y,0)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://preview/gallows/ash.gdshader") if ash_figures else preload("res://preview/gallows/sculpt.gdshader")
	paint.set_shader_parameter("figures",sheet)
	paint.set_shader_parameter("region",Vector4(rect.position.x,rect.position.y,rect.size.x,rect.size.y))
	var figure := put(base,card,paint,Vector3.ZERO)
	figure.name = "Bust"
	figure.rotation = camera.rotation
	figure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if ash_figures: return base
	paint.set_shader_parameter("mounted",true)
	paint.set_shader_parameter("black_cloth",black_cloth)
	paint.set_shader_parameter("low_view",low_view)
	# The visible card is offset toward the lens. Cast from the actual
	# footprint instead, with a vertical silhouette facing the key light.
	var caster := put(base,card,paint,Vector3.ZERO)
	caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	caster.rotation.y = sun.rotation.y
	caster.scale.y = 1.20 if not low_view else 1.08
	return base

var guard_disk: CylinderMesh
const GUARD_HEIGHT := 0.179
const RELIEF_GUARD_SCALE := 1.095

func painted_piece(base:Node3D,u:Dictionary,tier:int) -> Node3D:
	var undead:bool = u.type=="pale_lady" or u.type.begins_with("hollow_skeleton")
	var fitted:bool = u.type=="hollow_skeleton_sword" and tier==1
	var bandit:bool = u.type in ["scavenger","vagrant","raider","butcher"] and u.get("figure","")!="sun_knight"
	var enamel := ShaderMaterial.new()
	var plinth:MeshInstance3D
	if fitted or bandit:
		if guard_disk == null:
			guard_disk = CylinderMesh.new()
			guard_disk.top_radius = 0.38
			guard_disk.bottom_radius = 0.38
			guard_disk.height = GUARD_HEIGHT
			guard_disk.radial_segments = 128
			guard_disk.rings = 16
		enamel.shader = preload("res://preview/gallows/guard_plinth.gdshader")
		enamel.set_shader_parameter("dusty_paint",material_test)
		if outlaw_road: enamel.set_shader_parameter("road_half_width",half)
		if bandit:
			enamel.set_shader_parameter("atlas",preload("res://preview/gallows/rat_plinths.png"))
			enamel.set_shader_parameter("rat_tier",clampi(tier,1,3))
		else:
			enamel.set_shader_parameter("atlas",preload("res://preview/gallows/undead_plinths.png"))
		plinth = put(base,guard_disk,enamel,Vector3.UP*GUARD_HEIGHT*0.5)
	elif undead:
		var disk := CylinderMesh.new()
		disk.top_radius = 0.38
		disk.bottom_radius = 0.38
		disk.height = 0.15
		enamel.shader = preload("res://preview/gallows/ossuary.gdshader")
		enamel.set_shader_parameter("atlas",preload("res://preview/gallows/undead_plinths.png"))
		enamel.set_shader_parameter("center_x",[359.0,1036.0,1717.0][clampi(tier,1,3)-1])
		plinth = put(base,disk,enamel,Vector3.UP*disk.height*0.5)
	else:
		var human := preload("res://preview/gallows/Carved.gd").new().sculpt("human_base")
		enamel.shader = preload("res://preview/gallows/carved.gdshader")
		enamel.set_shader_parameter("grain",HEATH)
		plinth = put(base,human,enamel,Vector3.ZERO)
	plinth.name = "Plinth"
	plinth.rotation.y = camera.rotation.y
	plinth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	# Pixel coordinates of the lowest belt point, relative to the full sheet.
	var sheet:Texture2D = preload("res://preview/gallows/ash.png")
	var bounds:Rect2
	var waist:Vector2
	var unit:float
	var clip := false
	var draped:bool = bandit and u.type in ["scavenger","vagrant"]
	if u.get("figure","")=="sun_knight":
		sheet = preload("res://preview/gallows/sun_bust.png")
		bounds = Rect2(276,0,850,1060)
		waist = Vector2(687,1046)
		unit = 0.000965
	elif draped:
		sheet = preload("res://preview/gallows/road_cloaks.png")
		var scavenger:bool = u.type=="scavenger"
		var half_sheet := sheet.get_size()*Vector2(0.5,1)
		bounds = Rect2(Vector2.ZERO if scavenger else Vector2(half_sheet.x,0),half_sheet)
		waist = Vector2(410,825) if scavenger else Vector2(1164,825)
		unit = 0.00118 if scavenger else 0.00120
	elif ASH_REGIONS.has(u.type):
		var region:Vector4 = ASH_REGIONS[u.type]
		bounds = Rect2(region.x,190,region.y-region.x,455)
		waist = Vector2(region.z,626)
		unit = 0.76/region.w
		clip = true
	else:
		sheet = HOST
		waist = HOST_ANCHORS[u.type]
		bounds = Rect2((waist/418).floor()*418,Vector2(418,418))
		unit = 0.0023
	# Match the human bust height around the waist, leaving the plinth unchanged.
	var bust_scale := RELIEF_GUARD_SCALE if relief_test and fitted else 1.0
	unit *= bust_scale
	var card := QuadMesh.new()
	card.size = bounds.size*unit
	var offset := (bounds.get_center()-waist)*unit
	card.center_offset = Vector3(offset.x,-offset.y-0.114,0)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://preview/gallows/painted_bust.gdshader")
	paint.set_shader_parameter("dusty_paint",material_test)
	if relief_test:
		paint.set_shader_parameter("flat_paint",true)
	if outlaw_road: paint.set_shader_parameter("road_half_width",half)
	paint.set_shader_parameter("sheet",sheet)
	paint.set_shader_parameter("grain",HEATH)
	paint.set_shader_parameter("region",Vector4(bounds.position.x,bounds.position.y,bounds.size.x,bounds.size.y))
	paint.set_shader_parameter("trim_base",clip)
	paint.set_shader_parameter("round_shield",u.type=="hollow_skeleton_sword")
	paint.set_shader_parameter("summoned",sheet==HOST)
	if fitted:
		paint.set_shader_parameter("fitted",true)
	var figure := put(base,card,paint,Vector3.UP*(0.17 if undead else 0.11))
	if fitted or bandit:
		# Project the waist onto the inset, following the pitch of the board camera.
		if bandit:
			var pitch := absf(camera.rotation.x)
			var depth := 0.235 if tier>1 else 0.258
			if draped:
				depth = 0.298
				paint.set_shader_parameter("seat_depth",depth*sin(pitch))
			figure.position.y = GUARD_HEIGHT + (0.114-depth*sin(pitch))/cos(pitch)
		else:
			card.center_offset.y += 0.114 - 0.266*abs(sin(camera.rotation.x))
			figure.position.y = GUARD_HEIGHT
	figure.name = "Bust"
	figure.rotation = camera.rotation
	figure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return base

func make_piece(u:Dictionary,tier:int=1) -> Node3D:
	var base := Node3D.new()
	add_child(base)
	if campaign_figures:
		var kind := str(u.type).trim_prefix("hollow_").trim_prefix("bound_")
		if not u.corpse and kind in ["skeleton_sword","skeleton","skeleton_bow","skeleton_spear","scavenger","vagrant"]:
			var visual := u.duplicate()
			visual.type = "hollow_"+kind if kind.begins_with("skeleton") else kind
			return painted_piece(base,visual,tier)
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://preview/gallows/carved.gdshader")
		paint.set_shader_parameter("grain",HEATH)
		var figure := put(base,CampaignPieces.new().model("corpse" if u.corpse else kind,u.team=="undead"),paint,Vector3.ZERO)
		figure.name = "Bust"
		figure.rotation.y = camera.rotation.y + (-0.25 if u.team=="undead" else 0.25)
		return base
	if painted_busts and u.type in ["raider","butcher"]:
		return painted_piece(base,u,tier)
	if carved and (ASH_REGIONS.has(u.type) or u.type in ["hollow_skeleton","hollow_skeleton_bow","hollow_skeleton_spear"]):
		if painted_busts: return painted_piece(base,u,tier)
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://preview/gallows/carved.gdshader")
		paint.set_shader_parameter("grain",HEATH)
		var mesh:ArrayMesh
		if u.get("figure","")=="sun_knight":
			mesh = preload("res://preview/gallows/SunKnight.gd").new().build()
		else:
			mesh = preload("res://preview/gallows/Carved.gd").new().sculpt(u.type)
		var figure := put(base,mesh,paint,Vector3.ZERO)
		figure.name = "Bust"
		figure.rotation.y = camera.rotation.y
		figure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return base
	if ash_figures and ASH_REGIONS.has(u.type):
		var bounds:Vector4 = ASH_REGIONS[u.type]
		var rect := Rect2(bounds.x,190,bounds.y-bounds.x,530)
		return mount_piece(base,preload("res://preview/gallows/ash.png"),rect,Vector2(bounds.z,624),0.76/bounds.w,false)
	if has_plinth(u.type):
		var foot:Vector2 = LOW_FOOT[u.type] if low_view else FOOT[u.type]
		var split := 664.0 if low_view else 633.0
		var origin := Vector2(627 if foot.x>627 else 0,split if foot.y>split else 0.0)
		var size := Vector2(627,split if origin.y==0 else 1254.0-split)
		var sheet := LOW_FIELD if low_view else FIELD
		# Scale by the base diameter so longer weapons don't shrink the figure.
		var diameter := (450.0 if low_view else 388.0) if origin.y==0 else (480.0 if low_view else 438.0)
		if u.type == "hollow_skeleton_sword":
			sheet = SWORD_GUARD
			size = Vector2(887,887)
			origin = Vector2(887,0) if low_view else Vector2.ZERO
			diameter = 633.0 if low_view else 594.0
		if not wall_cells.is_empty():
			sheet = preload("res://preview/gallows/breach.png")
			foot = BREACH_FOOT[u.type]
			origin = Vector2(627 if foot.x>627 else 0,624 if foot.y>624 else 0)
			size = Vector2(627,624 if origin.y==0 else 630)
			diameter = 415.0 if u.type=="pale_lady" else 437.0
		var unit := (0.79 if u.type=="pale_lady" else 0.75)/diameter
		return mount_piece(base,sheet,Rect2(origin,size),foot,unit,u.team=="undead" and wall_cells.is_empty())
	var plastic := finish(Color("19191b"))
	if classic:
		plastic = finish(Color("24283b") if u.team=="undead" else Color("712827"))
		var gold := finish(Color("bc9053"),0.44)
		for y in [0.015,0.096]:
			var band := CylinderMesh.new()
			band.top_radius = 0.357 if y<0.05 else 0.336
			band.bottom_radius = band.top_radius
			band.height = 0.009
			put(base,band,gold,Vector3.UP*y)
		var stud := SphereMesh.new()
		stud.radius = 0.015
		stud.height = 0.03
		for i in 16:
			var a := i*TAU/16
			put(base,stud,gold,Vector3(0.344*cos(a),0.055,0.344*sin(a)))
	plastic.roughness = 0.68
	for layer in [[0.0,0.013,0.34,0.355],[0.013,0.098,0.355,0.333],[0.098,0.111,0.333,0.317]]:
		var disk := CylinderMesh.new()
		disk.radial_segments = 64
		disk.bottom_radius = layer[2]
		disk.top_radius = layer[3]
		disk.height = layer[1]-layer[0]
		put(base,disk,plastic,Vector3.UP*(layer[1]+layer[0])*0.5)
	var material := ShaderMaterial.new()
	material.shader = preload("res://preview/gallows/ash.gdshader") if ash_figures else preload("res://preview/gallows/sculpt.gdshader")
	if not ash_figures:
		material.set_shader_parameter("black_cloth",large and not classic and u.team=="undead")
	var painted := moor_figures and MOOR_WAIST.has(u.type)
	var anchor:Vector2 = MOOR_WAIST[u.type] if painted else HOST_ANCHORS[u.type] if classic else ANCHORS[u.type]
	var col := floori(anchor.x/418.0)
	var row := floori(anchor.y/418.0)
	var top:int = [0,429,812][row]
	var bottom:int = [426,809,1236][row]
	if classic:
		top = [0,420,812][row]
		bottom = [417,810,1230][row]
	var rect := Rect2(col*418,top,418,bottom-top)
	var unit := 0.00244 if u.type != "pale_lady" else 0.00268
	if classic: unit = 0.00263 if u.type != "pale_lady" else 0.00282
	if painted:
		rect = Rect2(627 if anchor.x>627 else 0,627 if anchor.y>627 else 0,627,627)
		unit = 0.00136 if u.type=="pale_lady" else 0.00130
	var sheet := preload("res://preview/gallows/moor_figures.png") if painted else HOST if classic else CAST
	if painted and rows!=side:
		sheet = preload("res://preview/gallows/march.png")
		anchor = MARCH_WAIST[u.type]
		rect = Rect2(627 if anchor.x>627 else 0,580 if anchor.y>580 else 0,627,674 if anchor.y>580 else 580)
		unit = 0.00154
	if light_test:
		material.set_shader_parameter("twilight",true)
		material.set_shader_parameter("flat_paint",flat_paint)
	material.set_shader_parameter("figures",sheet)
	material.set_shader_parameter("region",Vector4(rect.position.x,rect.position.y,rect.size.x,rect.size.y))
	if not ash_figures: material.set_shader_parameter("waist",anchor.x-rect.position.x)
	var shape := QuadMesh.new()
	shape.subdivide_width = 48
	shape.subdivide_depth = 12
	shape.size = rect.size*unit
	shape.center_offset = Vector3((rect.get_center().x-anchor.x)*unit,(anchor.y-rect.get_center().y)*unit,0)
	var bust := put(base,shape,material,Vector3.UP*0.102)
	bust.name = "Bust"
	bust.rotation = Vector3(-0.32,camera.rotation.y,0)
	bust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	return base

func fill(p:Vector2i,color:Color):
	if p.x<0 or p.x>=side or p.y<0 or p.y>=rows: return
	fills[p.x+side*p.y] = color.srgb_to_linear()

func border(cells:Array,color:Color):
	for p in cells:
		if p.x<0 or p.x>=side or p.y<0 or p.y>=rows: continue
		var i:int = p.x+side*p.y
		ink[i] = color.srgb_to_linear()
		edges[i] = Vector4(float(not cells.has(p+Vector2i.LEFT)),float(not cells.has(p+Vector2i.UP)),float(not cells.has(p+Vector2i.RIGHT)),float(not cells.has(p+Vector2i.DOWN)))

var uploaded_fills := PackedColorArray()
var uploaded_lift := Vector2(-1,0)
var uploaded_edges := PackedVector4Array()
var uploaded_ink := PackedColorArray()
var uploaded_centers := PackedVector2Array()
var uploaded_count := -1

func flush_tiles():
	if fills != uploaded_fills:
		soil.set_shader_parameter("fills",fills)
		uploaded_fills = fills.duplicate()
	if edges != uploaded_edges:
		soil.set_shader_parameter("edges",edges)
		uploaded_edges = edges.duplicate()
	if ink != uploaded_ink:
		soil.set_shader_parameter("ink",ink)
		uploaded_ink = ink.duplicate()

func sync(game):
	lens.size = game.get_viewport_rect().size
	fills.fill(Color.TRANSPARENT)
	edges.fill(Vector4.ZERO)
	ink.fill(Color.TRANSPARENT)
	var seen := {}
	var centers := PackedVector2Array()
	var lifted := Vector2(-1,0)
	for u in game.ordered_visible_units():
		if (u.corpse and not campaign_figures) or not supports(u.type): continue
		seen[u.id] = true
		var appearance := str(u.type)+str(u.corpse)
		if pieces.has(u.id) and pieces[u.id].get_meta("appearance","") != appearance:
			pieces[u.id].free()
			pieces.erase(u.id)
		if not pieces.has(u.id):
			# The untiered commander uses the three-skull ornament only in this preview.
			var tier := 1
			if painted_busts:
				tier = int(game.shown.definitions.get(u.type,{}).get("tier",3 if u.type=="pale_lady" else 1))
			pieces[u.id] = make_piece(u,tier)
			pieces[u.id].set_meta("appearance",appearance)
		var model:Node3D = pieces[u.id]
		var pos: Vector2 = game.animated_cell(u)
		model.position = world(pos+Vector2(0.5,0.5))
		model.position.y += game.piece_lift(u.id)
		if u.id==game.actor_effect:
			model.position += Vector3(1,0,1)*sin(game.progress*PI)*0.08*(1 if u.team=="undead" else -1)
		var fleeing:bool = u.id==game.fleeing_unit.get("id","")
		if (not ash_figures or outlaw_road or relief_test) and (not fleeing or game.progress < 0.92):
			if model.position.y > 0.0: lifted = Vector2(centers.size(),model.position.y)
			centers.append(Vector2(model.position.x,model.position.z))
		var bust := model.get_node("Bust") as MeshInstance3D
		if has_plinth(u.type) and not carved:
			# Offset along the viewing ray so the near edge clears the ground.
			bust.position = (camera.position-model.position).normalized()*0.48
		if not bust.has_meta("rest_rotation"): bust.set_meta("rest_rotation",bust.rotation)
		bust.rotation = bust.get_meta("rest_rotation")
		if u.id==game.hit_effect: bust.rotation.z += sin(game.progress*TAU*2)*sin(game.progress*PI)*0.07
		var collision:bool = u.id==game.motion_id and game.motion_kind=="collision"
		if collision: bust.rotation.z += sin(game.progress*PI)*0.09
		var impact:bool = collision and game.progress>=game.IMPACT_START and game.progress<=game.IMPACT_END
		var tint := Color("ff7564") if u.id==game.hit_effect or impact else Color.WHITE
		if u.get("morale_collapsed",false): tint = Color("adb3bc")
		if model.get_meta("last_tint",Color.TRANSPARENT) != tint:
			bust.material_override.set_shader_parameter("tint",tint)
			if painted_busts and model.has_node("Plinth"):
				model.get_node("Plinth").material_override.set_shader_parameter("tint",tint)
			model.set_meta("last_tint",tint)
		if fleeing:
			var fade := smoothstep(0.58,1.0,game.progress)
			bust.material_override.set_shader_parameter("fade",fade)
			for child in model.get_children():
				if child.material_override == bust.material_override: continue
				if child.material_override is ShaderMaterial:
					child.material_override.set_shader_parameter("fade",fade)
					continue
				var mat := child.material_override as StandardMaterial3D
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.albedo_color.a = 1.0-fade
	sync_bone_piles(game.shown.units)
	sync_entanglement_chains(game.ordered_visible_units())
	var count := mini(27,centers.size())
	if lifted != uploaded_lift:
		soil.set_shader_parameter("lifted",lifted)
		uploaded_lift = lifted
	if count != uploaded_count:
		soil.set_shader_parameter("count",count)
		uploaded_count = count
	centers.resize(27)
	if centers != uploaded_centers:
		soil.set_shader_parameter("centers",centers)
		uploaded_centers = centers.duplicate()
	for id in pieces.keys():
		if not seen.has(id):
			pieces[id].queue_free()
			pieces.erase(id)


func sync_entanglement_chains(units: Array):
	var visible_units := {}
	for u in units:
		if u.alive and not u.corpse and pieces.has(u.id): visible_units[u.id] = u
	var active := {}
	for id in visible_units:
		var u: Dictionary = visible_units[id]
		for target_id in u.get("entangled_targets",[]):
			if not visible_units.has(target_id) or target_id == id: continue
			var pair := [str(id),str(target_id)]
			pair.sort()
			var key := str(pair)
			if active.has(key): continue
			active[key] = true
			if not entanglement_chains.has(key):
				var chain := EntanglementChain.new()
				add_child(chain)
				entanglement_chains[key] = chain
			entanglement_chains[key].bind_between(pieces[pair[0]].position,pieces[pair[1]].position)
	for key in entanglement_chains.keys():
		if not active.has(key):
			entanglement_chains[key].queue_free()
			entanglement_chains.erase(key)


# Pure scenery: dead undead remain in the observation but never occupy a cell.
func sync_bone_piles(units: Array):
	var active := {}
	for u in units:
		if u.alive or u.corpse or u.team != "undead" or u.get("fled",false): continue
		var key := str(u.position)
		active[key] = true
		if bone_piles.has(key): continue
		if bone_material == null:
			bone_material = StandardMaterial3D.new()
			bone_material.albedo_texture = load("res://assets/effects/scattered_bones.svg")
			bone_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			bone_material.roughness = 1.0
			bone_material.cull_mode = BaseMaterial3D.CULL_DISABLED
			bone_mesh = PlaneMesh.new()
			bone_mesh.size = Vector2(0.78,0.78)
			bone_mesh.material = bone_material
		var pile := MeshInstance3D.new()
		pile.mesh = bone_mesh
		pile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(pile)
		pile.position = world(Vector2(u.position[0]+0.5,u.position[1]+0.5))+Vector3.UP*0.018
		pile.rotation.y = float(absi(key.hash())%360)*PI/180.0
		bone_piles[key] = pile
	for key in bone_piles.keys():
		if not active.has(key):
			bone_piles[key].queue_free()
			bone_piles.erase(key)
