extends RefCounted
# Model in hundredths of a tile. Assemble once, then instance one surface per guard.
const BONE := Color("bea67e")
const SHADE := Color("907554")
const DARK := Color("201b1a")
const STEEL := Color("60636a")
const EDGE := Color("979792")
const IRON := Color("3f454e")
const GOLD := Color("927144")
const CLOAK := Color("233044")
const LEATHER := Color("55382c")
var frame := Transform3D.IDENTITY
var st := SurfaceTool.new()
var ball := SphereMesh.new()
var rod := CylinderMesh.new()
var box := BoxMesh.new()
static var cache: ArrayMesh

func build() -> ArrayMesh:
	if cache: return cache
	ball.radial_segments = 16
	ball.rings = 9
	ball.radius = 1
	ball.height = 2
	rod.radial_segments = 10
	rod.bottom_radius = 1
	rod.top_radius = 1
	rod.height = 1
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	torso()
	head()
	shield()
	sword()
	st.index()
	cache = st.commit()
	return cache

func vertex(p:Vector3,n:Vector3,c:Color,metal:float):
	st.set_normal((frame.basis*n).normalized())
	st.set_color(c)
	st.set_uv(Vector2(metal,0))
	st.add_vertex((frame*p)*0.01)

func solid(mesh:Mesh,p:Vector3,size:Vector3,c:Color,metal:=0.0,b:=Basis.IDENTITY):
	var a = mesh.get_mesh_arrays()
	var v:PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	for i in a[Mesh.ARRAY_INDEX]:
		vertex(p+b*(v[i]*size),b*(normals[i]/size),c,metal)

func bead(p:Vector3,r:float,c:Color,metal:=0.0):
	solid(ball,p,Vector3.ONE*r,c,metal)

func bar(a:Vector3,b:Vector3,r:float,c:Color,metal:=0.0):
	solid(rod,(a+b)/2,Vector3(r,a.distance_to(b),r),c,metal,Basis(Quaternion(Vector3.UP,a.direction_to(b))))

func disc(p:Vector3,r:float,h:float,c:Color,m:float):
	rod.radial_segments = 36
	solid(rod,p,Vector3(r,h,r),c,m,Basis(Vector3.RIGHT,PI/2))
	rod.radial_segments = 10

func radial(a:float) -> Vector3:
	return Vector3(cos(a),sin(a),0)

func torso():
	frame = Transform3D(Basis(Vector3.UP,0.45),Vector3.ZERO)
	solid(ball,Vector3(0,26,0),Vector3(18,25,12),DARK)
	# Scalloped, folded mantle flares into the plinth.
	for i in 72:
		var strip := []
		for j in [i,i+1]:
			var a:float = 0.63+float(j)/72.0*(TAU-1.26)
			var fold := sin(11*a)+0.42*sin(19*a)
			var side := Vector3(sin(a),0,cos(a))
			for layer in [Vector3(22,0,-2),Vector3(23,21,-3),Vector3(26,37,0),Vector3(12,48,0)]:
				strip.append(side*(layer.x+fold*2)+Vector3(0,layer.y,layer.z))
		for k in 3:
			var n:Vector3 = (strip[k+4]-strip[k]).cross(strip[k+1]-strip[k]).normalized()
			for idx in [0,1,4,4,1,5]:
				vertex(strip[k+idx],n,CLOAK.lightened(0.025*k),0)
	for j in 5:
		var y := 17+j*4
		for sign_x in [-1,1]:
			var a = Vector3(0,y,13)
			var b := Vector3(sign_x*(11+j),y-1,9)
			bar(a,b,1.46,BONE)
			bar(b,Vector3(sign_x*17,y+1,2),1.45,SHADE)
	bar(Vector3(0,15,13),Vector3(0,36,13),1.9,SHADE)
	for i in 6:
		solid(ball,Vector3(0,44+i*2,0),Vector3(5,1.6,5),BONE)
	for side in [-1,1]:
		var shoulder := Vector3(side*19,37,0)
		solid(ball,shoulder,Vector3(11,8,12),IRON,0.65)
		for j in 3:
			solid(ball,shoulder+Vector3(-side*j*2,2+j*2,0),Vector3(12-j,5,13),CLOAK.lightened(j*0.035))
		for j in 3:
			var center := shoulder+Vector3(side*(4-j*2),j*3-2,0)
			solid(ball,center,Vector3(11-j,4.4,13-j),STEEL.darkened(0.15*j),0.66)
			solid(ball,center-Vector3.UP*1.15,Vector3(11-j,3.7,13-j),IRON,0.54)
			for k in [-1,0,1]:
				bead(center+Vector3(side*(10-j-abs(k)*2),1,k*7),0.92,GOLD,0.6)
		bar(Vector3(0,37,14),shoulder+Vector3(0,6,8),3,CLOAK)
	for i in 8:
		var a := 3.8+i*0.28
		var bottom := Vector3(sin(a)*25,1+abs(sin(a*4))*5,cos(a)*22)
		var neck := Vector3(sin(a)*15,44,cos(a)*14)
		var ridge := Vector3(sin(a)*27,32,cos(a)*22)
		bar(bottom,ridge,2.2,CLOAK.darkened(0.32))
		bar(ridge,neck,2.3,CLOAK)
		bead(ridge,2.3,CLOAK)
	for j in 3:
		var a := Vector3(-18,44+j,1)
		var b := Vector3(1,37+j*2,15)
		var c := Vector3(16,44+j,5)
		bar(a,b,2.3,CLOAK.lightened(0.02*j))
		bar(b,c,2.3,CLOAK.lightened(0.02*j))
	disc(Vector3(0,38,15),4,2,GOLD,0.6)
	bead(Vector3(0,38,16),2,IRON,0.5)
	bar(Vector3(-16,14,8),Vector3(14,37,13),2.3,LEATHER)
	solid(ball,Vector3(0,9,0),Vector3(19,4,16),LEATHER)
	solid(box,Vector3(0,9,16),Vector3(7,5,2),GOLD,0.6)

func head():
	frame = Transform3D(Basis(Vector3.UP,0.83)*Basis(Vector3.RIGHT,-0.20),Vector3(3,62,3))
	skull()
	helmet()

func skull():
	solid(ball,Vector3(0,2,0),Vector3(12,13,12),BONE)
	solid(ball,Vector3(0,-5,6),Vector3(9,6,8),BONE)
	solid(ball,Vector3(0,-10,10),Vector3(8,4,5),DARK)
	for side in [-1,1]:
		var x:int = side*6
		solid(ball,Vector3(x,-4,10),Vector3(4.5,2.4,3),BONE)
		solid(ball,Vector3(x,0,10.5),Vector3(4.1,3.8,2.9),DARK)
		bar(Vector3(side,2.3,13),Vector3(side*10,4,10),1.7,BONE)
		bar(Vector3(x,-13,11),Vector3(side*9,-5,4),1.7,SHADE)
		bar(Vector3(side*1.4,-6,14),Vector3(0,-2,13),1.15,DARK)
	bar(Vector3(-5,-14,11),Vector3(5,-14,11),1.9,BONE)
	for i in range(-3,4):
		for y in [-8,-12]:
			solid(box,Vector3(i*1.8,y,14.2-i*i*0.22),Vector3(1.58,2.7,2.3),BONE)
func helmet():
	# Riveted iron helmet with a projecting brim and reinforced crown.
	solid(ball,Vector3(0,7,-1),Vector3(14,12,15),STEEL,0.76)
	solid(rod,Vector3(0,6,-1),Vector3(15,3.4,16),IRON,0.65)
	solid(ball,Vector3(0,5,-1),Vector3(17,1.25,18),STEEL,0.74)
	for j in 16:
		var a = TAU*j/16
		bead(Vector3(sin(a)*15,6.7,cos(a)*16-1),0.83,GOLD,0.6)
	for j in 12:
		var a = PI*j/12
		var b := PI*(j+1)/12
		bar(Vector3(0,7+12*sin(a),15*cos(a)-1),Vector3(0,7+12*sin(b),15*cos(b)-1),1.16,EDGE,0.72)
	bead(Vector3(0,19,0),2,GOLD,0.65)

func shield():
	frame = Transform3D(Basis(Vector3.UP,0.33)*Basis(Vector3.RIGHT,-0.20),Vector3(-4,25,24))
	disc(Vector3.ZERO,24,4,IRON,0.62)
	disc(Vector3(0,0,2),23.6,1.5,EDGE,0.69)
	disc(Vector3(0,0,3),22.1,1.2,IRON,0.56)
	disc(Vector3(0,0,3.7),18.9,0.6,Color("242833"),0.28)
	for i in 16:
		var a = TAU*i/16.0
		var dir := radial(a)
		bead(dir*20.5+Vector3.BACK*3.7,1.05,GOLD,0.6)
		if i%2==0:
			var tip := dir*(17 if i%4==0 else 13)+Vector3.BACK*4.4
			var foot := dir*7+Vector3.BACK*4.4
			for side in [-1,1]:
				var corner:Vector3 = foot+radial(a+PI/2)*side*2.6
				for pt in [tip,corner,foot+Vector3.BACK]:
					vertex(pt,Vector3.BACK,GOLD if side==1 else SHADE,0.65)
	disc(Vector3(0,0,4),8,1.5,GOLD,0.6)
	solid(ball,Vector3(0,0,5),Vector3(7,7,5),STEEL,0.76)

func sword():
	frame = Transform3D.IDENTITY
	var fist := Vector3(34,41,9)
	var elbow := Vector3(25,18,6)
	bar(Vector3(20,38,-8),elbow,3.1,BONE)
	bead(elbow,4,SHADE)
	for i in [-1,1]:
		bar(elbow+Vector3(i*2,0,0),fist+Vector3(i*2,0,0),1.62,BONE)
	bar(elbow.lerp(fist,0.22),elbow.lerp(fist,0.65),4.2,LEATHER)
	for j in [0.22,0.64]:
		bar(elbow.lerp(fist,j),elbow.lerp(fist,j+0.06),4.5,GOLD,0.6)
	bead(fist,3.4,SHADE)
	frame = Transform3D(Basis(Vector3.BACK,-0.29)*Basis(Vector3.UP,0.33),fist)
	bar(Vector3(0,-10,0),Vector3(0,9,0),1.95,LEATHER)
	bead(Vector3(0,-11,0),3,GOLD,0.6)
	for i in 4:
		bar(Vector3(-3,i*2.2-3,2.1),Vector3(2,i*2.2-4,2.1),1.15,BONE)
		bead(Vector3(2,i*2.2-4,1),1.29,BONE)
	bar(Vector3(-3,-1,1),Vector3(1,4,2),1.46,BONE)
	bar(Vector3(-10,8,0),Vector3(10,8,0),1.67,IRON,0.72)
	for i in [-1,1]:
		bead(Vector3(i*10,8,0),2,GOLD,0.62)
		for z in [-1,1]:
			var n := Vector3(i*0.48,0,z).normalized()
			var a = Vector3(0,8,1.25*z)
			var b := Vector3(4.3*i,8,0)
			var c := Vector3(3.3*i,47,0)
			var e := Vector3(0,47,z)
			for pt in [a,b,c,a,c,e,e,c,Vector3(0,63,0)]:
				vertex(pt,n,EDGE if i<0 else STEEL,0.7)
