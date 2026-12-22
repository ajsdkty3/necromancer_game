extends RefCounted

# Bake each cluster in world space so the carved timber shader sees the
# same grain scale and light direction as the trees, even on tilted props.
const STILL_CLOTH = 5
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const WOOD = Color("805d41")
const DARK = Color("523829")
const IRON = Color("564a41")
var cloth := Color("703c32")
const HEMP = Color("806b51")
const HEM = Color("594434")
const STONE = Color("847869")
var rng := RandomNumberGenerator.new()
var mesh := SurfaceTool.new()
var frame := Transform3D.IDENTITY
var surface_detail := false
var terrain
var camp_origin := Vector3.ZERO
var crate_feet := PackedVector4Array()

func dress(board,field):
	surface_detail = board.material_test
	if surface_detail and field.variant == 0:
		terrain = field
		cloth = Color("514c40")
	rng.seed = 2651
	var shadows := PackedVector4Array()
	var sites := [
		["wreck",-6.9,-9.35,-0.75,3.25,1.85],
		["graves",-14.16,-0.3,-1.28,1.65,2.55],
		["cage",14.04,-2.64,-0.2,1.87,1.44],
		["camp",3.35,10.94,-0.76,3.12,2.95],
		["wall",-1.6,10.0,0.14,3.2,1.35],
		["well",0.03,-8.87,-0.36,2.21,1.78],
		["barricade",13.94,5.74,1.22,2.4,1.72],
		["burial",-8.14,9.95,0.27,2.65,1.45]
	]
	if surface_detail: sites = field.sites()
	for site in sites:
		var p := Vector2(site[1],site[2])
		if not surface_detail: p = field.verge(p)
		if not surface_detail and field.extent == Vector2(7,5):
			# Keep the sign and loose wagon boards clear of the outer cells.
			if site[0] == "graves": p.x -= 1.35
			if site[0] == "wreck": p.y -= 0.58
			if board.relief_test:
				# Separate the tents from the wall and clear the low camera's sightline.
				match site[0]:
					"camp": p += Vector2(-0.25,0.85)
					"wall": p = Vector2(-4.85,8.35)
					"burial": p = Vector2(-6.7,6.55)
		var foot:Vector3 = field.ground(p)
		frame = Transform3D(Basis(Y,site[3]),foot)
		if terrain and site[0] == "camp":
			camp_origin = foot
			var smoke := MeshInstance3D.new()
			smoke.name = "HearthSmoke"
			var veil := QuadMesh.new()
			veil.size = Vector2(1.66,1.94)
			smoke.mesh = veil
			var ash := ShaderMaterial.new()
			ash.shader = preload("res://preview/gallows/hearth_smoke.gdshader")
			smoke.material_override = ash
			smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			board.add_child(smoke)
			smoke.position = frame*settle(Vector3(.76,.04,2.64))+Y*1.04
		if site[0] == "carrion":
			# Ground and grass already share its contact shadow in verge_shade.
			preload("res://preview/gallows/VergeRemains.gd").new().build(board,field,frame)
			continue
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		match site[0]:
			"lean_to":
				frame.basis = frame.basis.scaled(Vector3.ONE*0.68)
				tent(true)
			"marker":
				beam(-Y*0.11,Y*1.24,0.068,DARK)
				beam(-X*0.54+Y*0.84,X*0.46+Y*1.13,0.1,WOOD)
				crow(Y*1.22)
			"oak_graves":
				if field.variant == 0:
					cross_at(-X*0.61,1.26,-0.12)
					crow(-X*0.74+Y*0.92,board)
					cross_at(X*0.47+Z*0.16,0.81,0.19)
				else:
					cross_at(-X*0.49,0.93,-0.17)
					cross_at(X*0.32-Z*0.38,1.18,0.13)
			"cache":
				if terrain:
					bedroll(Vector3(-.18,0,.15))
				else:
					crate(Vector3.ZERO)
					crate(-X*0.94+Z*0.39)
					if field.variant == 1: crate(Y*0.62)
			"discard":
				for i in 3:
					var a := Z*i*0.14
					beam(a,a+X*rng.randf_range(0.48,1.05)+Z*rng.randf_range(-0.1,0.35),0.043,DARK,0.07)
			"wreck": wagon(surface_detail,surface_detail and field.variant == 0)
			"graves": roadside()
			"cage": gibbet()
			"camp": camp()
			"wall": wall(10)
			"well": well()
			"barricade": stakes()
			"burial": graves()
		var part:MeshInstance3D = board.put(board,mesh.commit(),field.paint(),Vector3.ZERO)
		part.name = "Road_"+site[0]
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shadows.append(Vector4(p.x,p.y,site[4],site[5]))
		for i in (14 if surface_detail else 34):
			var q := p+Vector2.from_angle(rng.randf()*TAU)*Vector2(site[4],site[5])*rng.randf_range(0.65,1.12)
			if field.margin(q)<0.19: continue
			field.tuft(q,rng.randf_range(0.12,0.39),Color("aa8c4f"))
			if i%4==0: field.stone(q,rng.randf_range(0.11,0.28))
	board.soil.set_shader_parameter("road_sites",shadows)
	board.soil.set_shader_parameter("road_count",shadows.size())
	if surface_detail:
		preload("res://preview/gallows/HangingBones.gd").new().hang(board,field.gallows_anchor,terrain != null)
		crate_feet.resize(6)
		board.soil.set_shader_parameter("crate_feet",crate_feet)

func face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color,kind:=0,flex:=Vector4.ZERO):
	mesh.set_normal(frame.basis*((b-a).cross(c-a)).normalized())
	mesh.set_color(color)
	if surface_detail:
		# UV follows the long axis. Signed dimensions distinguish dressed
		# stone (-x), iron (-y), cloth (zero), and uncut rubble (-x,-y).
		var size := Vector2(a.distance_to(b),a.distance_to(d))
		if kind==0 or kind==STILL_CLOTH: size = Vector2.ZERO
		if kind==2 or kind==4: size.x *= -1
		if kind==3 or kind==4: size.y *= -1
		mesh.set_uv2(size)
		var points := [a,b,c,d]
		for idx in [0,1,2,0,2,3]:
			if kind==0 or kind==STILL_CLOTH:
				# Negative V explicitly marks cloth. Fence cylinders have ordinary UVs.
				mesh.set_uv(Vector2(flex[idx],-1.0))
			else:
				mesh.set_uv(Vector2(float(idx==1 or idx==2),float(idx>=2)))
			var point:Vector3 = frame*points[idx]
			if terrain and kind==0 and point.y < camp_origin.y+0.48:
				var here:Vector3 = terrain.ground(Vector2(point.x,point.z))
				point.y += (here.y-camp_origin.y-0.115)*(1.0-smoothstep(0.11,0.48,point.y-camp_origin.y))
			mesh.add_vertex(point)
		return
	for pt in [a,b,c,a,c,d]: mesh.add_vertex(frame*pt)

# Cut a beam between two points. Rotate the square section for planks.
func beam(a:Vector3,b:Vector3,r:float,color:=WOOD,depth:=0.0,up:=Y):
	var axis := a.direction_to(b)
	if absf(axis.dot(up))>0.98: up = Z
	var u := axis.cross(up).normalized()
	var v := u.cross(axis)*r
	u *= depth if depth>0 else r
	var corners := [u+v,u-v,-u-v,-u+v]
	var kind := 3 if color==IRON else 1
	if surface_detail and r>=0.045 and a.distance_to(b)>0.08:
		var bevel := minf(u.length(),r)*0.24
		var section:Array[Vector3] = []
		for i in 4:
			var c:Vector3 = corners[i]
			section.append(c.move_toward(corners[i-1],bevel))
			section.append(c.move_toward(corners[(i+1)%4],bevel))
		extrude(a,b,section,color,kind)
		return
	for i in 4:
		var p:Vector3 = corners[i]
		var q:Vector3 = corners[i-1]
		face(a+p,b+p,b+q,a+q,color,kind)
	face(b+u+v,b+u-v,b-u-v,b-u+v,color.lightened(0.09),kind)
	face(a+u+v,a-u+v,a-u-v,a+u-v,color,kind)

func extrude(a:Vector3,b:Vector3,section:Array[Vector3],color:Color,kind:int):
	for i in section.size():
		var p := section[i]
		var q := section[i-1]
		face(a+p,b+p,b+q,a+q,color,kind)
		face(b,b+q,b+p,b+p,color,kind)
		face(a,a+p,a+q,a+q,color,kind)

func spindle(a:Vector3,b:Vector3,r:float,color:Color):
	var axis := a.direction_to(b)
	var side := axis.cross(Y if absf(axis.y)<0.9 else Z).normalized()*r
	var section:Array[Vector3] = []
	for i in 12: section.append(side.rotated(axis,TAU*i/12))
	extrude(a,b,section,color,3 if color==IRON else 1)

func rim(o:Vector3,u:Vector3,v:Vector3,r:float,w:float,color:Color,count:=16):
	for i in count:
		var a := TAU*i/count
		var b := TAU*(i+1)/count
		beam(o+(cos(a)*u+sin(a)*v)*r,o+(cos(b)*u+sin(b)*v)*r,w,color)

func block(p:Vector3,w:float,h:float,d:float,color:Color):
	beam(p-X*w,p+X*w,h,color,d)

func wheel(o:Vector3):
	if surface_detail:
		# A continuous iron tyre over wooden fellies, with inset spokes.
		for i in 32:
			var a := X.rotated(Z,TAU*i/32)
			var b := X.rotated(Z,TAU*(i+1)/32)
			var oak := WOOD.darkened(0.06*((i/4)%3))
			for section in [[0.755,0.070,0.704,0.070,IRON],
					[0.704,0.070,0.684,0.086,oak],[0.684,0.086,0.621,0.086,oak],
					[0.621,0.086,0.603,0.064,oak],[0.603,0.064,0.603,-0.064,DARK],
					[0.755,-0.070,0.755,0.070,IRON]]:
				var p:Vector3 = o+a*section[0]+Z*section[1]
				var q:Vector3 = o+b*section[0]+Z*section[1]
				var u:Vector3 = o+b*section[2]+Z*section[3]
				var v:Vector3 = o+a*section[2]+Z*section[3]
				face(p,q,u,v,section[4],3 if section[4]==IRON else 1)
			if i%4==0:
				var nail := o+a*0.659+Z*0.084
				spindle(nail,nail+Z*0.021,0.025,IRON)
		for i in 12:
			var ray := X.rotated(Z,TAU*i/12)
			beam(o+ray*0.102,o+ray*0.626,0.046,WOOD.darkened(0.12*(i%2)),0.038,Z)
		spindle(o-Z*0.14,o+Z*0.13,0.162,DARK)
		spindle(o+Z*0.11,o+Z*0.159,0.17,IRON)
		spindle(o+Z*0.155,o+Z*0.19,0.125,WOOD)
		spindle(o+Z*0.19,o+Z*0.23,0.064,IRON)
		return
	rim(o,X,Y,0.68,0.067,WOOD)
	rim(o,X,Y,0.742,0.025,IRON)
	for i in 6:
		var ray := (X*cos(PI*i/6)+Y*sin(PI*i/6))*0.65
		beam(o-ray,o+ray,0.032,WOOD)
	beam(o-Z*0.13,o+Z*0.15,0.116,DARK)
	beam(o+Z*0.15,o+Z*0.19,0.084,IRON)

func settle(p:Vector3) -> Vector3:
	if not terrain: return p
	var world := frame*p
	var soil:Vector3 = terrain.ground(Vector2(world.x,world.z))
	return p+Y*(soil.y-frame.origin.y-0.035)

func crate(p:Vector3):
	p = settle(p)
	if surface_detail:
		var foot := frame*p
		crate_feet.append(Vector4(foot.x,foot.z,frame.basis.x.x,frame.basis.x.z))
		block(p-Y*0.055,0.411,0.075,0.347,Color("34231c"))
	block(p+Y*0.035,0.43,0.055,0.36,DARK)
	if surface_detail:
		for t:int in [-1,1]:
			var c := p+Z*t*0.392
			beam(c-X*0.307+Y*0.09,c+X*0.30+Y*0.514,0.052,DARK,0.023)
			block(p+X*t*0.40+Y*0.562,0.048,0.035,0.36,WOOD)
	for s:int in [-1,1]:
		for i in 3:
			var a := p+Y*(0.11+i*0.18)
			block(a+Z*s*0.34,0.43,0.085,0.032,WOOD.darkened(0.09*i))
			if surface_detail:
				var end := a+X*s*0.4
				beam(end-Z*0.31,end+Z*0.31,0.085,WOOD,0.032)
			else: block(a+X*s*0.4,0.032,0.085,0.31,WOOD)
		for t:int in [-1,1]:
			var b := p+X*s*0.34+Z*t*0.38
			beam(b,b+Y*0.61,0.047,DARK)
			if surface_detail:
				for h:float in [0.115,0.486]:
					var pin := b+Y*h+Z*t*0.045
					spindle(pin,pin+Z*t*0.017,0.026,IRON)

func wagon(looted:=false,inward:=false):
	var saved := frame
	var tilt := -0.39 if inward else (-0.48 if looted else -0.69)
	var axle := Basis(X,tilt)*Basis(Z,-0.16)
	var lift := 0.59 if looted else 0.47
	if inward:
		# Place the lowest point of the tilted rim just inside the bank.
		var down := Vector3(-axle.x.y,-axle.y.y,0).normalized()
		var rim_foot := axle*(Z*0.87+down*0.755)
		lift = settle(Vector3(rim_foot.x,0,rim_foot.z)).y-rim_foot.y
	frame = frame*Transform3D(axle,Y*lift)
	for i in 6:
		block(Z*(i-2.5)*0.22,1.24,0.055,0.104,WOOD.darkened(rng.randf()*0.27))
	for s:int in [-1,1]:
		for j in 3:
			if s==1 and j==2: continue
			block(Z*s*0.66+Y*(0.18+0.23*j),1.21,0.104,0.05,WOOD.darkened(j*0.12))
		for x:float in [-1.07,0.91]:
			var o := X*x+Z*s*0.73
			beam(o-Y*0.13,o+Y*0.76,0.065,DARK)
		var end_x := 1.72 if surface_detail else 2.65
		var shaft := -X if inward else X
		if inward: end_x = 2.23 if s==1 else 1.87
		beam(shaft*0.96+Z*0.49*s,shaft*end_x+Z*s*0.58-Y*(0.7 if inward else 0.0),0.066,WOOD)
	beam(-Z*0.96,Z*0.96,0.1,IRON)
	wheel(Z*0.94)
	for i in 5:
		var a := X*(0.49+0.097*i)+Y*0.52+Z*0.63
		var drop := rng.randf_range(0.63,0.95)
		if not surface_detail:
			beam(a,a+Z*0.19-Y*0.05,0.03,cloth,0.05)
			beam(a+Z*0.19-Y*0.05,a+Z*0.89-Y*drop,0.025,cloth.darkened(0.09*(i%2)),0.051)
	frame = saved
	if looted:
		for i in 3:
			var a := settle(Vector3(-1.56+i*0.16,0.08,0.86+i*0.16))
			beam(a,a+X*0.85-Z*0.18*i,0.043,WOOD,0.08)
		return
	crate(Vector3(1.52,0,-1.12))
	crate(Vector3(-1.42,0,0.98))
	for i in 6:
		var a := Vector3(rng.randf_range(-1.6,1.7),0.047,1.38)
		beam(a,a+X*rng.randf_range(0.41,1.12)-Z*rng.randf()*0.42,0.042,WOOD,0.08)

func cross_at(p:Vector3,h:float,lean:float):
	var stem := Y+X*lean
	var arm := X-Y*lean
	beam(p-Y*0.13,p+stem*h,0.065,DARK)
	var mid := p+stem*h*0.69+Z*0.056
	beam(mid-arm*0.36,mid+arm*0.36,0.065,WOOD,0.043)
	beam(mid+Z*0.049-arm*0.1-Y*0.1,mid+Z*0.049+arm*0.1+Y*0.1,0.029,HEMP)

func crow(p:Vector3,board=null):
	var black := Color("272329")
	for s:int in [-1,1]:
		beam(p+Z*s*0.048,p+Z*s*0.048+Y*0.135,0.014,IRON)
		beam(p+X*0.16+Y*0.17,p+X*0.41+Y*0.095+Z*s*0.037,0.024,black,0.036)
	rubble(p+Y*0.18,Vector3(0.19,0.118,0.105),black)
	var body := mesh
	var neck := p-X*.14+Y*.255
	var saved := frame
	if board:
		mesh = SurfaceTool.new()
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		frame = Transform3D(Basis.IDENTITY,-neck)
	rubble(p-X*0.14+Y*0.315,Vector3(0.091,0.086,0.081),black)
	beam(p-X*0.19+Y*0.31,p-X*0.35+Y*0.285,0.022,IRON)

	if board:
		mesh.index()
		frame = saved
		var joint := Node3D.new()
		joint.name = "GraveCrow"
		board.add_child(joint)
		joint.transform = frame.translated_local(neck)
		var skull:MeshInstance3D = board.put(joint,mesh.commit(),terrain.paint(),Vector3.ZERO)
		skull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		skull.set_script(preload("res://preview/gallows/CrowMotion.gd"))
		skull.configure(-1,2,1.0)
		mesh = body

func roadside():
	var saved := frame
	for i in 3:
		frame = saved*Transform3D(Basis(Y,0.66+i*0.24),X*(i*0.94-1.95)+Z*(i%2)*0.45)
		cross_at(Vector3.ZERO,1.17+0.16*i,0.23-i*0.22)
	frame = saved*Transform3D(Basis(Y,1.05),X*1.69-Z*0.26)
	var top := Vector3(0.24,2,0)
	beam(-Y*0.14,top,0.086,DARK)
	for s:int in [-1,1]:
		var a := top-Y*(0.55+s*0.19)+Z*0.12
		beam(a-X*s*0.46,a+X*s*0.78+Y*0.17,0.143,WOOD,0.047)
	crow(top)
func gibbet():
	var post := X*-0.74
	beam(post-Y*0.18,post+Y*2.93,0.14,DARK)
	beam(post-X*0.33+Y*2.69,post+X*1.98+Y*2.69,0.128,WOOD)
	beam(post+Y*1.74,post+X*0.91+Y*2.64,0.084,DARK)
	for s:int in [-1,1]:
		beam(post+Z*0.55*s,post+Y*0.91,0.083,WOOD)
	for i in 4: block(post+Y*(2.39+i*0.044),0.158,0.018,0.158,HEMP)
	crow(post+X*1.62+Y*2.84)
	var o := Vector3(0.62,0.43,0)
	for i in 11:
		var a := (X*cos(i*TAU/11)+Z*sin(i*TAU/11))*0.433
		beam(o+a,o+a+Y*1.14,0.024,IRON)
		beam(o+a+Y*1.14,o+Y*1.56+a*0.4,0.026,IRON)
	for h in [0,0.41,1.07]: rim(o+Y*h,X,Z,0.435,0.039,IRON)
	rim(o+Y*1.55,X,Z,0.18,0.035,IRON)
	for i in 5:
		rim(o+Y*(1.62+0.118*i),X if i%2 else Z,Y,0.078,0.023,IRON,7)
	for i in 5:
		block(o+X*(i-2)*0.156,0.076,0.041,0.41-0.04*abs(i-2),DARK)
	crate(Vector3(1.87,0,-0.54))

func canvas_point(s:int,u:float,t:float) -> Vector3:
	# u runs from the back to the entrance, t from the ridge to the ground.
	var z := (u-0.5)*2.38
	var pull := sin(PI*t)
	var lateral := 1.32*t-0.15*pull
	var fold := 0.046*sin(23.0*u+1.7*t)+0.021*sin(44.0*u-3.0*t)
	var crease := exp(-5.0*(1.0-u))*sin(17.0*t+12.0*u)
	lateral+=pull*(fold*1.28+0.039*crease)+t*t*0.047*sin(36.0*u)
	var hem := 0.032+0.058*sin(u*21.0+s)+0.027*sin(u*50.0)
	var h := lerpf(2.105-0.20*sin(PI*u),hem,t)-0.09*pull
	return Vector3(s*lateral,h,z+0.035*pull*sin(8.0*t+u))

func canvas_flex(u:float,t:float) -> float:
	# Ridge, outer hems and central seam are stitched to fixed supports.
	return 0.45*absf(sin(TAU*u))*sin(PI*t)

func canopy(s:int,small:bool):
	var width := 32 if small else 48
	var height := 14 if small else 20
	var last:Array[Vector3] = []
	var canvas := Color("665e50") if terrain else Color("605044" if small else "705945")
	for i in width+1:
		var u := float(i)/width
		var row:Array[Vector3] = []
		for j in height+1:
			var t := float(j)/height
			var point := canvas_point(s,u,t)
			row.append(point)
			if i>0 and j>0:
				var a := last[j-1]
				var b := row[j-1]
				var c := row[j]
				var d := last[j]
				var dye := canvas.darkened(0.16*smoothstep(0.71,1.0,t))
				if (u>0.24 and u<=0.41 and t<=0.30 and not small) or (u>0.75 and t>0.38 and t<0.69 and s<0):
					dye = canvas.lerp(cloth,0.61)
				var u0 := float(i-1)/width
				var t0 := float(j-1)/height
				var f := Vector4(canvas_flex(u0,t0),canvas_flex(u,t0),canvas_flex(u,t),canvas_flex(u0,t))
				if s>0: face(a,b,c,d,dye,0,f)
				else: face(b,a,d,c,dye,0,Vector4(f.y,f.x,f.w,f.z))
				if j==height or (j==1 and s==1):
					beam(d if j==height else a,c if j==height else b,0.016,HEM)
			if j>0 and i in [0,width/2,width]:
				beam(row[j-1],point,0.017 if i==width/2 else 0.024,HEM)
			if i==0 or i==width:
				var open := i==width
				var inset := 0.47*pow(t,1.42) if open else 0.0
				var inner := Vector3(s*inset,point.y,point.z+0.045*sin(PI*t))
				if j>0:
					var prev_t := float(j-1)/height
					var prev := Vector3(s*0.47*pow(prev_t,1.42) if open else 0.0,row[j-1].y,row[j-1].z+0.045*sin(PI*prev_t))
					var seam := cloth.darkened(0.25 if small else 0.16)
					if j==1: face(prev,point,inner,inner,seam)
					else: face(prev,row[j-1],point,inner,seam)
					if open:
						beam(prev,inner,0.021,HEM)
						if j%2==0:
							var knot := inner+Z*0.021
							beam(knot-X*0.026,knot+X*0.026+Y*0.012,0.007,HEMP)
		last=row

func tent(small:=false):
	block(Y*0.012,1.09,0.036,1.11,Color("31231b"))
	for s:int in [-1,1]:
		beam(Z*s*1.21-Y*0.12,Z*s*1.21+Y*2.19,0.061,WOOD)
		for j:int in [-1,1]:
			var peg := X*s*1.62+Z*j*1.34
			beam(peg-Y*0.15,peg+Y*0.29,0.043,WOOD)
			if surface_detail:
				var tie := canvas_point(s,0.0 if j<0 else 1.0,0.67)
				var mid := (peg+Y*0.22).lerp(tie,0.5)-Y*0.038
				beam(peg+Y*0.22,mid,0.013,HEMP)
				beam(mid,tie,0.013,HEMP)
				beam(tie-Y*0.04,tie+Y*0.04,0.036,DARK)
			else: beam(peg+Y*0.22,X*s*0.84+Z*j*1.17+Y*0.72,0.016,HEMP)
		if surface_detail:
			canopy(s,small)
			# Keep later camp props on the same seeded layout as the old tent.
			for k in 15*2+14*3-1: rng.randf()
			continue
		var last:Array[Vector3] = []
		for i in 15:
			var z := i*0.17-1.19
			var ridge := 1.86+0.17*z*z
			var fold := rng.randf_range(-0.06,0.06)
			var row:Array[Vector3] = [Z*z+Y*ridge,Z*z+Y*(ridge-0.73)+X*s*(0.39+fold),
				Z*z+Y*0.51+X*s*(0.94+fold),Z*z+Y*rng.randf_range(-0.09,0.14)+X*s*1.31]
			if i>0:
				for j in 3:
					if j==2 and i==9: continue
					var c := Color("665345" if small else "735d49").darkened(rng.randf()*0.15)
					if (i in [4,5,6] and j==0 and not small) or (i>=11 and j==1 and s<0): c = cloth
					if s==1: face(last[j],row[j],row[j+1],last[j+1],c)
					else: face(row[j],last[j],last[j+1],row[j+1],c)
			if i==0 or i==14:
				for j in 3:
					beam(row[j],row[j+1],0.018,HEM)
					var inset := X*s*(0.51 if i==14 else 0.0)
					var flap := Z*z+inset
					face(row[j],row[j+1],flap,row[j].lerp(flap,0.5),cloth.darkened(0.29 if small else 0.13))
				if i==14:
					var hem := Z*z+X*s*0.51
					beam(row[0],hem,0.015,HEM)
					for k in range(2,20):
						if k in [6,13,14]: continue
						var knot := row[0].lerp(hem,k/20.0)+Z*0.017
						beam(knot-X*0.026,knot+X*0.026+Y*0.012,0.007,HEMP)
			last = row
	if not surface_detail: beam(-Z*1.38+Y*2.04,Z*1.38+Y*2.04,0.052,DARK)

func bedroll(at:Vector3):
	var center := settle(at)+Y*.30
	var axis := X.rotated(Y,.42)
	var side := Z.rotated(Y,.42)
	var last:Array[Vector3] = []
	# Gather the cloth under both turns of rope.
	for x:float in [-.72,-.685,-.56,-.46,-.40,-.32,-.11,.2,.35,.42,.48,.56,.68,.72]:
		var row:Array[Vector3] = []
		var tied := x==-.40 or x==.42
		var radius := .275 if tied else (.295 if absf(x)>.69 else .348)
		for j in 24:
			var a := j*TAU/24
			var r := radius*(1+.04*sin(5*a+2*x)+.025*sin(7*a-x))
			row.append(center+axis*x+(side*cos(a)+Y*.88*sin(a))*r)
		for j in 24:
			if last: face(last[j-1],row[j-1],row[j],last[j],Color("877966"),STILL_CLOTH)
			if tied: beam(row[j-1],row[j],.023,Color("b39870"))
			if absf(x)>.71:
				var cap := center+axis*x
				face(cap,row[j-1],row[j],cap,Color("584a3b"),STILL_CLOTH)
		last = row
	for s:int in [-1,1]:
		var tip := center+axis*.721*s
		var prev := tip
		for i in range(1,54):
			var p := tip+(side*cos(.29*i)+Y*.88*sin(.29*i))*.0052*i
			beam(prev,p,.013,Color("695b4b"))
			prev = p
	# Worn outer flap between the bindings, with an uneven torn edge.
	var flap := func(x:float,a:float,offset:float) -> Vector3:
		var r := .354+.014*sin(5*a+2*x)+.009*sin(7*a-x)+offset
		return center+axis*x+(side*cos(a)+Y*.88*sin(a))*r
	# A torn overwrap with the darker inner blanket showing through the rents.
	var hem := [.17,.22,.23,.16,.08,.04,.18,.13,.21,.25,.22,.12,.03,.09,.06,.19,.21,.14,.08]
	var lip:Array[Vector3] = []
	for j in hem.size():
		var x := -.32+j*.036
		var length:float = hem[j]
		var anchor:Vector3 = flap.call(x,.38,.018)
		var bend:Vector3 = flap.call(x,.055,.042+.019*sin(j*1.3))
		var edge := bend-Y*length+side*length*.50-axis*length*.15
		if j:
			face(anchor,lip[0],lip[1],bend,Color("948063"),STILL_CLOTH)
			face(bend,lip[1],lip[2],edge,Color("a28d70"),STILL_CLOTH)
			if j%3==1: beam(edge,edge-Y*.053+side*.012,.006,HEMP)
		lip = [anchor,bend,edge]
	# Sections of the outer turn have come loose at the exposed end.
	var prev_edge := Vector3.ZERO
	for j in 15:
		var a := -.38+.22*j
		var overhang := .085+.046*sin(j*1.8)+.04*cos(j*.75)
		var torn:Vector3 = flap.call(-.69-overhang,a,.02*sin(j*1.43))
		if j:
			face(flap.call(-.55,a-.22,.012),flap.call(-.55,a,.012),torn,prev_edge,Color("776851"),STILL_CLOTH)
		prev_edge = torn
	# Two contrasting scraps, stitched down along the visible hems.
	for patch in [Vector4(-.27,.26,.34,1.14),Vector4(.13,.87,.17,.68)]:
		var fabric := Color("b09b78") if patch.x<0 else Color("514a3f")
		for i in 7:
			var a:float = patch.y+patch.w*i/7
			var b:float = patch.y+patch.w*(i+1)/7
			var x:float = patch.x+.04*(a-.6)+.012*sin(i*3.7)
			var y:float = patch.x+.04*(b-.6)+.012*sin((i+1)*3.7)
			var p:Vector3 = flap.call(x,a,.018)
			var q:Vector3 = flap.call(x+patch.z,a,.018)
			face(p,q,flap.call(y+patch.z,b,.018),flap.call(y,b,.018),fabric,STILL_CLOTH)
			if i%2==1:
				for pt:Vector3 in [p,q]:
					beam(pt-axis*.029,pt+axis*.03+Y*.012,.009,Color("564533"))
	# Loose carrying loop between the two knots.
	var knot := center-axis*.4+Y*.23+side*.09
	var loop := center+Y*.37+side*.19
	beam(knot,loop,.021,HEMP)
	beam(loop,center+axis*.42+Y*.23+side*.09,.021,HEMP)


func chopping_block(at:Vector3):
	var foot := settle(at)
	var top := foot+Y*.47
	var bark:Array[Vector3] = []
	for i in 21:
		var a := i*TAU/20
		var d := X*cos(a)+Z*sin(a)
		var edge := d*(.375+.026*sin(5*a)+.022*cos(9*a))+Y*.017*sin(6*a)
		bark.append(edge)
		if i==0: continue
		var prev := bark[i-1]
		face(foot+prev*1.19,top+prev,top+edge,foot+edge*1.19,DARK.lightened(.055*(i%3)),1)
		face(top+prev,top+prev*.88,top+edge*.88,top+edge,WOOD,1)
		face(top,top+edge*.88,top+prev*.88,top,Color("987956"),1)
		if i%4==1: beam(top+edge*.35,top+edge*.85,.008,DARK)
	# Scale only the hatchet, keeping the cut anchored to the stump.
	var saved := frame
	frame = frame*Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.59),top)
	hatchet()
	frame = saved
	for i in 4:
		var chip := settle(at+Vector3(.48+.14*sin(i*2),.06,.21+i*.108))
		beam(chip,chip+X.rotated(Y,i*1.6)*(.13+i*.045),.028,Color("98734b"),.047)

func hatchet():
	# Use one local frame for the eye, haft and bit so they tilt together.
	var shaft := X.rotated(Z,.54)
	var up := Z.cross(shaft)
	var eye := -X*.13+Y*.39
	var end := eye+shaft*.89
	spindle(eye-shaft*.104,end,.047,Color("916744"))
	spindle(end-shaft*.08,end,.055,DARK)
	# Forged socket around the shaft, with the end grain just proud of the iron.
	const STEEL = Color("989692")
	var front := eye+shaft*.085
	var back := eye-shaft*.091
	for i in 16:
		var a := up.rotated(shaft,TAU*i/16)
		var b := up.rotated(shaft,TAU*(i+1)/16)
		face(front+a*.079,back+a*.079,back+b*.079,front+b*.079,Color("a19e95"),3)
		for cap:Vector3 in [front,back]:
			face(cap+a*.045,cap+b*.045,cap+b*.079,cap+a*.079,Color("aaa69c"),3)
	# No square poll. Sweep the cheek out under the haft into a hooked beard.
	# Each row gives the toe, heel, depth below the eye and half thickness.
	var profile := [Vector4(-.089,.083,.026,.066),Vector4(-.11,.064,.144,.051),
		Vector4(-.15,.095,.219,.041),Vector4(-.181,.23,.278,.03),
		Vector4(-.209,.303,.359,.016),Vector4(-.226,.331,.412,.002)]
	var last:Array[Vector3] = []
	for i in profile.size():
		var row:Array[Vector3] = []
		var cut:Vector4 = profile[i]
		for j in 13:
			var t := j/12.0
			var bow := smoothstep(.14,.41,cut.z)*(.074*sin(PI*t)+.035*t)
			var p := eye+shaft*lerpf(cut.x,cut.y,t)-up*(cut.z+bow)
			row.append(p+Z*cut.w)
			row.append(p-Z*cut.w)
			var k := 2*j
			if i and j:
				var metal := Color("c7c2b2") if i==5 else Color("a8a59f")
				face(last[k],last[k-2],row[k-2],row[k],metal,3)
				face(last[k-1],last[k+1],row[k+1],row[k-1],metal,3)
			if i and (j==0 or j==12):
				face(last[k+1],last[k],row[k],row[k+1],STEEL,3)
			if i==5 and j: face(row[k-2],row[k-1],row[k+1],row[k],STEEL,3)
		last = row

# A split billet has two exposed planes and a curved strip of bark.
func billet(at:Vector3,yaw:float,length:float,width:float,roll:float,lift:float):
	var along := Z.rotated(Y,yaw)
	var start := settle(at-along*length*.5)+Y*lift
	var end := settle(at+along*length*.5)+Y*lift
	var side := X.rotated(Y,yaw).rotated(along,roll)
	var rise := along.cross(side)
	var section := [Vector2(-.96,-.48),Vector2(.72,-.48),Vector2(.88,-.19),
		Vector2(.81,.24),Vector2(.58,.57),Vector2(.18,.84)]
	var low:Array[Vector3] = []
	var high:Array[Vector3] = []
	var heart := (side*.17+rise*.06)*width
	for i in section.size():
		var p:Vector2 = section[i]
		var offset := (side*p.x+rise*p.y)*width
		low.append(start+offset+along*.021*sin(i*4.6+length*13))
		high.append(end+offset*.87+along*.032*cos(i*3.1+yaw*4))
	for i in section.size():
		var tint := Color("ac875c") if i==0 or i==1 else WOOD.darkened(.07*(i%3))
		face(low[i],high[i],high[i-1],low[i-1],tint,1)
		face(start+heart,low[i],low[i-1],start+heart,Color("94744e"),1)
		face(end+heart,high[i-1],high[i],end+heart,Color("987851"),1)
	# A narrow dark split along the grain.
	beam(high[0].lerp(high[5],.38),high[0].lerp(high[5],.38)-along*length*.35,.006,HEM)

func camp():
	tent()
	var saved := frame
	if not surface_detail:
		frame = frame*Transform3D(Basis(Y,0.92).scaled(Vector3.ONE*0.68),Vector3(-2.56,-0.03,1.15))
		tent(true)
	frame = saved
	var o := Vector3(0.76,0.04,2.64) if surface_detail else Vector3(-0.1,0.04,2.36)
	o = settle(o)
	for i in 10:
		var a := X.rotated(Y,i*TAU/10)
		rubble(o+a*0.55,Vector3(0.172,0.109,0.16))
		beam(o+a*0.45,o-a*0.18,0.054,Color("352723"))
	if not terrain:
		for i in 3: beam(o+X.rotated(Y,i*TAU/3)*0.78,o+Y*1.49,0.044,WOOD)
		beam(o+Y*1.32,o+Y*1.02,0.019,IRON)
		for s:int in [-1,1]: beam(o+Y*1.02,o+Y*0.74+X*s*0.21,0.015,IRON)
		for i in 5: rim(o+Y*(0.42+0.083*i),X,Z,0.186+0.061*sin(i*0.75),0.049,IRON)
		block(o+Y*0.44,0.16,0.05,0.16,DARK)
		crate(Vector3(1.88,0,-0.4) if surface_detail else Vector3(1.72,0,0.39))
	else:
		# Split wood kept beside the cold hearth.
		var pile := Vector3(-.63,0,1.99)
		billet(pile-X*.215-Z*.07,-.17,.83,.124,-.09,.083)
		billet(pile+Z*.035,.06,.94,.138,.07,.09)
		billet(pile+X*.228-Z*.09,.12,.66,.11,-.19,.078)
		billet(pile-X*.032+Z*.04,-.78,.72,.113,-.64,.254)
		billet(pile+X*.44+Z*.22,-.52,.53,.087,-.45,.081)
		chopping_block(Vector3(1.84,0,-.29))


func stone_patch(points:Array[Vector3],centre:Vector3,size:Vector3,shade:Color):
	var n := (points[1]-points[0]).cross(points[2]-points[0]).normalized()
	mesh.set_uv2(Vector2(-1,-1))
	mesh.set_uv(Vector2.ZERO)
	mesh.set_color(shade)
	for index in ([0,1,2] if points.size()==3 else [0,1,2,0,2,3]):
		var v := points[index]
		var radial := ((v-centre)/size/size).normalized()
		mesh.set_normal((frame.basis*n.lerp(radial,0.29)).normalized())
		mesh.add_vertex(frame*v)

func rubble(p:Vector3,size:Vector3,base:=STONE):
	var rings:Array = []
	var shade := base.darkened(rng.randf_range(0.01,0.38))
	for level in [-1,0,1]:
		var row:Array[Vector3] = []
		for k in 8:
			var a := TAU*(k+0.5)/8
			var w := rng.randf_range(0.89,1.1)*(1.17 if level==0 else 0.97)
			row.append(p+size*Vector3(cos(a)*w,level+rng.randf_range(-0.13,0.13),sin(a)*w))
		if surface_detail and base==STONE:
			var curved:Array[Vector3] = []
			for k in 8:
				var mid := row[k].cubic_interpolate(row[(k+1)%8],row[k-1],row[(k+2)%8],0.5)
				curved.append(row[k])
				curved.append(mid+size*Vector3(0.063,0.095,-0.068)*sin(k*3.7+p.x*25.0+level))
			row = curved
		if surface_detail and base==STONE and level==1:
			var shoulder:Array[Vector3] = []
			for k in 16:
				var edge:Vector3 = rings[1][k].lerp(row[k],0.65+0.12*sin(1.2*k+p.x))
				shoulder.append(edge+(edge-p)*Vector3(0.048,0,0.048))
				row[k] = row[k].lerp(p+Y*size.y,0.26+0.08*cos(k+p.z))
			for k in 16: stone_patch([rings[1][k-1],shoulder[k-1],shoulder[k],rings[1][k]],p,size,shade)
			rings[1] = shoulder
		if rings:
			var prev:Array = rings.back()
			for k in row.size():
				if row.size()==16: stone_patch([prev[k-1],row[k-1],row[k],prev[k]],p,size,shade)
				else: face(prev[k-1],row[k-1],row[k],prev[k],shade,4)
		rings.append(row)
	if surface_detail and base==STONE:
		var crown := p+size*Vector3(0.21*sin(p.z*14.0),1.04,0.18*cos(p.x*24.0))
		for k in 16: stone_patch([crown,rings[2][k],rings[2][k-1]],p,size,shade)
	else:
		for k in range(1,7): face(rings[2][0],rings[2][k+1],rings[2][k],rings[2][0],shade,4)

func wall(n:int):
	for i in n:
		var p := X*(i-n*0.5)*0.55+Z*rng.randf_range(-0.06,0.06)
		for j in maxi(1,4-int(i*4.0/n)+rng.randi_range(-1,0)):
			var pos := p+Y*(j*0.27+0.078)+X*(j%2)*0.217
			rubble(pos,Vector3(0.308,0.145,rng.randf_range(0.22,0.31)))
		for j in 4:
			rubble(p+Z*rng.randf_range(0.31,0.92)+X*rng.randf_range(-0.28,0.29),Vector3(0.19,0.15,0.17)*rng.randf_range(0.42,1.15))

func well_stone(radial:Vector3,h:float,color:Color):
	# Taper the blocks towards the shaft so light cannot leak through
	# the wedge-shaped gaps left by rectangular bricks.
	var left := radial.rotated(Y,-PI/13)
	var right := radial.rotated(Y,PI/13)
	var bottom := Y*(h-0.114)
	var up := Y*0.228
	var ring := [bottom+left*0.658,bottom+left*0.982,bottom+right*0.982,bottom+right*0.658]
	var lip := 0.057 if h>0.7 else 0.0
	var depth := 0.988+lip+0.014*sin(radial.z*32.0+h*17.0)
	var a := bottom+left*depth
	var b := bottom+right*depth
	var inset := depth-0.035
	face(ring[0]+up,bottom+left*inset+up,bottom+right*inset+up,ring[3]+up,color,2)
	face(a+Y*0.023,b+Y*0.023,b+Y*0.195,a+Y*0.195,color,2)
	face(a+Y*0.195,b+Y*0.195,bottom+right*inset+up,bottom+left*inset+up,color,2)
	face(ring[1],ring[2],b+Y*0.023,a+Y*0.023,color.darkened(0.27),2)
	face(ring[3],ring[0],ring[0]+up,ring[3]+up,color.darkened(0.37),2)

func well():
	for j in 4:
		for i in 13:
			var a := X.rotated(Y,(i+0.5*(j%2))*TAU/13)
			var c := a*0.82+Y*(0.065+0.226*j)
			var d := a.cross(Y)*0.204
			var color := STONE.darkened(rng.randf()*0.36)
			if surface_detail: well_stone(a,c.y,color)
			else: beam(c-d,c+d,0.111,color,0.162)
	for s:int in [-1,1]:
		beam(X*s*0.86,X*s*0.86+Y*2.09,0.085,DARK)
	if surface_detail:
		var axle := Y*1.86
		spindle(axle-X*1.18,axle+X*1.18,0.102,WOOD)
		for s:int in [-1,1]:
			var hub := axle+X*s*0.99
			spindle(hub,hub+X*s*0.083,0.146,IRON)
			for h in [1.54,2.02]:
				var post:Vector3 = X*s*0.86+Y*h
				beam(post,post+Y*0.055,0.095,IRON)
		var end := axle-X*1.15+Z*0.23-Y*0.34
		beam(axle-X*1.15,end,0.044,IRON)
		spindle(end,end-X*0.28,0.058,DARK)
		for i in 9:
			var pos := axle+X*(i-4)*0.048
			spindle(pos-X*0.023,pos+X*0.023,0.133+0.009*cos(i),HEMP.darkened(0.16*(i%2)))
	else:
		beam(Y*1.86-X*1.27,Y*1.86+X*1.24,0.096,WOOD)
		for i in 8: block(Y*1.86+X*(i-4)*0.049,0.022,0.119,0.119,HEMP)
	beam(Y*1.88+Z*0.1,Z*0.1,0.02,HEMP)
	crate(X*1.81-Z*0.65 if surface_detail else X*1.81+Z*0.54)

func stakes():
	for i in 8:
		var p := X*(i-3.5)*0.55
		var h := rng.randf_range(0.66,1.37)
		beam(p-Z*0.25-Y*0.13,p+Y*h+Z*0.26,0.074,WOOD)
		if i%2: beam(p+Z*0.44,p+Y*1.09-Z*0.38,0.064,DARK)
	beam(-X*2.26+Y*0.51,X*2.23+Y*0.58,0.091,DARK)

func graves():
	wall(6)
	for i in 4:
		cross_at(Vector3(0.98*i-1.49,0,1.06+(i%2)*0.48),rng.randf_range(0.8,1.4),rng.randf_range(-0.31,0.22))
