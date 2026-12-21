extends "res://preview/gallows/BoneGuard.gd"

const CHARCOAL := Color("39373a")
const OXBLOOD := Color("71322b")
const SKIN := Color("bc8565")
const HAIR := Color("c0b5a8")
const RUST := Color("96512f")
static var models := {}

func sculpt(kind:String) -> ArrayMesh:
	if models.has(kind): return models[kind]
	ball.radial_segments = 12
	ball.rings = 7
	ball.radius = 1
	ball.height = 2
	rod.radial_segments = 8
	rod.bottom_radius = 1
	rod.top_radius = 1
	rod.height = 1
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var undead := kind in ["pale_lady","undead_base"] or kind.begins_with("hollow_skeleton")
	plinth(CHARCOAL if undead else OXBLOOD)
	frame.origin.y = 11
	match kind:
		"undead_base","human_base": pass
		"hollow_skeleton_sword","hollow_skeleton","hollow_skeleton_bow","hollow_skeleton_spear": guard(kind)
		"pale_lady":
			mantle(CHARCOAL,0.0)
			disc(Vector3(0,40,24),5,2,GOLD,0.7)
			bead(Vector3(0,40,26),2.7,LEATHER)
			portrait(true,false)
		"scavenger","vagrant":
			var hood := kind=="scavenger"
			mantle(OXBLOOD if hood else Color("72352d"),0.37 if hood else 0.62)
			arms(hood)
			portrait(false,hood)
	st.index()
	models[kind] = st.commit()
	return models[kind]

func plinth(color:Color):
	rod.radial_segments = 48
	for layer in [[37,1,2,DARK],[38,2.6,1.2,GOLD],[37,6,6,color.darkened(0.33)],
			[36,9,1,GOLD],[35,10,1.5,color],[31,10.9,0.6,DARK]]:
		solid(rod,Vector3.UP*layer[1],Vector3(layer[0],layer[2],layer[0]),layer[3],0.38)
	rod.radial_segments = 8
	for i in 20:
		var a := TAU*i/20
		bead(Vector3(sin(a)*37,6,cos(a)*37),1.12,GOLD,0.65)

# Rings from the belt up to the neck. Open the front to expose the rib cage or shirt.
func mantle(color:Color,gap:float):
	solid(ball,Vector3(0,23,0),Vector3(22,29,16),DARK if color==CHARCOAL else Color("785540"))
	var rings := [Vector3(26,0,21),Vector3(28,25,20),Vector3(32,41,19),Vector3(26,49,17),Vector3(13,55,12)]
	for i in 64:
		var strip:Array[Vector3] = []
		for j in [i,i+1]:
			var a:float = gap+(TAU-2*gap)*j/64.0
			for k in rings.size():
				var ring:Vector3 = rings[k]
				var fold := 1.65*sin(12*a+k*0.43)+0.85*sin(19*a)
				var hem := 2.0+3.0*sin(a*9) if k==0 and gap>0 else 0.0
				strip.append(Vector3((ring.x+fold)*sin(a),ring.y+hem,(ring.z+fold)*cos(a)))
		for k in 4:
			var normal := (strip[k+5]-strip[k]).cross(strip[k+1]-strip[k]).normalized()
			for idx in [0,1,5,5,1,6]:
				vertex(strip[k+idx],normal,color.darkened(0.08*(3-k)),0)
	var folds := 2 if gap>0.5 else 3
	for j in folds:
		var collar:Array[Vector3] = []
		for i in range(-12,13):
			var a := i*0.195
			var y := 34+7*j+12*absf(sin(a))+3*sin(a*3+j+gap*6)
			collar.append(Vector3((30-3*j)*sin(a),y,(22-j)*cos(a)))
		cord(collar,4.6,3.1,color.lightened(0.035*j))
	for i in range(-5,6):
		if abs(i)<gap*6: continue
		var a := i*0.26
		cord([Vector3(sin(a)*28,6,cos(a)*21),Vector3(sin(a)*29,19,cos(a)*21),
			Vector3(sin(a)*23,30,cos(a)*22),Vector3(sin(a)*12,39,21)],1.2,3.5,color)
	solid(rod,Vector3(0,4,0),Vector3(26,7,22),LEATHER)
	solid(box,Vector3(0,4,22),Vector3(11,7,2),GOLD,0.5)
	solid(box,Vector3(0,4,23),Vector3(7,3.5,1),DARK)

# Sweep a tapered ridge along a fold, strand of hair or the seam of a hood.
func cord(path:Array,r:float,tip:float,color:Color):
	var last:Array[Vector3] = []
	var axis := Vector3.BACK
	for i in path.size():
		var tangent:Vector3 = path[mini(i+1,path.size()-1)]-path[maxi(0,i-1)]
		tangent = tangent.normalized()
		if absf(axis.dot(tangent))>0.99: axis = Vector3.UP
		var across := tangent.cross(axis).normalized()
		axis = across.cross(tangent)
		var ring:Array[Vector3] = []
		for j in 9:
			var a := TAU*j/8
			ring.append(axis*cos(a)+across*sin(a))
		if i>0:
			for j in 8:
				for index in [0,1,2,2,1,3]:
					var k := i if index>=2 else i-1
					var n := ring[j+index%2] if index>=2 else last[j+index%2]
					var size := lerpf(r,tip,float(k)/(path.size()-1))
					vertex(path[k]+n*size,n,color,0)
		last = ring

func guard(kind:String):
	mantle(CHARCOAL,0.53)
	for i in 5:
		for s in [-1,1]:
			bar(Vector3(0,13+4*i,17),Vector3(s*11,11+4*i,14),1.6,BONE)
	bar(Vector3(0,10,17),Vector3(0,34,17),2,SHADE)
	for i in 5:
		solid(ball,Vector3(1,50+i*3,2),Vector3(5,2,5),SHADE)
	frame = Transform3D(Basis(Vector3.UP,0.82)*Basis(Vector3.RIGHT,-0.32),Vector3(2,81,4))
	frame.basis = frame.basis.scaled(Vector3.ONE*1.14)
	skull()
	if kind=="hollow_skeleton_bow":
		frame = Transform3D(Basis(Vector3.UP,0.32),Vector3(4,46,24))
		cord([Vector3(-26,-26,0),Vector3(-4,-21,0),Vector3(9,-12,0),
			Vector3(17,5,0),Vector3(19,19,0),Vector3(14,38,0)],1.8,1.4,Color("966532"))
		bar(Vector3(-26,-26,0),Vector3(14,38,0),0.48,BONE)
		bar(Vector3(-19,-12,-2),Vector3(26,5,-2),0.9,SHADE)
		for s in [-1,1]:
			var fist := Vector3(14*s,5*s-6,0)
			bar(Vector3(22*s,-14,-15),fist,2.8,SHADE)
			bead(fist,4,BONE)
		return
	if kind=="hollow_skeleton_sword" or kind=="hollow_skeleton_spear":
		buckler()
	frame = Transform3D(Basis(Vector3.BACK,-0.19),Vector3(29,40,18))
	bar(Vector3(-9,-10,-13),Vector3.ZERO,3,SHADE)
	if kind=="hollow_skeleton_sword":
		blade(39,RUST,BONE)
		return
	bar(Vector3.DOWN*25,Vector3.UP*43,2,LEATHER)
	bead(Vector3.ZERO,4,BONE)
	if kind=="hollow_skeleton_spear":
		cord([Vector3.UP*41,Vector3.UP*48,Vector3.UP*62],4,0.12,EDGE)
	else:
		cord([Vector3.UP*39,Vector3.UP*47,Vector3(6,52,0),Vector3(14,51,0),
			Vector3(20,44,0),Vector3(21,40,0)],3.8,0.2,EDGE)

func buckler():
	frame = Transform3D(Basis(Vector3.UP,0.18)*Basis(Vector3.RIGHT,-0.33),Vector3(-17,37,23))
	disc(Vector3.ZERO,22,4,IRON,0.4)
	disc(Vector3.BACK*2,20,2,LEATHER,0)
	for i in range(-3,4):
		var h := sqrt(361.0-i*i*25)
		solid(box,Vector3(5*i,0,3),Vector3(4.7,h*2,1),Color("865635").darkened(0.08*abs(i)))
		bar(Vector3(5*i-1,-h*0.83,3.5),Vector3(5*i-0.5,h*0.68,3.5),0.36,LEATHER)
	disc(Vector3.BACK*4,8,1,RUST,0.55)
	solid(ball,Vector3.BACK*4,Vector3(6,6,4),STEEL,0.55)
	for i in 12:
		bead(radial(i*TAU/12)*19+Vector3.BACK*3,1.1,GOLD,0.6)

func blade(length:float,color:Color,hand:Color):
	bar(Vector3.DOWN*9,Vector3.UP*7,2.1,LEATHER)
	bar(Vector3(-8,7,0),Vector3(8,7,0),1.7,IRON,0.6)
	bead(Vector3.DOWN*10,2.8,RUST,0.52)
	for i in 4:
		bar(Vector3(-4,3-i*2,2),Vector3(2,2-i*2,2),1.3,hand)
	for s in [-1,1]:
		var a := Vector3(0,7,1.8)
		var b := Vector3(s*4,7,0)
		var c := Vector3(s*3,length,0)
		var d := Vector3(0,length,1.3)
		for pt in [a,b,c,a,c,d,d,c,Vector3.UP*(length+8)]:
			vertex(pt,Vector3(s*0.55,0,1).normalized(),color.lightened(0.16) if s<0 else color.darkened(0.24),0.5)

func arms(hood:bool):
	for s in [-1,1]:
		var elbow := Vector3(s*25,16,14)
		var fist := Vector3(s*8,32,27)
		if hood: fist = Vector3(-20,33,26) if s<0 else Vector3(12,18,23)
		bar(Vector3(s*24,40,6),elbow,7,Color("654639"))
		for j in 3:
			solid(ball,Vector3(s*24,26+5*j,11-j),Vector3(8+j,5,11),OXBLOOD.darkened(0.22-j*0.08) if hood else Color("644637"))
		bead(elbow,6,SKIN)
		bar(elbow,fist,5,SKIN)
		bead(fist,5,SKIN)
		for j in 4:
			bar(fist+Vector3(0,3-2*j,4),fist+Vector3(-s*5,4-2*j,5),1.35,SKIN)
	if hood:
		var old := frame
		frame *= Transform3D(Basis(Vector3.BACK,0.38),Vector3(-20,33,26))
		blade(25,EDGE,SKIN)
		frame = old
	else:
		solid(ball,Vector3(0,35,26),Vector3(10,8,7),Color("817565"))

func portrait(mage:bool,hood:bool):
	var skin := Color("afa193") if mage else SKIN
	var hair := HAIR if mage else Color("534139")
	frame = Transform3D(Basis(Vector3.UP,0.79 if mage else -0.75)*Basis(Vector3.RIGHT,-0.43),Vector3(0,79,5))
	solid(ball,Vector3(0,2,0),Vector3(13,16,14),skin)
	solid(ball,Vector3(0,-7,5),Vector3(10,10,10),skin)
	solid(ball,Vector3(0,-4,14),Vector3(2.6,5.2,3.6),skin)
	solid(ball,Vector3(0,-12,12),Vector3(5,1.3,2.5),DARK)
	solid(ball,Vector3(0,-14,11),Vector3(6,3,3),skin.darkened(0.12))
	for j in 2:
		cord([Vector3(-8,4+j*2,10),Vector3(0,3+j*2,13.8),Vector3(8,4+j*2,10)],0.6,0.5,skin.darkened(0.25))
	for s in [-1,1]:
		solid(ball,Vector3(12*s,-3,1),Vector3(2.5,4.7,3),skin)
		solid(ball,Vector3(5*s,-2,12),Vector3(4,1.8,2),DARK)
		solid(ball,Vector3(6*s,-5,11),Vector3(4,2.6,2.9),skin.darkened(0.06))
		if not mage:
			solid(ball,Vector3(5*s,-2,13.7),Vector3(2,1.1,0.9),Color("e3c7a0"))
			bead(Vector3(5*s,-2,14.4),0.84,DARK)
		cord([Vector3(s,0,14),Vector3(5*s,1,14),Vector3(10*s,1,10)],1.9,0.8,hair)
		cord([Vector3(s,-9,14),Vector3(5*s,-10,14),Vector3(8*s,-14,10)],2,0.7,hair if mage else skin.darkened(0.3))
	if hood:
		solid(ball,Vector3(0,3,-4),Vector3(18,18,19),OXBLOOD)
		for j in 4:
			var border:Array[Vector3] = []
			for i in range(-14,15):
				var a := i*0.16
				border.append(Vector3((14+j)*sin(a),16*cos(a)-j,12+3*cos(a)-j*4))
			cord(border,3.2,3.6,OXBLOOD.lightened(0.045 if j==0 else 0.0))
		for s in [-1,1]:
			cord([Vector3(14*s,4,7),Vector3(14*s,-10,10),Vector3(19*s,-25,4)],4.5,6,OXBLOOD)
	elif mage:
		for i in 15:
			var a := 0.88+i*0.32
			var side := Vector3(sin(a),0,cos(a))
			var crown := Vector3(0,15,3)
			var brow := side*13+Vector3.UP*10
			var end := side*23+Vector3(0,-24+4*sin(i),-7)
			cord([crown,brow*0.67+Vector3.UP*9,brow,side*15+Vector3.UP*4,
				side*15+Vector3(0,-7,-3),side*19+Vector3(0,-15,-3),end],4.7,1,hair.darkened(0.065*(i%3)))
		for i in range(-4,5):
			cord([Vector3(i*2,-10,12),Vector3(i*2.2,-16,13),Vector3(i*1.8+1,-21,14),
				Vector3(i*1.7,-33+abs(i)*2,13)],3.2,0.5,hair.darkened(0.08*abs(i%3)))
	else:
		for i in 13:
			var a := 1.25+i*0.31
			solid(ball,Vector3(12*sin(a),3,13*cos(a)),Vector3(2.6,6,2.6),hair)
