extends "res://preview/gallows/Wilderness.gd"

var timber := SurfaceTool.new()
var wood_rng := RandomNumberGenerator.new()
var roots:Array[Vector2] = []
var muted_verge := false
var clear_camp := false
var material_test := false

func outcrop(p:Vector2,size:float):
	# Move the rocks beyond the tents without changing the scatter seed.
	if clear_camp and p.x > -2.4 and p.x < 4.3 and p.y > 6.3 and p.y < 12.0:
		p.y += 6.0
	super.outcrop(p,size)

func paint(color:=Color.WHITE) -> ShaderMaterial:
	if material_test:
		return miniature_paint(0,color)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://preview/gallows/carved.gdshader")
	mat.set_shader_parameter("grain",preload("res://preview/gallows/heath.png"))
	mat.set_shader_parameter("scenery",true)
	mat.set_shader_parameter("muted_verge",muted_verge)
	mat.set_shader_parameter("pigment",color)
	return mat

func miniature_paint(layer:int,color:=Color.WHITE) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://preview/gallows/miniature.gdshader")
	mat.set_shader_parameter("grain",preload("res://preview/gallows/heath.png"))
	mat.set_shader_parameter("pigment",color)
	mat.set_shader_parameter("layer",layer)
	return mat

# Keep the original verge clearance without stretching individual props.
func verge(p:Vector2) -> Vector2:
	if extent == Vector2(12.5,7.5): return p
	var ref := Vector2(12.5,7.5)
	return p.clamp(-ref,ref)*extent/ref + (p-p.clamp(-ref,ref))

var gallows_anchor := Vector3.ZERO

func landmarks(board):
	material_test = board.material_test
	clear_camp = board.relief_test and extent == Vector2(7,5)
	muted_verge = board.painted_busts
	wood_rng.seed = 2525
	timber.begin(Mesh.PRIMITIVE_TRIANGLES)
	var contacts := PackedVector3Array()
	for site in [Vector3(-3.1,0.91,-8.55),Vector3(-15.6,0.84,2.8),Vector3(14.4,0.95,-4.6),
			Vector3(-10.8,0.67,-10.1),Vector3(6.6,0.78,-10.4),Vector3(7.6,0.87,11.3)]:
		var p := verge(Vector2(site.x,site.z))
		if material_test and roots.is_empty():
			p.y -= 0.78
			site.y = 1.32
		roots.append(p)
		tree(ground(p),site.y,wood_rng.randf_range(-1.2,1.2))
		contacts.append(Vector3(p.x,p.y,1.36*site.y))
	if not board.painted_busts:
		contacts.append(Vector3(-6.9,-8.15,0.52))
	var rock := verge(Vector2(13.7,3.6))
	contacts.append(Vector3(rock.x,rock.y,1.37))
	contacts.resize(8)
	board.soil.set_shader_parameter("contacts",contacts)
	# Reuse the roadside props, with the same paint as the carved wood.
	var first:int = board.get_child_count()
	if not board.painted_busts:
		board.gibbet(Vector3(-6.9,0,-8.15))
	board.split_fence(Vector3(extent.x+0.58,0,-0.5))
	board.split_fence(Vector3(-extent.x-0.74,0,-4.2))
	var oak := paint(Color("705038"))
	var hemp := paint(Color("bb9057"))
	for i in range(first,board.get_child_count()):
		var part:MeshInstance3D = board.get_child(i)
		part.material_override = oak if part.material_override.albedo_texture else hemp

func finish_meshes(board):
	var compact := extent == Vector2(7,5)
	board.soil.set_shader_parameter("compact_road",compact)
	if not compact:
		roadside()
	if board.painted_busts:
		preload("res://preview/gallows/OldRoad.gd").new().dress(board,self)
	if board.painted_busts and not material_test:
		for center in [Vector2(-11,-8.7),Vector2(-13.7,5.4),Vector2(-5,10.8),
				Vector2(8.4,9.2),Vector2(10.7,-8.9),Vector2(14.3,2.5),Vector2(5.1,-9.8)]:
			for j in (3 if compact else 6):
				var q:Vector2 = verge(center)+Vector2(rng.randfn(),rng.randfn()*0.62)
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
	var layers := [timber,grass,rocks]
	for i in layers.size():
		var surface := miniature_paint(i+1) if material_test else mat
		var part:MeshInstance3D = board.put(board,layers[i].commit(),surface,Vector3.ZERO)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if material_test and compact:
		worn_grass(board)

# One decorative mesh, no physics or entries in the tactical grid.
func worn_grass(board):
	grass = SurfaceTool.new()
	grass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var scatter_rng := RandomNumberGenerator.new()
	scatter_rng.seed = 31714
	var count := 0
	# Uneven tongues of dry grass, with gaps on the approaches to the road.
	for patch in [Vector4(-6.91,-3.8,0.96,1.26),Vector4(-4.7,-4.98,1.43,0.65),
			Vector4(-6.82,1.25,0.78,1.55),Vector4(-5.5,4.85,1.6,0.92),
			Vector4(-1.4,4.98,1.2,0.53),Vector4(2.85,4.76,1.16,0.81),
			Vector4(6.78,3.81,0.93,1.5),Vector4(6.99,-1.25,0.65,1.14),
			Vector4(4.93,-4.94,1.68,0.91),Vector4(0.38,-4.88,0.78,0.53),
			Vector4(-4.93,-1.97,0.43,0.24),Vector4(1.93,-3.0,0.51,0.32),
			Vector4(0.14,2.99,0.58,0.25),Vector4(5.04,0.98,0.41,0.31)]:
		var spread := Vector2(patch.z,patch.w)
		for i in int(5+spread.x*spread.y*25):
			var offset := Vector2.from_angle(scatter_rng.randf()*TAU)*sqrt(scatter_rng.randf())
			var center := Vector2(patch.x,patch.y)+offset*spread
			var hue := Color("a18a5a").lerp(Color("baa06a"),scatter_rng.randf())
			for j in scatter_rng.randi_range(2,5):
				var p := center+Vector2(scatter_rng.randfn()*0.11,scatter_rng.randfn()*0.08)
				var h := scatter_rng.randf_range(0.095,0.18)*(1.0-0.36*offset.length())
				rng.seed = scatter_rng.randi()
				if margin(p)>0.12: continue
				if margin(p)< -1.35: h *= 0.57
				# Include blade spread and wind travel around reserved cells.
				var blocked := false
				for cell:Vector2i in board.reserved_ground:
					var delta := (p+extent-Vector2(cell)-Vector2.ONE*0.5).abs()
					if maxf(delta.x,delta.y)<0.9:
						blocked = true
						break
				if blocked: continue
				tuft(p,h,hue,true)
				count += 1
	if count:
		var cover:MeshInstance3D = board.put(board,grass.commit(),miniature_paint(2),Vector3.ZERO)
		cover.name = "DecorativeStubble"
		cover.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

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
	if material_test and gallows_anchor == Vector3.ZERO:
		var saved := wood_rng.state
		hanging_bough(frame*trunk[3],frame*trunk[4])
		wood_rng.state = saved

func hanging_bough(joint:Vector3,_upper:Vector3):
	gallows_anchor = joint+Vector3(1.31,0.52,0.83)
	limb(Transform3D.IDENTITY,[joint,joint+Vector3(0.64,0.39,0.46),
		gallows_anchor,gallows_anchor+Vector3(0.52,0.12,0.12)],0.14,0.04)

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
	var detailed := material_test and r*frame.basis.x.length()>0.052
	if detailed:
		# Preserve the branch layout while refining the original silhouette.
		for k in (path.size()-1)*sides: wood_rng.randf()
		var curve:Array[Vector3] = []
		var steps := 4 if r>0.18 else 2
		for k in path.size()-1:
			var a:Vector3 = path[k]
			for j in steps:
				curve.append(a.cubic_interpolate(path[k+1],path[maxi(0,k-1)],path[mini(k+2,path.size()-1)],float(j)/steps))
		curve.append(path.back())
		path = curve
		sides = 24 if r>0.18 else 12
	for i in path.size():
		var tangent:Vector3 = (path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]).normalized()
		if absf(tangent.dot(axis))>0.98: axis = Vector3.RIGHT if absf(tangent.x)<0.9 else Vector3.UP
		var across := tangent.cross(axis).normalized()
		axis = across.cross(tangent)
		var ring:Array[Vector3] = []
		for j in sides:
			var a := TAU*j/sides+0.23*i
			var radius := lerpf(r,tip,float(i)/(path.size()-1))*(1.0+0.17*(j%2))
			if detailed:
				var t := float(i)/(path.size()-1)
				a = TAU*j/sides+0.52*t+0.11*sin(t*7.0)
				var flute := 0.078*cos(5.0*a-2.0*t)+0.044*sin(9.0*a+3.0*t)
				var root := (0.38+0.18*cos(4.0*a))*(1.0-smoothstep(0.0,0.26,t)) if r>0.18 else 0.0
				radius=lerpf(r,tip,t)*(1.04+flute+root+0.08*sin(12.0*t+2.0*a))
			ring.append(frame*(path[i]+(axis*cos(a)+across*sin(a))*radius))
		if i>0:
			for j in sides:
				var n := (last[j]-last[j-1]).cross(ring[j]-last[j]).normalized()
				timber.set_normal(n)
				var shade := 0.13+0.08*sin(4.7*j+i*0.3) if detailed else 0.2*(j%2)+wood_rng.randf()*0.11
				timber.set_color(Color("765a44").darkened(shade))
				for pt in [last[j-1],last[j],ring[j],last[j-1],ring[j],ring[j-1]]:
					if material_test:
						var prior:bool = pt==last[j-1] or pt==last[j]
						var centre:Vector3 = frame*path[i-1 if prior else i]
						var radial:Vector3 = centre.direction_to(pt)
						timber.set_normal((radial+0.55*n*signf(n.dot(radial))).normalized())
						timber.set_uv(Vector2(float(i-1 if prior else i)*0.41,0.0 if pt==last[j-1] or pt==ring[j-1] else 1.0))
					timber.add_vertex(pt)
		last = ring

var stone_origin := Vector3.ZERO

func stone(p:Vector2,size:float):
	if material_test: stone_origin = ground(p)
	super.stone(p,size)

func stone_faces(peak:Vector3,base:PackedVector3Array,rim:PackedVector3Array,size:float):
	if not material_test or size<0.20:
		super.stone_faces(peak,base,rim,size)
		return
	# Round the shoulder of each large rock, retaining broken planes on top.
	var steps := 3 if size>0.4 else 2
	var prev: Array[Vector3] = []
	for i in 7*steps+1:
		var k := floori(float(i)/steps)%7
		var t := float(i%steps)/steps
		var a := base[k].cubic_interpolate(base[(k+1)%7],base[k-1],base[(k+2)%7],t)
		var b := rim[k].cubic_interpolate(rim[(k+1)%7],rim[k-1],rim[(k+2)%7],t)
		var chip := size*0.032*sin(5.7*(i%(7*steps))+peak.x*6.0)
		var column:Array[Vector3] = [a,a.lerp(b,0.53)+stone_origin.direction_to(a)*size*0.074,
			b.lerp(a,0.16)+Vector3.UP*chip,b.lerp(peak,0.14),b.lerp(peak,0.56)-Vector3.UP*chip]
		if i>0:
			for j in range(1,column.size()):
				face(column[j],column[j-1],prev[j-1])
				face(column[j],prev[j-1],prev[j])
			face(peak,column.back(),prev.back())
		prev=column

func face(a:Vector3,b:Vector3,c:Vector3):
	var n := (b-a).cross(c-a).normalized()
	for p:Vector3 in [a,c,b]:
		var normal := n
		if material_test:
			var radial := (p-stone_origin)*Vector3(1,1.35,1.5)
			normal = n.lerp(radial.normalized(),0.58).normalized()
		rocks.set_normal(normal)
		rocks.set_color(Color("574e49").lerp(Color("837a6f"),maxf(0,normal.y)))
		rocks.add_vertex(p)

func tuft(p:Vector2,height:float,color:Color,trampled:=false):
	var foot := ground(p)
	if trampled: foot.y = 0.002
	for i in 8:
		var v := Vector3(rng.randf()-0.5,0,rng.randf()-0.5)
		var root := foot+v*0.19
		var w := Vector3(0.017,0,0.008)*rng.randf_range(0.65,1.3)
		if material_test: w *= 1.35
		var stem := Vector3.UP*height*rng.randf_range(0.55,1.18)
		var bend := (v*1.25+Vector3.RIGHT*0.27)*height
		if trampled:
			w *= 0.42
			stem *= 0.79
			bend += Vector3(0.26,0,-0.15)*height
		var joint := root+stem*0.62+bend*0.31
		var tip := root+stem+bend
		var hue := color.darkened(rng.randf_range(0.01,0.18))
		# Keep the random sequence and patch placement; simplify subpixel grass blades.
		if lightweight and i%2 != 0: continue
		grass.set_normal(Vector3(v.x,0.81,0.59).normalized())
		var blade := [root-w,root+w,tip] if lightweight else [root-w,root+w,joint,root+w,joint+w,joint,joint,joint+w,tip]
		for point in blade:
			if material_test:
				# All vertices of a blade share the same wind sample at the root.
				var t := clampf((point.y-root.y)/stem.y,0.0,1.0)
				grass.set_uv(Vector2(root.x,root.z))
				grass.set_uv2(Vector2(stem.y*t*t,t))
			grass.set_color(hue.darkened(0.54*clampf(1.0-(point.y-root.y)/stem.y,0,1)))
			grass.add_vertex(point)
