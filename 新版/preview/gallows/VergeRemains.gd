extends Node3D

const BONE = Color("81735f")
const HORN = Color("604f3c")
const BLACK = Color("211e1d")
const WING = Color("302d31")
const X = Vector3.RIGHT
const Y = Vector3.UP
const Z = Vector3.BACK
var surface := SurfaceTool.new()
var paint := ShaderMaterial.new()
var placement := Transform3D.IDENTITY
const CROW_SCALE = .64


func build(board, field, pose: Transform3D):
	name = "VergeRemains"
	board.add_child(self)
	transform = pose
	paint.shader = preload("res://preview/gallows/carved.gdshader")
	paint.set_shader_parameter("grain",preload("res://preview/gallows/heath.png"))
	paint.set_shader_parameter("scenery",true)
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	paint.set_shader_parameter("tint",Color("ddd9d0"))
	paint.set_shader_parameter("muted_verge",true)
	paint.set_shader_parameter("field_extent",field.extent)
	# Bake separate resting angles, retaining a single static mesh.
	var lean := Basis(Y,-.21)*Basis(Z,-.16)*Basis(X,-.58)
	placement = Transform3D(lean,Vector3(-.09,-.075,-.035))
	var support := thorax(-Y*.55)
	var perch := placement*support
	placement = Transform3D(Basis(Y,-.33)*Basis(X,-.09),on_ground(field,-1.22,.21)+Y*.018)
	placement.basis = placement.basis.scaled(Vector3.ONE*.70)
	skull(Vector3.ZERO)
	var feet := on_ground(field,1.06,.015)
	bird(perch,1)
	bird(feet,-1)
	finish_part(Vector3.ZERO)
	head(perch,1)
	head(feet,-1)

func on_ground(field,x:float,z:float) -> Vector3:
	var w := transform*Vector3(x,0,z)
	var ground:Vector3 = field.ground(Vector2(w.x,w.z))
	return Vector3(x,ground.y-transform.origin.y,z)

func thorax(origin:Vector3) -> Vector3:
	# Retain the short section of cervical spine still attached to the ribs.
	var perch := Vector3.ZERO
	for i in range(4,7):
		var t := i/6.0
		var neck := origin+Vector3(-.94+.57*t,.518+.227*t-.058*sin(PI*t),0)
		sweep([neck-X*.064,neck-X*.023,neck+X*.038,neck+X*.065],[.044,.076,.065,.044],BONE)
		sweep([neck-Z*.11,neck+Y*.033,neck+Z*.11],[.016,.048,.016],BONE,X)
	for i in 16:
		var t := i/15.0
		var root := origin+Vector3(-.34+1.23*t,.75+.112*t+.042*sin(PI*t),0)
		sweep([root-X*.047,root-X*.022,root+X*.027,root+X*.046],[.039,.059,.048,.042],BONE)
		var tip := root+Vector3(.074,.062+.158*exp(-pow((i-2.0)/3.8,2)),0)
		if i in [1,5,11]: tip = root.lerp(tip,.48)
		sweep([root,root.lerp(tip,.64),tip,tip+Y*.014],[.034,Vector2(.022,.014),.022,.006],BONE)
		if i==9: perch = tip+Y*.014
		if i>=13 or i==10: continue
		# Near-vertical first ribs, expanding barrel, swept-back costal arch.
		var span := sin(PI*(i+1)/15.0)
		var width := .138+.248*span
		var depth := .55+.218*span
		var reach := PI-.98*smoothstep(7,12,i)
		for side in [-1,1]:
			var arc := []
			var sizes := []
			var broken:bool = side==1 and i in [2,8]
			for j in 21:
				var a := (1.02 if broken else reach)*j/20.0
				var drop := (1-cos(a))*.5
				var bow := (.013*i-.02)*sin(a)-.065*drop
				arc.append(root+Vector3(bow,-depth*drop,side*width*sin(a)*(.79+.42*drop)))
				sizes.append(Vector2(.021+.005*cos(a),.014+.004*cos(2*a)))
			sweep(arc,sizes,BONE,X)
			if i<8 and not broken:
				var end:Vector3 = arc.back()
				sweep([end,end.lerp(origin+Vector3(-.39+.075*i,.10,0),.5),
					origin+Vector3(-.39+.075*i,.10,0)],[.017,.021,.017],BONE,X)
	sweep([origin+Vector3(-.49,.145,0),origin+Vector3(-.38,.10,0),
		origin+Vector3(.14,.095,0),origin+Vector3(.25,.10,0)],[.018,.045,.053,.012],BONE)
	return perch

func skull(p:Vector3):
	# Longitudinal stations: distance from orbit, half width, ridge height,
	# and drop to the edge of the flat frontal / nasal plate.
	var sections := [
		Vector4(-.246,.078,.149,.039),Vector4(-.204,.135,.196,.031),
		Vector4(-.146,.151,.194,.026),Vector4(-.084,.141,.177,.021),
		Vector4(-.018,.145,.171,.013),Vector4(.056,.133,.165,.013),
		Vector4(.134,.125,.154,.017),Vector4(.184,.112,.147,.021),
		Vector4(.272,.103,.131,.022),Vector4(.334,.092,.12,.022),
		Vector4(.43,.079,.106,.022),Vector4(.55,.069,.086,.017),
		Vector4(.65,.059,.061,.013),Vector4(.703,.042,.039,.009),
		Vector4(.723,.025,.012,.008)]
	for sign_z in [-1,1]:
		var side:Vector3 = Z*sign_z
		var prev := []
		for section in sections:
			var mid:Vector3 = p-X*section.x+Y*section.z
			var edge:Vector3 = mid+side*section.y-Y*section.w
			var row := [mid,mid+side*section.y*.6+Y*.004,edge,
				edge-side*.018-Y*.036,edge-side*.029-Y*.182]
			if section.x>.14:
				row[3] = edge+side*.005-Y*.028
				row[4] = edge-side*.027-Y*.116
			if section.x>.4:
				# Keep the muzzle continuous down to the soil.
				row[3] = edge+side*.003-Y*.022
				row[4] = edge-side*.012-Y*.124
			if not prev.is_empty():
				for j in 4:
					panel(prev[j],row[j],row[j+1],prev[j+1],BONE if j<3 else HORN)
			prev = row
		panel(prev[0],prev[2],prev[4],prev[0]-Y*.132,BONE)
		var base := p+side*.138+X*.164+Y*.13
		sweep([base-side*.06,base,base+side*.105+Y*.02,
			base+side*.23+X*.042+Y*.053,base+side*.357+X*.049+Y*.15,
			base+side*.433+X*.061+Y*.293,base+side*.439+X*.073+Y*.464],
			[.033,.103,.09,.069,.046,.025,.002],Color("705942"),X)
		# A lateral socket with a recessed inner wall and a projecting brow.
		var center := p+side*.164+Y*.099-X*.058
		var outward := (side+Y*.33).normalized()
		var up := (Y-side*.33).normalized()
		var last := []
		for i in 25:
			var a := TAU*i/24
			var ray := X*.076*cos(a)+up*.061*sin(a)
			var rim := center+ray
			var ring := [center-outward*.089+ray*.54,rim,rim+ray*.27+outward*.006,
				rim+ray*.49-outward*.082]
			if i>0:
				for j in 3:
					panel(last[j],ring[j],ring[j+1],last[j+1],Color("33291f") if j==0 else BONE)
			last = ring
		# Blend the cheek into the solid muzzle.
		sweep([center+X*.108-Y*.025,center-Y*.067,p-X*.179+side*.123+Y*.043,
			p-X*.284+side*.102+Y*.069,p-X*.378+side*.074+Y*.053],
			[.021,.023,.033,.039,.012],BONE,Z)

func panel(a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color):
	var normal := (b-a).cross(d-a).normalized()
	if normal.y<0: normal = -normal
	for pt in [a,b,c,a,c,d]:
		vertex(pt,normal,color)

func vertex(pt:Vector3,normal:Vector3,color:Color):
	var pos := placement*pt
	if color==BONE:
		var dirt := 1.0-smoothstep(-.025,.17,pos.y)
		color = color.lerp(Color("554937"),dirt*.62)
	surface.set_color(color)
	surface.set_normal((placement.basis*normal).normalized())
	surface.add_vertex(pos)

func bird(anchor:Vector3,side:int):
	placement = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*CROW_SCALE),anchor)
	var p := Vector3.ZERO
	var f := X*side
	for leg in [-1,1]:
		var foot:Vector3 = p+Z*leg*.046
		sweep([foot+f*.074,foot,foot+Y*.15-f*.035],[.003,.013,.02],BLACK)
	sweep([p-f*.445+Y*.122,p-f*.27+Y*.155,p+Y*.21],
		[Vector2(.014,.069),Vector2(.03,.06),.034],BLACK)
	sweep([p-f*.27+Y*.16,p-f*.075+Y*.215,p+f*.087+Y*.257,p+f*.147+Y*.346],
		[.02,.132,.119,.062],BLACK)
	for wing in [-1,1]:
		var w:Vector3 = p+Z*wing*.084
		sweep([w-f*.322+Y*.158,w-f*.12+Y*.233,w+f*.024+Y*.25,w+f*.081+Y*.244],
			[.004,Vector2(.067,.034),Vector2(.093,.046),.024],WING)

func head(anchor:Vector3,side:int) -> Node3D:
	placement = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*CROW_SCALE),anchor)
	var p := Vector3.ZERO
	var f := X*side
	var c := p+f*.146+Y*.366
	sweep([c-f*.115,c-f*.03,c+f*.049,c+f*.104],[.01,.099,.09,.025],BLACK)
	sweep([c+f*.061,c+f*.125-Y*.005,c+f*.242-Y*.053],[.047,.039,.002],Color("181616"))
	var pivot := finish_part(placement*(c-Y*.06))
	pivot.set_script(preload("res://preview/gallows/CrowMotion.gd"))
	pivot.configure(side,0 if side==1 else 1,CROW_SCALE)
	return pivot

# Build elliptical sections in site coordinates before separating the moving heads.
func sweep(path:Array,radii:Array,color:Color,axis:=Z):
	var previous := []
	for i in path.size():
		var tangent: Vector3 = (path[mini(i+1,path.size()-1)]-path[maxi(i-1,0)]).normalized()
		var u := axis.cross(tangent).normalized()
		var v := tangent.cross(u)
		var r:Vector2 = radii[i] if radii[i] is Vector2 else Vector2.ONE*radii[i]
		var ring := []
		for j in 10:
			var a := TAU*j/10
			var normal := u*cos(a)+v*sin(a)
			var pt:Vector3 = path[i]+u*r.x*cos(a)+v*r.y*sin(a)
			ring.append([pt,normal])
		if i>0:
			for j in 10:
				var k := (j+1)%10
				for point in [previous[j],previous[k],ring[k],previous[j],ring[k],ring[j]]:
					vertex(point[0],point[1],color)
		previous = ring

func finish_part(pivot:Vector3) -> Node3D:
	var joint := Node3D.new()
	add_child(joint)
	joint.position = pivot
	var part := MeshInstance3D.new()
	surface.index()
	part.mesh = surface.commit()
	part.material_override = paint
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	joint.add_child(part)
	part.position = -pivot
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	return joint
