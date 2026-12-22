extends "res://preview/gallows/CarvedField.gd"

# Roadside dressing for test 31. Each entry is (x, z, yaw).
const OAKS = [Vector3(-5.61,-6.42,-0.38),Vector3(-7.04,-6.68,0.82),Vector3(-4.37,-6.59,-1.05)]
const CAMPS = [Vector3(10.26,-2.19,-1.06),Vector3(10.14,-1.62,-0.91),Vector3(10.04,-2.08,0.04)]
const FOREGROUND = [Vector3(1.56,6.83,0.03),Vector3(2.53,8.25,-0.87),Vector3(1.19,8.22,-0.16)]
var variant := 0

func footprint(site:Vector3) -> Vector4:
	return Vector4(site.x,site.y,cos(site.z),-sin(site.z))

func landmarks(board):
	for arg in OS.get_cmdline_user_args():
		if arg in ["--layout=A","--layout=B","--layout=C"]:
			variant = ["--layout=A","--layout=B","--layout=C"].find(arg)
	material_test = true
	board.soil.set_shader_parameter("soft_track",variant == 0)
	if variant == 0:
		board.soil.set_shader_parameter("shelter",footprint(CAMPS[0]))
		board.soil.set_shader_parameter("scavenger_site",footprint(FOREGROUND[0]))
	muted_verge = true
	wood_rng.seed = 2525
	timber.begin(Mesh.PRIMITIVE_TRIANGLES)
	var oak:Vector3 = OAKS[variant]
	var p := Vector2(oak.x,oak.y)
	roots.append(p)
	tree(ground(p),[1.37,1.52,1.18][variant],oak.z)
	if variant == 0:
		tree(ground(Vector2(-9.36,1.04)),0.53,0.72)
		tree(ground(Vector2(-2.71,-9.26)),0.29,-0.8)
		tree(ground(Vector2(9.62,3.37)),0.38,0.19)
		fallen_bough()
		exposed_roots()
	if variant == 1:
		tree(ground(Vector2(-3.46,-8.53)),0.70,-0.9)
	if variant == 2:
		tree(ground(Vector2(-8.22,-4.53)),0.61,0.35)
	var contacts := PackedVector3Array([Vector3(p.x,p.y,1.65)])
	contacts.resize(8)
	board.soil.set_shader_parameter("contacts",contacts)

# A low fork follows the bank behind the ribs, tapering into the grass.
func fallen_bough():
	var a := ground(Vector2(4.28,7.52))
	var b := ground(Vector2(3.65,7.43))+Vector3.UP*.13
	var c := ground(Vector2(2.96,7.65))+Vector3.UP*.18
	var d := ground(Vector2(2.33,7.54))+Vector3.UP*.08
	limb(Transform3D.IDENTITY,[a,b,c,d,ground(Vector2(1.36,7.84))],.107,.012)
	limb(Transform3D.IDENTITY,[b,b+Vector3(-.19,.34,-.19),b+Vector3(-.56,.51,-.29),
		b+Vector3(-.65,.69,-.36)],.053,.006)
	limb(Transform3D.IDENTITY,[c,c+Vector3(-.29,.11,.26),c+Vector3(-.85,.05,.35)],.043,.005)
	limb(Transform3D.IDENTITY,[d,d+Vector3(-.17,.21,-.08),d+Vector3(-.55,.27,-.05)],.026,.004)

func exposed_roots():
	var oak:Vector3 = OAKS[0]
	var foot := ground(Vector2(oak.x,oak.y))
	for branch in [
		[Vector2(-.48,.43),Vector2(-.86,.56),Vector2(-1.58,1.01)],
		[Vector2(-.02,.55),Vector2(.27,.88),Vector2(.09,1.32)],
		[Vector2(.55,.3),Vector2(.91,.69),Vector2(1.55,.94)]]:
		var a := ground(Vector2(oak.x,oak.y)+branch[0])+Vector3.UP*.11
		var b := ground(Vector2(oak.x,oak.y)+branch[1])+Vector3.UP*.065
		var c := ground(Vector2(oak.x,oak.y)+branch[2])
		limb(Transform3D.IDENTITY,[foot+Vector3.UP*.38,a,b,c],.18,.012)
		limb(Transform3D.IDENTITY,[a,a.lerp(c,.44)+Vector3(-.21,.02,.055),c-Vector3(.36,0,.17)],.062,.006)

func hanging_bough(joint:Vector3,upper:Vector3):
	if variant != 0:
		super.hanging_bough(joint,upper)
		return
	gallows_anchor = upper+Vector3(-1.25,1.13,0.53)
	limb(Transform3D.IDENTITY,[upper,upper+Vector3(-0.54,0.77,0.33),
		gallows_anchor,gallows_anchor+Vector3(-0.55,0.11,-0.17)],0.15,0.042)

	# A low sweeping crown carries the eye over the graves into the clearing.
	var a := joint+Vector3(0.93,0.81,0.23)
	var b := a+Vector3(0.88,0.18,0.53)
	var c := b+Vector3(0.62,0.34,0.18)
	limb(Transform3D.IDENTITY,[joint,a,b,c,c+Vector3(0.81,0.08,0.43)],0.155,0.019)
	limb(Transform3D.IDENTITY,[b,b+Vector3(0.57,-0.09,0.42),
		b+Vector3(1.13,0.06,0.76)],0.066,0.008)
	limb(Transform3D.IDENTITY,[c,c+Vector3(0.21,0.33,0.04),
		c+Vector3(0.59,0.48,0.28)],0.052,0.006)

func miniature_paint(layer:int,color:=Color.WHITE) -> ShaderMaterial:
	var mat := super.miniature_paint(layer,color)
	if variant == 0:
		mat.set_shader_parameter("windswept",true)
		mat.set_shader_parameter("shelter",footprint(CAMPS[0]))
		mat.set_shader_parameter("scavenger_site",footprint(FOREGROUND[0]))
	return mat

func sites() -> Array:
	var tent:Vector3 = CAMPS[variant]
	var foreground:Vector3 = FOREGROUND[variant]
	var grave:Vector2 = [Vector2(-3.98,-6.24),Vector2(-3.98,-6.28),Vector2(-5.78,-6.01)][variant]
	var cache:Vector2 = [Vector2(9.51,-4.57),Vector2(10.01,-4.02),Vector2(8.93,-4.82)][variant]
	var props := [
		["camp",tent.x,tent.y,tent.z,1.94,1.62],
		["cache",cache.x,cache.y,-0.25,1.09,0.72],
		["wreck",foreground.x,foreground.y,foreground.z,1.84,1.19],
		["oak_graves",grave.x,grave.y,-0.40 if variant == 0 else -0.38,1.12,0.66],
		["discard",-6.33,6.51,-0.82,0.75,0.33],
		["discard",8.23,2.58,-1.13,0.67,0.31]
	]

	if variant == 0:
		props[2] = ["carrion",foreground.x,foreground.y,foreground.z]
	if variant == 2:
		props.append(["lean_to",7.02,-6.58,-0.24,1.28,1.14])
	if variant == 1:
		props.append(["marker",-7.94,1.18,-0.28,0.58,0.41])
	return props

func scatter():
	grass.begin(Mesh.PRIMITIVE_TRIANGLES)
	rocks.begin(Mesh.PRIMITIVE_TRIANGLES)
	for rock in [Vector3(-8.59,2.25,0.69),Vector3(-7.95,2.76,0.35),
			Vector3(-5.28,6.92,0.48),Vector3(-1.83,-7.93,0.49),
			Vector3(9.57,2.39,0.51),Vector3(8.91,4.68,0.35),Vector3(2.81,-7.32,0.57)]:
		outcrop(Vector2(rock.x,rock.y),rock.z)
	# Short, broken tufts next to the mud, taller clumps behind them.
	for i in 1390:
		var p := Vector2(rng.randf_range(-13,13),rng.randf_range(-11,11))
		var edge := margin(p)
		if edge < 0.2: continue
		var mass := 0.5+0.25*sin(p.x*1.75+p.y)+0.25*cos(p.y*2.42-p.x*0.5)
		if mass < 0.26: continue
		if i%4==0: stone(p,rng.randf_range(0.045,0.15))
		var h := rng.randf_range(0.14,0.33)*(0.55+mass*0.78)
		var shade := Color("716044").lerp(Color("b69a61"),rng.randf())
		for j in rng.randi_range(3,9):
			var q := p+Vector2(rng.randfn()*0.36,rng.randfn()*0.19)
			if margin(q)>0.12: tuft(q,h*rng.randf_range(0.58,1.16),shade)

	if variant == 0:
		stone(Vector2(-8.76,1.74),0.83)
		stone(Vector2(-8.19,1.49),0.38)
		# Each patch thins out towards the open mud.
		for bank in [Vector4(-9.44,2.85,-7.54,1.41),Vector4(-6.39,7.72,-4.28,5.38),
				Vector4(-3.03,-8.07,-1.88,-5.59),Vector4(2.24,-7.92,1.79,-5.51),
				Vector4(10.04,2.84,7.55,1.37),Vector4(-2.17,8.37,-1.83,5.72)]:
			verge_patch(Vector2(bank.x,bank.y),Vector2(bank.z,bank.w))

		# Short overlapping runs follow the perimeter, leaving irregular gaps.
		for side in [-1,1]:
			grass_edge(Vector2(0,side * (extent.y+0.92)),Vector2.RIGHT,extent.x)
			grass_edge(Vector2(side * (extent.x+0.92),0),Vector2.DOWN,extent.y)

		# Tufts break up the long straight silhouettes at ground level.
		fringe(FOREGROUND[0],Vector2(-.57,.34),Vector2(.26,.15),.22)
		fringe(FOREGROUND[0],Vector2(.19,.24),Vector2(.62,.2),.33)
		fringe(FOREGROUND[0],Vector2(1.28,0.54),Vector2(0.4,0.24),0.21)
		for ledge in [Vector3(4.65,8.12,0.44),Vector3(5.25,7.76,0.27),
				Vector3(-7.91,-1.83,0.38),Vector3(-8.41,-1.35,0.21),
				Vector3(0.38,-6.88,0.23),Vector3(7.94,3.94,0.32)]:
			outcrop(Vector2(ledge.x,ledge.y),ledge.z)
		fringe(CAMPS[0],Vector2(1.36,0.34),Vector2(0.19,0.85),0.29)
		fringe(CAMPS[0],Vector2(-1.34,0.74),Vector2(0.26,0.48),0.23)

		# Broken runs of stones connect each landmark to the surrounding earth.
		for rock in [Vector3(-4.46,-5.97,.23),Vector3(-4.21,-5.9,.16),Vector3(-4.03,-5.95,.09),
				Vector3(-3.49,-6.09,.18),Vector3(-3.28,-6.02,.115),Vector3(-3.06,-5.93,.07),
				Vector3(3.94,7.56,.42),Vector3(3.72,7.77,.24),Vector3(3.36,7.86,.19),
				Vector3(2.92,7.66,.12),Vector3(-.62,7.54,.29),Vector3(-.36,7.42,.17),
				Vector3(-.18,7.51,.11),Vector3(-.8,7.32,.115)]:
			stone(Vector2(rock.x,rock.y),rock.z)
		fringe(FOREGROUND[0],Vector2(-1.78,.64),Vector2(.56,.18),.29)
		fringe(FOREGROUND[0],Vector2(1.83,.7),Vector2(.67,.27),.32)

		edge_details()

# Broken islands of scree and weeds. The taller ends sit outside the board.
func edge_details():
	for patch in [
		Vector4(-6.98,-5.42,-4.63,-4.79),Vector4(-3.17,-5.54,-1.11,-4.85),
		Vector4(1.94,-5.63,.41,-4.94),Vector4(4.45,-5.43,6.72,-4.9),
		Vector4(7.63,-3.49,6.98,-2.18),Vector4(7.56,.97,6.82,-.52),
		Vector4(7.81,3.69,6.92,4.8),Vector4(6.06,5.54,4.14,4.87),
		Vector4(2.45,5.62,.32,4.82),Vector4(-2.87,5.48,-1.44,4.91),
		Vector4(-5.82,5.69,-4.19,4.81),Vector4(-7.55,3.67,-6.9,2.57),
		Vector4(-7.66,.93,-6.79,-1.16),Vector4(-7.56,-3.74,-6.85,-2.72)]:
		var start := Vector2(patch.x,patch.y)
		var end := Vector2(patch.z,patch.w)
		var axis := start.direction_to(end)
		var size := rng.randf_range(.21,.37)
		var hue := Color("89804b").lerp(Color("b3935d"),rng.randf())
		for i in 6:
			var q := start.lerp(end,i*.13)+axis.orthogonal()*rng.randf_range(-.21,.16)
			var radius := size*pow(.72,i)
			if margin(q)>radius*1.2: stone(q,radius)
		for i in 64:
			var t := rng.randf()
			var q := start.lerp(end,t)+axis.orthogonal()*(.13*sin(7*t)+rng.randfn()*(.25-.12*t))
			var gap := margin(q)
			if gap<-.23: continue
			if gap>.08 and i%5==0: stone(q,rng.randf_range(.04,minf(.115,gap*.78)))
			var growth := smoothstep(-.16,.51,gap)
			var h := (.072+.23*growth)*rng.randf_range(.68,1.26)
			if gap>.16 and i%7==1:
				weed(q,h,hue)
			else:
				tuft(q,h,hue,gap<.09)

	# Dry seed heads only on the exposed banks, not around the hearth.
	for clump in [Vector2(-7.48,-1.82),Vector2(-2.74,-5.61),Vector2(1.53,-5.75),
			Vector2(7.56,2.95),Vector2(3.84,5.56),Vector2(-2.23,5.69)]:
		for i in 13:
			var q:Vector2 = clump+Vector2(rng.randfn()*.29,rng.randfn()*.135)
			if margin(q)>.26: seed_head(q,rng.randf_range(.25,.54))
	# Small drifts of leaves caught in roots and the leeward side of stones.
	for drift in [Vector2(-6.43,-5.23),Vector2(-4.67,-5.1),Vector2(-7.16,-2.02),
			Vector2(-7.09,2.06),Vector2(-5.15,5.16),Vector2(1.97,5.26),Vector2(7.2,2.71)]:
		for i in 32:
			var q:Vector2 = drift+Vector2(rng.randfn()*.39,rng.randfn()*.21)
			if margin(q)<-.18: continue
			var d := Vector3.RIGHT.rotated(Vector3.UP,rng.randf()*TAU)*rng.randf_range(.04,.112)
			var w := d.cross(Vector3.UP)*.45
			var mid := ground(q)+Vector3.UP*.028
			var raised := mid+Vector3.UP*.015
			grass.set_uv(q)
			grass.set_uv2(Vector2(-1.0,0.0)) # Loose leaf, UV holds its pivot.
			grass.set_normal(Vector3.UP)
			var color := Color("755038").lerp(Color("ad884c"),rng.randf())
			for point in [mid-d,mid+w,raised,raised,mid+w,mid+d,mid-d,raised,mid-w,mid-w,raised,mid+d]:
				grass.set_color(color if point==raised else color.darkened(.26))
				grass.add_vertex(point)

func seed_head(q:Vector2,h:float):
	var base := ground(q)
	var wind := Vector3(rng.randf_range(-.28,.55),1,rng.randf_range(-.29,.25))
	var end := base+wind*h
	var w := Vector3(.009,0,.004)
	var ear := end+wind*.13+Vector3.RIGHT*.036
	grass.set_uv(q)
	grass.set_normal(Vector3.UP)
	for pt:Vector3 in [base-w,base+w,end-w,end-w,end+w,base+w,end-w*2.3,end+w*2.3,ear]:
		var t := clampf((pt.y-base.y)/(h+.13),0,1)
		grass.set_uv2(Vector2(h*t*t,t))
		grass.set_color(Color("59462d").lerp(Color("b09460"),t))
		grass.add_vertex(pt)

# Wide, folded dock leaves contrast with the fine upright grass.
func weed(q:Vector2,h:float,hue:Color):
	var base := ground(q)
	for i in 9:
		var dir := Vector3.RIGHT.rotated(Vector3.UP,i*2.4+rng.randf_range(-.32,.32))
		var scale := h*rng.randf_range(.67,1.2)
		var center := base+(dir*.34+Vector3.UP*.53)*scale
		var edge := dir.cross(Vector3.UP)*scale*.15
		var tip := base+(dir*.91+Vector3.UP*rng.randf_range(.18,.86))*scale
		var fold := center+Vector3.UP*scale*.14
		grass.set_uv(q)
		for sign_side in [-1,1]:
			var outer:Vector3 = center+edge*sign_side
			grass.set_normal((Vector3.UP+edge*sign_side*6).normalized())
			for point:Vector3 in [base,outer,fold,fold,outer,tip]:
				var t := clampf(point.distance_to(base)/scale,0,1)
				grass.set_uv2(Vector2(.4*h*t*t,t))
				grass.set_color(hue.lerp(Color("595435"),.45).darkened(.55*(1-t)))
				grass.add_vertex(point)

func fringe(site:Vector3,offset:Vector2,spread:Vector2,h:float):
	for i in 37:
		var delta := Vector2.from_angle(rng.randf()*TAU)*sqrt(rng.randf())
		var q := Vector2(site.x,site.y)+(offset+delta*spread).rotated(-site.z)
		if margin(q)>0.18:
			tuft(q,h*(1.25-0.66*delta.length()),Color("897349"))

func tuft(p:Vector2,height:float,color:Color,trampled:=false):
	if variant == 0:
		var patch := FOREGROUND[0]
		var d := (p-Vector2(patch.x,patch.y)).rotated(patch.z)
		height *= 0.56+0.44*smoothstep(0.39,1.08,Vector2((d.x+0.22)*0.65,d.y*2.4).length())
		var face := (d-Vector2(-1.22,.21)).rotated(-.33)
		var snout := Vector2(clampf(face.x,-.48,0.0),0.0)
		height *= 0.04+0.96*smoothstep(0.17,0.36,face.distance_to(snout))
		height *= .15+.85*smoothstep(.14,.35,d.distance_to(Vector2(1.06,.015)))
	super.tuft(p,height,color,trampled)

func grass_edge(center:Vector2,axis:Vector2,span:float):
	var outward := center.normalized()
	for i in int(span*23):
		var u := rng.randf_range(-span,span)
		var wave := sin(u*1.65+center.x+center.y)
		if wave < -0.14 and i%4!=0: continue
		var anchor := center+axis*u+outward*(0.48*wave+0.36*sin(3.1*u))
		var tone := Color("756342").lerp(Color("aa8e59"),rng.randf())
		for j in 3:
			var q := anchor+axis*rng.randfn()*0.38+outward*rng.randfn()*0.25
			if margin(q)<0.16: continue
			if q.distance_squared_to(Vector2(8.33,-0.24))<0.88: continue
			tuft(q,rng.randf_range(0.12,0.27),tone)

func verge_patch(start:Vector2,end:Vector2):
	for i in 5:
		var t := i/5.0
		var p := start.lerp(end,t)+Vector2.from_angle(rng.randf()*TAU)*0.27
		stone(p,lerpf(0.56,0.08,t)*rng.randf_range(0.6,1.2))
	for i in 76:
		var t := rng.randf()
		var p := start.lerp(end,t)+Vector2(rng.randfn(),rng.randfn())*(0.64-0.39*t)
		if margin(p)<0.16: continue
		if i%6==0: stone(p,rng.randf_range(0.045,0.12))
		tuft(p,rng.randf_range(0.19,0.39)*(1.0-0.57*t),Color("8d7348"))
