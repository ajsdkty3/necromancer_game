extends RefCounted

# Bake each cluster in world space so the carved timber shader sees the
# same grain scale and light direction as the trees, even on tilted props.
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
const WOOD = Color("805d41")
const DARK = Color("523829")
const IRON = Color("564a41")
const RED = Color("703c32")
const HEMP = Color("806b51")
const HEM = Color("594434")
const STONE = Color("847869")
var rng := RandomNumberGenerator.new()
var mesh := SurfaceTool.new()
var frame := Transform3D.IDENTITY

func dress(board,field):
	rng.seed = 2651
	var shadows := PackedVector4Array()
	for site in [
		["wreck",-6.9,-9.35,-0.75,3.25,1.85],
		["graves",-14.16,-0.3,-1.28,1.65,2.55],
		["cage",14.04,-2.64,-0.2,1.87,1.44],
		["camp",3.35,10.94,-0.76,3.12,2.95],
		["wall",-1.6,10.0,0.14,3.2,1.35],
		["well",0.03,-8.87,-0.36,2.21,1.78],
		["barricade",13.94,5.74,1.22,2.4,1.72],
		["burial",-8.14,9.95,0.27,2.65,1.45]
	]:
		var p := Vector2(site[1],site[2])
		var foot:Vector3 = field.ground(p)
		frame = Transform3D(Basis(Y,site[3]),foot)
		mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
		match site[0]:
			"wreck": wagon()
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
		for i in 34:
			var q := p+Vector2.from_angle(rng.randf()*TAU)*Vector2(site[4],site[5])*rng.randf_range(0.65,1.12)
			if field.margin(q)<0.19: continue
			field.tuft(q,rng.randf_range(0.12,0.39),Color("aa8c4f"))
			if i%4==0: field.stone(q,rng.randf_range(0.11,0.28))
	board.soil.set_shader_parameter("road_sites",shadows)
	board.soil.set_shader_parameter("road_count",shadows.size())

func face(a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color):
	mesh.set_normal(frame.basis*((b-a).cross(c-a)).normalized())
	mesh.set_color(color)
	for pt in [a,b,c,a,c,d]: mesh.add_vertex(frame*pt)

# Cut a beam between two points. Rotate the square section for planks.
func beam(a:Vector3,b:Vector3,r:float,color:=WOOD,depth:=0.0,up:=Y):
	var axis := a.direction_to(b)
	if absf(axis.dot(up))>0.98: up = Z
	var u := axis.cross(up).normalized()
	var v := u.cross(axis)*r
	u *= depth if depth>0 else r
	var corners := [u+v,u-v,-u-v,-u+v]
	for i in 4:
		var p:Vector3 = corners[i]
		var q:Vector3 = corners[i-1]
		face(a+p,b+p,b+q,a+q,color)
	face(b+u+v,b+u-v,b-u-v,b-u+v,color.lightened(0.09))
	face(a+u+v,a-u+v,a-u-v,a+u-v,color)

func rim(o:Vector3,u:Vector3,v:Vector3,r:float,w:float,color:Color,count:=16):
	for i in count:
		var a := TAU*i/count
		var b := TAU*(i+1)/count
		beam(o+(cos(a)*u+sin(a)*v)*r,o+(cos(b)*u+sin(b)*v)*r,w,color)

func block(p:Vector3,w:float,h:float,d:float,color:Color):
	beam(p-X*w,p+X*w,h,color,d)

func wheel(o:Vector3):
	rim(o,X,Y,0.68,0.067,WOOD)
	rim(o,X,Y,0.742,0.025,IRON)
	for i in 6:
		var ray := (X*cos(PI*i/6)+Y*sin(PI*i/6))*0.65
		beam(o-ray,o+ray,0.032,WOOD)
	beam(o-Z*0.13,o+Z*0.15,0.116,DARK)
	beam(o+Z*0.15,o+Z*0.19,0.084,IRON)

func crate(p:Vector3):
	block(p+Y*0.035,0.43,0.055,0.36,DARK)
	for s:int in [-1,1]:
		for i in 3:
			var a := p+Y*(0.11+i*0.18)
			block(a+Z*s*0.34,0.43,0.085,0.032,WOOD.darkened(0.09*i))
			block(a+X*s*0.4,0.032,0.085,0.31,WOOD)
		for t:int in [-1,1]:
			var b := p+X*s*0.34+Z*t*0.38
			beam(b,b+Y*0.61,0.047,DARK)

func wagon():
	var saved := frame
	frame = frame*Transform3D(Basis(X,-0.69)*Basis(Z,-0.16),Y*0.47)
	for i in 6:
		block(Z*(i-2.5)*0.22,1.24,0.055,0.104,WOOD.darkened(rng.randf()*0.27))
	for s:int in [-1,1]:
		for j in 3:
			if s==1 and j==2: continue
			block(Z*s*0.66+Y*(0.18+0.23*j),1.21,0.104,0.05,WOOD.darkened(j*0.12))
		for x:float in [-1.07,0.91]:
			var o := X*x+Z*s*0.73
			beam(o-Y*0.13,o+Y*0.76,0.065,DARK)
		beam(X*0.96+Z*0.49*s,X*2.65+Z*s*0.58,0.066,WOOD)
	beam(-Z*0.96,Z*0.96,0.1,IRON)
	wheel(Z*0.94)
	for i in 5:
		var a := X*(0.49+0.097*i)+Y*0.52+Z*0.63
		beam(a,a+Z*0.19-Y*0.05,0.03,RED,0.05)
		beam(a+Z*0.19-Y*0.05,a+Z*0.89-Y*rng.randf_range(0.63,0.95),0.025,RED.darkened(0.09*(i%2)),0.051)
	frame = saved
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

func crow(p:Vector3):
	var black := Color("272329")
	for s:int in [-1,1]:
		beam(p+Z*s*0.048,p+Z*s*0.048+Y*0.135,0.014,IRON)
		beam(p+X*0.16+Y*0.17,p+X*0.41+Y*0.095+Z*s*0.037,0.024,black,0.036)
	rubble(p+Y*0.18,Vector3(0.19,0.118,0.105),black)
	rubble(p-X*0.14+Y*0.315,Vector3(0.091,0.086,0.081),black)
	beam(p-X*0.19+Y*0.31,p-X*0.35+Y*0.285,0.022,IRON)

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

func tent(small:=false):
	block(Y*0.012,1.09,0.036,1.11,Color("31231b"))
	for s:int in [-1,1]:
		beam(Z*s*1.21-Y*0.12,Z*s*1.21+Y*2.19,0.061,WOOD)
		for j:int in [-1,1]:
			var peg := X*s*1.62+Z*j*1.34
			beam(peg-Y*0.15,peg+Y*0.29,0.043,WOOD)
			beam(peg+Y*0.22,X*s*0.84+Z*j*1.17+Y*0.72,0.016,HEMP)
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
					if (i in [4,5,6] and j==0 and not small) or (i>=11 and j==1 and s<0): c = RED
					if s==1: face(last[j],row[j],row[j+1],last[j+1],c)
					else: face(row[j],last[j],last[j+1],row[j+1],c)
			if i==0 or i==14:
				for j in 3:
					beam(row[j],row[j+1],0.018,HEM)
					var inset := X*s*(0.51 if i==14 else 0.0)
					var flap := Z*z+inset
					face(row[j],row[j+1],flap,row[j].lerp(flap,0.5),RED.darkened(0.29 if small else 0.13))
				if i==14:
					var hem := Z*z+X*s*0.51
					beam(row[0],hem,0.015,HEM)
					for k in range(2,20):
						if k in [6,13,14]: continue
						var knot := row[0].lerp(hem,k/20.0)+Z*0.017
						beam(knot-X*0.026,knot+X*0.026+Y*0.012,0.007,HEMP)
			last = row
	beam(-Z*1.38+Y*2.04,Z*1.38+Y*2.04,0.052,DARK)

func camp():
	tent()
	var saved := frame
	frame = frame*Transform3D(Basis(Y,0.92).scaled(Vector3.ONE*0.68),Vector3(-2.56,-0.03,1.15))
	tent(true)
	frame = saved
	var o := Vector3(-0.1,0.04,2.36)
	for i in 10:
		var a := X.rotated(Y,i*TAU/10)
		rubble(o+a*0.55,Vector3(0.172,0.109,0.16))
		beam(o+a*0.45,o-a*0.18,0.054,Color("352723"))
	for i in 3: beam(o+X.rotated(Y,i*TAU/3)*0.78,o+Y*1.49,0.044,WOOD)
	beam(o+Y*1.32,o+Y*1.02,0.019,IRON)
	for s:int in [-1,1]: beam(o+Y*1.02,o+Y*0.74+X*s*0.21,0.015,IRON)
	for i in 5: rim(o+Y*(0.42+0.083*i),X,Z,0.186+0.061*sin(i*0.75),0.049,IRON)
	block(o+Y*0.44,0.16,0.05,0.16,DARK)
	crate(Vector3(1.72,0,0.39))

func rubble(p:Vector3,size:Vector3,base:=STONE):
	var rings:Array = []
	var shade := base.darkened(rng.randf_range(0.01,0.38))
	for level in [-1,0,1]:
		var row:Array[Vector3] = []
		for k in 8:
			var a := TAU*(k+0.5)/8
			var w := rng.randf_range(0.89,1.1)*(1.17 if level==0 else 0.97)
			row.append(p+size*Vector3(cos(a)*w,level+rng.randf_range(-0.13,0.13),sin(a)*w))
		if rings:
			var prev:Array = rings.back()
			for k in 8: face(prev[k-1],row[k-1],row[k],prev[k],shade)
		rings.append(row)
	for k in range(1,7): face(rings[2][0],rings[2][k+1],rings[2][k],rings[2][0],shade)

func wall(n:int):
	for i in n:
		var p := X*(i-n*0.5)*0.55+Z*rng.randf_range(-0.06,0.06)
		for j in maxi(1,4-int(i*4.0/n)+rng.randi_range(-1,0)):
			var pos := p+Y*(j*0.27+0.078)+X*(j%2)*0.217
			rubble(pos,Vector3(0.308,0.145,rng.randf_range(0.22,0.31)))
		for j in 4:
			rubble(p+Z*rng.randf_range(0.31,0.92)+X*rng.randf_range(-0.28,0.29),Vector3(0.19,0.15,0.17)*rng.randf_range(0.42,1.15))

func well():
	for j in 4:
		for i in 13:
			var a := X.rotated(Y,(i+0.5*(j%2))*TAU/13)
			var c := a*0.82+Y*(0.065+0.226*j)
			var d := a.cross(Y)*0.204
			beam(c-d,c+d,0.111,STONE.darkened(rng.randf()*0.36),0.162)
	for s:int in [-1,1]:
		beam(X*s*0.86,X*s*0.86+Y*2.09,0.085,DARK)
	beam(Y*1.86-X*1.27,Y*1.86+X*1.24,0.096,WOOD)
	for i in 8: block(Y*1.86+X*(i-4)*0.049,0.022,0.119,0.119,HEMP)
	beam(Y*1.88+Z*0.1,Z*0.1,0.02,HEMP)
	crate(X*1.81+Z*0.54)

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
