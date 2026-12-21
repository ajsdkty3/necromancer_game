extends "res://preview/gallows/Wilderness.gd"

var timber := SurfaceTool.new()
var wood_rng := RandomNumberGenerator.new()
var roots:Array[Vector2] = []
var muted_verge := false

func paint(color:=Color.WHITE) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://preview/gallows/carved.gdshader")
	mat.set_shader_parameter("grain",preload("res://preview/gallows/heath.png"))
	mat.set_shader_parameter("scenery",true)
	mat.set_shader_parameter("muted_verge",muted_verge)
	mat.set_shader_parameter("pigment",color)
	return mat

func landmarks(board):
	muted_verge = board.painted_busts
	wood_rng.seed = 2525
	timber.begin(Mesh.PRIMITIVE_TRIANGLES)
	var contacts := PackedVector3Array()
	for site in [Vector3(-3.1,0.91,-8.55),Vector3(-15.6,0.84,2.8),Vector3(14.4,0.95,-4.6),
			Vector3(-10.8,0.67,-10.1),Vector3(6.6,0.78,-10.4),Vector3(7.6,0.87,11.3)]:
		var p := Vector2(site.x,site.z)
		roots.append(p)
		tree(ground(p),site.y,wood_rng.randf_range(-1.2,1.2))
		contacts.append(Vector3(p.x,p.y,1.36*site.y))
	if not board.painted_busts:
		contacts.append(Vector3(-6.9,-8.15,0.52))
	contacts.append(Vector3(13.7,3.6,1.37))
	contacts.resize(8)
	board.soil.set_shader_parameter("contacts",contacts)
	# Reuse the roadside props, with the same paint as the carved wood.
	var first:int = board.get_child_count()
	if not board.painted_busts:
		board.gibbet(Vector3(-6.9,0,-8.15))
	board.split_fence(Vector3(13.08,0,-0.5))
	board.split_fence(Vector3(-13.24,0,-4.2))
	var oak := paint(Color("705038"))
	var hemp := paint(Color("bb9057"))
	for i in range(first,board.get_child_count()):
		var part:MeshInstance3D = board.get_child(i)
		part.material_override = oak if part.material_override.albedo_texture else hemp

func finish_meshes(board):
	roadside()
	if board.painted_busts:
		preload("res://preview/gallows/OldRoad.gd").new().dress(board,self)
		for center in [Vector2(-11,-8.7),Vector2(-13.7,5.4),Vector2(-5,10.8),
				Vector2(8.4,9.2),Vector2(10.7,-8.9),Vector2(14.3,2.5),Vector2(5.1,-9.8)]:
			for j in 6:
				var q:Vector2 = center+Vector2(rng.randfn(),rng.randfn()*0.62)
				if margin(q)<0.68: continue
				tree(ground(q),rng.randf_range(0.19,0.45),rng.randf()*TAU)
				for i in 16:
					var patch := q+Vector2.from_angle(rng.randf()*TAU)*rng.randf()
					if margin(patch)>0.15: tuft(patch,rng.randf_range(0.21,0.52),Color("997842"))
	for p in roots:
		for i in 19:
			var q := p+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(0.26,0.85)
			if margin(q)>0.2:
				tuft(q,rng.randf_range(0.11,0.27),Color("ab874f"))
				if i%4==0: stone(q,rng.randf_range(0.08,0.17))
	var mat := paint()
	for layer in [timber,grass,rocks]:
		var part:MeshInstance3D = board.put(board,layer.commit(),mat,Vector3.ZERO)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# Low scatter only. Leave the ruts clear and the outer grass taller.
func roadside():
	for i in 240:
		var p := Vector2(rng.randf_range(-12.4,12.4),rng.randf_range(-7.4,7.4))
		var offset := absf(p.y+0.32*p.x-0.78*sin(p.x*0.42)-0.24*cos(p.x*0.83))
		if offset<1.12: continue
		var fringe := smoothstep(-2.5,0.0,margin(p))
		if offset>2.5 and fringe<0.18 and rng.randf()<0.69: continue
		for j in rng.randi_range(3,8):
			var q := p+Vector2(rng.randfn()*0.32,rng.randfn()*0.14)
			if j%3==0:
				tuft(q,rng.randf_range(0.055,0.095)+0.09*fringe,Color("ac905e"))
			else:
				stone(q,rng.randf_range(0.035,0.103)+0.062*fringe)
		if i%6==0:
			var a := ground(p)+Vector3.UP*0.029
			var b := a+Vector3(0.33,0,0.18).rotated(Vector3.UP,rng.randf()*TAU)
			splinter(a,b,0.023,Color("704932"))
			splinter(a.lerp(b,0.56),b+Vector3(0.11,0,0.14),0.012,Color("704932"))
	# A broken wheel and two lengths of the cart bed on the northern verge.
	var hub := Vector3(-2.52,0.031,-2.76)
	var wood := Color("64442f")
	for i in 20:
		if i in [3,4,5,16]: continue
		var a := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/20)
		var b := Vector3.RIGHT.rotated(Vector3.UP,(i+1)*TAU/20)
		splinter(hub+a*0.53,hub+b*0.53,0.045,wood)
		if i%2==0: splinter(hub,hub+a*0.51,0.023,wood)
	splinter(hub-Vector3.UP*0.04,hub+Vector3.UP*0.055,0.091,Color("544336"))
	splinter(hub+Vector3(-0.84,0,-0.34),hub+Vector3(0.17,0,-0.91),0.066,wood)
	splinter(hub+Vector3(-0.63,0,-0.64),hub+Vector3(0.04,0,-1.04),0.055,wood)
	var ivory := Color("ab9572")
	var spine := Vector3(2.13,0.031,3.86)
	splinter(spine,spine+Vector3(0.72,0,-0.24),0.036,ivory)
	for i in 6:
		var joint := spine+Vector3(0.096,0,-0.032)*i
		for s in [-1,1]:
			if i==2 and s<0: continue
			var elbow := joint+Vector3(0.042*s,0.043,0.11*s)
			splinter(joint,elbow,0.022,ivory)
			splinter(elbow,elbow+Vector3(0.1,-0.063,s*0.12),0.018,ivory)
	for tail in [Vector3(-1.76,0.024,1.47),Vector3(-1.39,0.024,1.86),Vector3(4.03,0.024,-3.06)]:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,rng.randf_range(-0.42,0.8))
		splinter(tail,tail+dir*0.68,0.012,wood)
		splinter(tail,tail+dir*0.13,0.025,ivory)
		splinter(tail+dir*0.65,tail+dir*0.73,0.029,Color("4e4946"))

func splinter(a:Vector3,b:Vector3,r:float,color:Color):
	var axis := a.direction_to(b)
	var side := axis.cross(Vector3.UP if absf(axis.y)<0.95 else Vector3.RIGHT).normalized()
	timber.set_color(color)
	for i in 6:
		var n := side.rotated(axis,TAU*i/6)
		var m := side.rotated(axis,TAU*(i+1)/6)
		timber.set_normal((n+m).normalized())
		for pt in [a+n*r,a+m*r,b+n*r,b+n*r,a+m*r,b+m*r]:
			timber.add_vertex(pt)
		timber.set_normal(axis)
		for pt in [b,b+n*r,b+m*r]: timber.add_vertex(pt)

func tree(foot:Vector3,size:float,yaw:float):
	var frame := Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*size),foot)
	for i in 7:
		var side := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/7+wood_rng.randf_range(-0.3,0.3))
		var end := side.rotated(Vector3.UP,0.33)*wood_rng.randf_range(0.54,1.01)
		limb(frame,[Vector3.UP*0.46,side*0.24+Vector3.UP*0.15,side*0.38,
			end*0.75-Vector3.UP*0.05,end-Vector3.UP*0.21],0.135,0.01)
	var trunk := [Vector3.DOWN*0.16,Vector3(0.13,0.45,0.04),Vector3(0.04,0.88,0.14),
		Vector3(-0.25,1.29,0),Vector3(-0.22,1.62,-0.14),Vector3(-0.46,2.05,-0.1)]
	limb(frame,trunk,0.265,0.095)
	for i in 6:
		var dir := Vector3(1,0,0).rotated(Vector3.UP,2.34*i+yaw)
		var start:Vector3 = trunk[3+i%3]
		fork(frame,start,dir*0.85+Vector3.UP*wood_rng.randf_range(0.38,1.15),0.13-i*0.009,3)

func fork(frame:Transform3D,start:Vector3,dir:Vector3,r:float,depth:int):
	var bend := dir.rotated(Vector3.UP,wood_rng.randf_range(-0.65,0.65))
	var mid := start+bend*0.44
	var end := mid+dir*0.45+Vector3.UP*dir.length()*wood_rng.randf_range(-0.28,0.25)
	limb(frame,[start-dir*0.04,mid,end],r,0.005 if depth==0 else r*0.55)
	if depth==0: return
	var side := dir.rotated(Vector3.UP,wood_rng.randf_range(0.7,1.55))
	side.y = dir.length()*wood_rng.randf_range(0.24,0.88)
	fork(frame,mid,side.normalized()*dir.length()*0.58,r*0.49,depth-1)
	fork(frame,end,dir.rotated(Vector3.UP,-0.48)*0.66,r*0.61,depth-1)

# Tapered polygon rings with alternating bark ridges.
func limb(frame:Transform3D,path:Array,r:float,tip:float):
	var last:Array[Vector3] = []
	var axis := Vector3.BACK
	var sides := 9 if r>0.1 else 5
	for i in path.size():
		var tangent:Vector3 = (path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized()
		if absf(tangent.dot(axis))>0.98: axis = Vector3.RIGHT if absf(tangent.x)<0.9 else Vector3.UP
		var across := tangent.cross(axis).normalized()
		axis = across.cross(tangent)
		var ring:Array[Vector3] = []
		for j in sides:
			var a := TAU*j/sides+0.23*i
			var radius := lerpf(r,tip,float(i)/(path.size()-1))*(1.0+0.17*(j%2))
			ring.append(frame*(path[i]+(axis*cos(a)+across*sin(a))*radius))
		if i>0:
			for j in sides:
				var n := (last[j]-last[j-1]).cross(ring[j]-last[j]).normalized()
				timber.set_normal(n)
				timber.set_color(Color("765a44").darkened(0.2*(j%2)+wood_rng.randf()*0.11))
				for pt in [last[j-1],last[j],ring[j],last[j-1],ring[j],ring[j-1]]:
					timber.add_vertex(pt)
		last = ring

func face(a:Vector3,b:Vector3,c:Vector3):
	var n := (b-a).cross(c-a).normalized()
	rocks.set_normal(n)
	rocks.set_color(Color("574e49").lerp(Color("837a6f"),maxf(0,n.y)))
	for p in [a,c,b]: rocks.add_vertex(p)

func tuft(p:Vector2,height:float,color:Color):
	var foot := ground(p)
	for i in 8:
		var v := Vector3(rng.randf()-0.5,0,rng.randf()-0.5)
		var root := foot+v*0.19
		var w := Vector3(0.017,0,0.008)*rng.randf_range(0.65,1.3)
		var stem := Vector3.UP*height*rng.randf_range(0.55,1.18)
		var bend := (v*1.25+Vector3.RIGHT*0.27)*height
		var joint := root+stem*0.62+bend*0.31
		var tip := root+stem+bend
		var hue := color.darkened(rng.randf_range(0.01,0.18))
		grass.set_normal(Vector3(v.x,0.81,0.59).normalized())
		for point in [root-w,root+w,joint,root+w,joint+w,joint,joint,joint+w,tip]:
			grass.set_color(hue.darkened(0.54*clampf(1.0-(point.y-root.y)/stem.y,0,1)))
			grass.add_vertex(point)
