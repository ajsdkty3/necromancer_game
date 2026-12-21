extends "res://preview/gallows/Carved.gd"

const IVORY := Color("eee7ce")
const PEARL := Color("cdd1d3")
const SLATE := Color("495066")
const GILT := Color("e2ae53")
const SUN := Color("ffec9d")
const AZURE := Color("48acc3")
const ROSE := Color("f5bd98")
const FLAX := Color("e1ad63")
static var knight_mesh:ArrayMesh

func vertex(p:Vector3,n:Vector3,c:Color,metal:float):
	if c!=ROSE:
		super(p,n,c,metal)
		return
	st.set_normal((frame.basis*n).normalized())
	st.set_color(c)
	st.set_uv(Vector2(0,1))
	st.add_vertex((frame*p)*0.01)

func build() -> ArrayMesh:
	if knight_mesh: return knight_mesh
	ball.radial_segments = 16
	ball.rings = 10
	ball.radius = 1
	ball.height = 2
	rod.radial_segments = 10
	rod.bottom_radius = 1
	rod.top_radius = 1
	rod.height = 1
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	plinth(OXBLOOD)
	armor()
	halo()
	likeness()
	kite()
	longsword()
	st.index()
	knight_mesh = st.commit()
	return knight_mesh

# Horizontal oval sections, from chin to crown or waist to collar.
func sculpt_rings(profile:Array,color:Color,metal:float):
	var last:Array[Vector3] = []
	for section in profile:
		var ring:Array[Vector3] = []
		for i in 24:
			var angle := TAU*i/24
			ring.append(Vector3(sin(angle)*section.x,section.y,cos(angle)*section.z+section.w))
		if not last.is_empty():
			for i in 24:
				var n := (last[i]-last[i-1]).cross(ring[i]-last[i]).normalized()
				for p in [last[i-1],ring[i-1],ring[i],last[i-1],ring[i],last[i]]:
					var smooth_n := Vector3(p.x*1.16,p.y*0.77,p.z-2.0).normalized()
					vertex(p,n.lerp(smooth_n,0.78) if color==ROSE else n,color,metal)
		last = ring

func armor():
	frame = Transform3D.IDENTITY
	solid(ball,Vector3(0,35,-5),Vector3(27,29,20),OXBLOOD)
	sculpt_rings([Vector4(23,11,17,0),Vector4(19,27,15,1),Vector4(25,43,20,2),
		Vector4(23,51,17,1),Vector4(11,60,10,0)],PEARL,0.48)
	for j in 3:
		var y := 14+6*j
		solid(rod,Vector3(0,y,0),Vector3(24-j,5.9,19-j),SLATE,0.44)
		solid(rod,Vector3(0,y+2,0),Vector3(24.3-j,1.6,19.4-j),GILT,0.6)
	solid(ball,Vector3(0,59,0),Vector3(11,12,10),SLATE)
	for s in [-1,1]:
		for j in 3:
			var p := Vector3(s*(27-j*2),45+j*5,-1)
			solid(ball,p,Vector3(11,7,14),GILT,0.69)
			solid(ball,p+Vector3.UP*2,Vector3(11,7,14),IVORY,0.42)
			bead(p+Vector3(0,1,14),1.35,GILT,0.7)
		for j in 3:
			cord([Vector3(0,34+5*j,22),Vector3(s*10,37+5*j,20),Vector3(s*20,46+4*j,12)],1.65,0.7,GILT)
		bar(Vector3(s*25,46,2),Vector3(s*26,26,10),7,SLATE,0.44)
	disc(Vector3(0,49,21),5,1.6,GILT,0.66)
	bead(Vector3(0,49,23),3.25,AZURE,0.46)

func halo():
	frame = Transform3D(Basis(Vector3.RIGHT,-0.62),Vector3(1,72,-7))
	for i in 48:
		var a := radial(i*TAU/48)
		var b := radial((i+1)*TAU/48)
		bar(a*23,b*23,1.18,GILT,1.35)
		bar(a*25,b*25,0.48,SUN,1.92)
		if i%3==0:
			var length := 34 if i%12==0 else (30 if i%6==0 else 27)
			bar(a*24,a*length,0.66,SUN,1.8)
			bead(a*24,1.52,SUN,1.65)

func likeness():
	frame = Transform3D(Basis(Vector3.UP,-0.63)*Basis(Vector3.RIGHT,-0.51),Vector3(-1,78,6))
	solid(ball,Vector3(0,2,-5),Vector3(15,17,14),FLAX)
	sculpt_rings([Vector4(1,-14,2,8),Vector4(5,-12,6,6),Vector4(9,-7,10,3),
		Vector4(11,-3,12,2),Vector4(11.7,1,12,1.5),Vector4(12,7,12,1),
		Vector4(10,12,10,0),Vector4(1,15,1,0)],ROSE,0)
	for s in [-1,1]:
		# Downcast eyes, with a narrow upper lash.
		cord([Vector3(s*1.6,2,13.6),Vector3(s*5,3,12.9),Vector3(s*9,2.2,9.9)],0.64,0.28,Color("865139"))
		cord([Vector3(s*2,-1.1,13.9),Vector3(s*5,-1.55,13.1),Vector3(s*8,-0.58,11.2)],0.48,0.69,Color("402525"))
		cord([Vector3(0,-8,13.2),Vector3(s*1,-7.5,13.25),Vector3(s*3,-7.75,12.7)],0.57,0.2,Color("b65a50"))
		for i in 6:
			var tone := FLAX.lightened(0.12*(i%3))
			var z := 7-i*3
			cord([Vector3(0,15,z),Vector3(8*s,14,z),Vector3(13*s,7,z),
				Vector3(14*s,-3,z),Vector3((16+i%3)*s,-12+i,z-2),Vector3(16*s,-21,z-4),
				Vector3((20+2*sin(i))*s,-32+i,z-8)],3.9,1.2,tone)
		cord([Vector3(0,14,10),Vector3(s*7,11,11),Vector3(s*12,4,9),
			Vector3(s*11,-5,10),Vector3(s*14,-13,12),Vector3(s*12,-22,13)],2.6,0.48,Color("f7ce84"))
		cord([Vector3(0,5,14),Vector3(s*8,8,12),Vector3(s*14,10,5)],1.16,0.76,GILT)
		bead(Vector3(11*s,-6,6),1.68,SUN,1.58)
	solid(ball,Vector3(0,-3,13.3),Vector3(1.39,3.1,1.76),ROSE)
	solid(ball,Vector3(0,-8.25,12.9),Vector3(2.1,0.59,0.54),Color("ce7466"))
	solid(ball,Vector3(0,6.5,14),Vector3(2.6,4.2,1.5),GILT,0.68)
	solid(ball,Vector3(0,6.5,15),Vector3(1.5,2.7,1.4),AZURE,0.52)

func kite():
	frame = Transform3D(Basis(Vector3.UP,-0.24)*Basis(Vector3.RIGHT,-0.48),Vector3(19,36,22))
	var rim := [Vector3(0,20,0),Vector3(16,14,0),Vector3(15,-4,0),Vector3(10,-13,0),
		Vector3(0,-23,0),Vector3(-10,-13,0),Vector3(-15,-4,0),Vector3(-16,14,0)]
	for i in rim.size():
		var a:Vector3 = rim[i-1]
		var b:Vector3 = rim[i]
		var center := Vector3.BACK*5
		var n := (center-a).cross(b-a).normalized()
		for pt in [a,b,center]: vertex(pt,n,IVORY,0.32)
		bar(a,b,1.39,GILT,0.68)
		bead(a,1.49,GILT,0.7)
	for i in 8:
		var dir := radial(i*TAU/8)
		var length := 16 if i==6 else (12 if i%2==0 else 8)
		cord([Vector3.BACK*6,dir*5+Vector3.BACK*5,dir*length+Vector3.BACK*3],2.2,0.22,GILT)
	bead(Vector3.BACK*6,3.65,SLATE,0.61)
	bead(Vector3.BACK*8,2.65,AZURE,0.52)

func longsword():
	frame = Transform3D(Basis(Vector3.BACK,0.085),Vector3(-28,38,19))
	bar(Vector3(2,-12,-10),Vector3.ZERO,6.3,PEARL,0.55)
	bar(Vector3.DOWN*12,Vector3.UP*8,2.1,SLATE)
	bead(Vector3.DOWN*12,3.5,GILT,0.78)
	for i in 4:
		bar(Vector3(-3.3,3-i*2,2),Vector3(3,4-i*2,2),1.4,PEARL,0.52)
	for s in [-1,1]:
		cord([Vector3.UP*9,Vector3(6*s,10,0),Vector3(11*s,14,0)],2.23,0.55,GILT)
		var a := Vector3(4*s,10,0)
		var b := Vector3(2.6*s,50,0)
		var c := Vector3(0,50,1.5)
		var d := Vector3(0,10,2)
		for pt in [a,b,c,a,c,d,c,b,Vector3.UP*61]:
			vertex(pt,Vector3(s*0.55,0,1).normalized(),IVORY if s<0 else PEARL,0.76)
	bar(Vector3(0,12,2),Vector3(0,51,1.55),0.48,SUN,1.85)
	bead(Vector3(0,10,2),3.3,GILT,0.8)
	bead(Vector3(0,10,4),1.98,AZURE,0.5)
