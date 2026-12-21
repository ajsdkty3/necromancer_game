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
	low_view = not low_view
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

func switch_light():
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

func supports(kind:String) -> bool:
	return ANCHORS.has(kind) or (large and FOOT.has(kind))

var camera := Camera3D.new()
var pieces := {}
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
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 68 if dusk else 55
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 0.6
	var ground := PlaneMesh.new()
	ground.size = Vector2.ONE*(100 if large else 20)
	ground.subdivide_width = 500 if large else 140
	ground.subdivide_depth = ground.subdivide_width
	soil.shader = preload("res://preview/gallows/earth.gdshader")
	soil.set_shader_parameter("dirt",preload("res://preview/gallows/moor.png") if large and not classic else HEATH)
	soil.set_shader_parameter("half_size",half)
	soil.set_shader_parameter("extent",center)
	soil.set_shader_parameter("dusk",dusk)
	put(self,ground,soil,Vector3.ZERO)
	if classic:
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

func decorate():
	var bark := finish(Color("947859"))
	bark.albedo_texture = HEATH
	bark.uv1_scale = Vector3(0.55,0.085,1.0)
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
		var edge := maxf(absf(p.x),absf(p.z))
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
	for i in 4:
		var a := Vector3(half+0.45,0,half-2.35+i*0.88)
		rod(self,a,a+Vector3(0.06,0.69,0.04),0.055,0.043,bark)
		if i<3:
			for h in [0.27,0.49]:
				rod(self,a+Vector3.UP*h,a+Vector3(0,h-0.03 if i!=1 else 0.09,0.9),0.043,0.031,bark)
	var post := Vector3(0.9-half,0,-half-0.46)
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

func reset_view():
	zoom = 1.01 if not wall_cells.is_empty() else (meadow_min() if classic else (0.55 if large else 1.05))
	if rows!=side: zoom = meadow_min()*1.38
	focus = Vector3.ZERO
	update_view()

func update_view():
	var aim := focus+Vector3.UP*0.35
	if classic: aim += Vector3(-0.6,0,0.6)
	if rows!=side: aim += Vector3(-0.69,0,1.44)*(1.0-smoothstep(meadow_min(),0.55,zoom))
	camera.position = aim+Vector3(-0.48 if rows!=side else -1,0.515 if low_view else (0.85 if rows!=side else 1.05),1).normalized()*45.0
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

func pan(delta:Vector2):
	focus += world(pick(Vector2.ZERO))-world(pick(delta))
	update_view()

func magnify(factor:float, cursor:Vector2):
	var before := pick(cursor)
	zoom = clampf(zoom*factor,meadow_min() if classic else (0.46 if large else 0.85),2.6)
	update_view()
	focus += world(before)-world(pick(cursor))
	update_view()

func make_piece(u:Dictionary) -> Node3D:
	var base := Node3D.new()
	add_child(base)
	if large and not classic and FOOT.has(u.type):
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
		var card := QuadMesh.new()
		card.size = size*unit
		var offset := (origin+size*0.5-foot)*unit
		card.center_offset = Vector3(offset.x,-offset.y,0)
		var paint := ShaderMaterial.new()
		paint.shader = preload("res://preview/gallows/sculpt.gdshader")
		paint.set_shader_parameter("figures",sheet)
		paint.set_shader_parameter("region",Vector4(origin.x,origin.y,size.x,size.y))
		paint.set_shader_parameter("mounted",true)
		paint.set_shader_parameter("black_cloth",u.team=="undead" and wall_cells.is_empty())
		paint.set_shader_parameter("low_view",low_view)
		var figure := put(base,card,paint,Vector3.ZERO)
		figure.name = "Bust"
		figure.rotation = camera.rotation
		figure.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The visible card is offset toward the lens. Cast from the actual
		# footprint instead, with a vertical silhouette facing the key light.
		var caster := put(base,card,paint,Vector3.ZERO)
		caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		caster.rotation.y = sun.rotation.y
		caster.scale.y = 1.20 if not low_view else 1.08
		return base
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
	material.shader = preload("res://preview/gallows/sculpt.gdshader")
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
	material.set_shader_parameter("figures",sheet)
	material.set_shader_parameter("region",Vector4(rect.position.x,rect.position.y,rect.size.x,rect.size.y))
	material.set_shader_parameter("waist",anchor.x-rect.position.x)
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

func flush_tiles():
	soil.set_shader_parameter("fills",fills)
	soil.set_shader_parameter("edges",edges)
	soil.set_shader_parameter("ink",ink)

func sync(game):
	lens.size = game.get_viewport_rect().size
	fills.fill(Color.TRANSPARENT)
	edges.fill(Vector4.ZERO)
	ink.fill(Color.TRANSPARENT)
	var seen := {}
	var centers := PackedVector2Array()
	for u in game.ordered_visible_units():
		if u.corpse or not supports(u.type): continue
		seen[u.id] = true
		if not pieces.has(u.id): pieces[u.id] = make_piece(u)
		var model:Node3D = pieces[u.id]
		var pos := Vector2(game.Rules.cell(u.position))
		if u.id==game.motion_id: pos=game.motion_from.lerp(game.motion_to,game.progress)
		model.position = world(pos+Vector2(0.5,0.5))
		if u.id==game.actor_effect:
			model.position += Vector3(1,0,1)*sin(game.progress*PI)*0.08*(1 if u.team=="undead" else -1)
		var fleeing:bool = u.id==game.fleeing_unit.get("id","")
		if not fleeing or game.progress < 0.92:
			centers.append(Vector2(model.position.x,model.position.z))
		var bust := model.get_node("Bust") as MeshInstance3D
		if large and not classic and FOOT.has(u.type):
			# Offset along the viewing ray so the near edge clears the ground.
			bust.position = (camera.position-model.position).normalized()*0.48
		var tint := Color("ff7564") if u.id==game.hit_effect else Color.WHITE
		if u.get("morale_collapsed",false): tint = Color("adb3bc")
		bust.material_override.set_shader_parameter("tint",tint)
		if fleeing:
			var fade := smoothstep(0.58,1.0,game.progress)
			bust.material_override.set_shader_parameter("fade",fade)
			for child in model.get_children():
				if child.material_override == bust.material_override: continue
				var mat := child.material_override as StandardMaterial3D
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.albedo_color.a = 1.0-fade
	soil.set_shader_parameter("count",centers.size())
	centers.resize(24)
	soil.set_shader_parameter("centers",centers)
	for id in pieces.keys():
		if not seen.has(id):
			pieces[id].queue_free()
			pieces.erase(id)
