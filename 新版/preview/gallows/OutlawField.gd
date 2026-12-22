extends "res://preview/gallows/CarvedField.gd"

# Footprints include the cart shafts, tent ropes and fire ring.
const SITES = [
	["gallows",Vector2(-6.65,-6.28),-0.27,0.91,Vector2(1.15,0.55)],
	["cart",Vector2(8.65,0.45),-1.28,0.75,Vector2(1.22,2.1)],
	["shelter",Vector2(1.28,8.26),-1.22,1.0,Vector2(2.06,2.23)],
	["ashes",Vector2(-1.56,8.04),0.24,0.88,Vector2(0.79,0.69)]
]

func paint(color:=Color.WHITE) -> ShaderMaterial:
	var mat := super.paint(color)
	mat.set_shader_parameter("field_extent",extent)
	mat.set_shader_parameter("road_half_width",extent.x)
	mat.set_shader_parameter("tint",Color("b9b6b4"))
	return mat

func landmarks(board):
	muted_verge = true
	timber.begin(Mesh.PRIMITIVE_TRIANGLES)
	wood_rng.seed = 174
	var contacts := PackedVector3Array()
	for site in [Vector3(-9.2,1.05,-5.2),Vector3(-10.45,0.62,-3.6),
			Vector3(-3.8,0.73,-7.35),Vector3(-2.7,0.38,-7.96),
			Vector3(9.95,0.82,-3.25),Vector3(-8.95,0.43,4.45)]:
		var p := Vector2(site.x,site.z)
		roots.append(p)
		tree(ground(p),site.y,wood_rng.randf_range(-1.2,1.2))
		contacts.append(Vector3(p.x,p.y,1.28*site.y))
	contacts.resize(8)
	board.soil.set_shader_parameter("contacts",contacts)
	board.soil.set_shader_parameter("compact_road",true)
	board.soil.set_shader_parameter("outlaw_road",true)
	board.soil.set_shader_parameter("continuous_ground",board.relief_test)
	board.soil.set_shader_parameter("road_half_width",extent.x)

func clear_ground(p:Vector2) -> bool:
	if margin(p)<0.2: return false
	for site in SITES:
		var delta:Vector2 = (p-site[1]).abs()
		if site[0]=="gallows":
			if delta.length()<0.32: return false
		elif delta.x<site[4].x and delta.y<site[4].y: return false
	for root in roots:
		if root.distance_to(p)<0.42: return false
	return true

func scatter():
	grass.begin(Mesh.PRIMITIVE_TRIANGLES)
	rocks.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 480:
		var p := Vector2(rng.randf_range(-15,15),rng.randf_range(-12,12))
		if not clear_ground(p): continue
		var h := rng.randf_range(0.14,0.42)
		var straw := Color("74644c").lerp(Color("ab915e"),rng.randf())
		for j in 10:
			var q := p+Vector2(rng.randfn()*0.53,rng.randfn()*0.17)
			if clear_ground(q): tuft(q,h*rng.randf_range(0.5,1.1),straw)
	for p in [Vector2(-8.4,2.1),Vector2(-4.1,6.4),Vector2(5.9,7.5),Vector2(2,-7.4)]:
		outcrop(p,rng.randf_range(0.35,0.62))

func finish_meshes(board):
	var props := RoadProps.new()
	props.rng.seed = 492
	props.cloth = Color("595143")
	var shadows := PackedVector4Array()
	for site in SITES:
		var p:Vector2 = site[1]
		props.frame = Transform3D(Basis(Vector3.UP,site[2]).scaled(Vector3.ONE*site[3]),ground(p))
		props.mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		match site[0]:
			"gallows": props.gallows()
			"cart": props.wagon(true)
			"shelter": props.shelter()
			"ashes": props.ashes()
		var part := board.put(board,props.mesh.commit(),paint(),Vector3.ZERO) as MeshInstance3D
		part.name = "Road_"+site[0]
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shadows.append(Vector4(p.x,p.y,site[4].x,site[4].y))
	board.soil.set_shader_parameter("road_count",shadows.size())
	shadows.resize(8)
	board.soil.set_shader_parameter("road_sites",shadows)
	for layer in [timber,grass,rocks]:
		var part:MeshInstance3D = board.put(board,layer.commit(),paint(),Vector3.ZERO)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

class RoadProps extends "res://preview/gallows/OldRoad.gd":
	# A bust is about 0.9 tiles high and 0.7 across. Keep the middle
	# of the doorway open, with room to crouch and sleep lengthwise.
	func shelter():
		var ridge := Vector3(0,1.64,1.44)
		var back := Vector3(-0.08,1.18,-1.44)
		beam(back-Y*1.65,back,0.053,DARK)
		beam(back-Z*0.14,ridge+Z*0.16,0.046,DARK)
		# A folded bedroll inside the entrance, clear of the guy ropes.
		beam(Vector3(-0.48,0.075,0.84),Vector3(0.26,0.075,0.84),0.095,Color("443a2e"),0.15)
		for s:int in [-1,1]:
			var pole := Vector3(0.93*s,-0.16,1.39)
			beam(pole,ridge-X*s*0.06+Y*0.10,0.041,WOOD)
			var last:Array[Vector3] = []
			for i in 13:
				var t := i/12.0
				var crest := back.lerp(ridge,t)+Y*0.052
				var sag := sin(PI*t)*0.13
				var fold := rng.randf_range(-0.035,0.035)
				var row:Array[Vector3] = [crest,
					Vector3(s*(0.53+fold),crest.y*0.71-sag,crest.z),
					Vector3(s*(1.03+fold),0.52-sag,crest.z),
					Vector3(s*(1.35+fold),-0.12,crest.z)]
				if i==12 or i==0:
					for j in 3:
						beam(row[j],row[j+1],0.016,HEM)
						var corner := Vector3(s*0.72 if i==12 else 0,-0.1,crest.z)
						var tie := crest.lerp(corner,0.63)+X*s*0.09
						face(row[j],row[j+1],corner,tie,cloth.darkened(0.24))
					var peg := Vector3(s*1.78,0.16,crest.z)
					beam(peg-Y*0.39,peg+Y*0.09,0.036,DARK)
					beam(row[2],peg,0.013,HEMP)
				if i>0:
					for j in 3:
						var c := cloth.lightened(0.055*(2-j)).darkened(rng.randf()*0.09)
						if s==1: face(last[j],row[j],row[j+1],last[j+1],c)
						else: face(row[j],last[j],last[j+1],row[j+1],c)
				last = row
		for i in 4:
			rim(ridge+Y*(i*0.022-0.06),X,Z,0.09,0.013,HEMP,8)

	func gallows():
		var top := Vector3(-0.22,2.6,0)
		beam(-Y*0.2,top+Y*0.16,0.124,DARK)
		beam(top-X*0.31,top+X*1.83-Y*0.12,0.115,DARK)
		beam(top-Y*0.95+X*0.08,top+X*0.79-Y*0.04,0.08,DARK)
		var knot := top+X*1.42-Y*0.97
		beam(top+X*1.42,knot,0.028,HEMP)
		rim(knot-Y*0.27,X*0.66,Y,0.28,0.028,HEMP)
		crow(top+X*0.3+Y*0.1)

	func ashes():
		for i in 8:
			var dir := X.rotated(Y,i*TAU/8)
			rubble(dir*0.44,Vector3(0.13,0.09,0.12),IRON)
			beam(dir*0.34+Y*0.045,dir*0.055+Y*0.07,0.047,Color("322d2a"))
		for i in 3:
			rim(X*0.68+Y*(0.03+0.04*i),X,Z,0.09+i*0.023,0.023,DARK,10)
