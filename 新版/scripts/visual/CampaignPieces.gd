extends "res://preview/gallows/Carved.gd"
## Cached low-poly miniatures, in hundredths of one logical cell.
static var campaign_models := {}

func model(kind:String, undead:bool) -> ArrayMesh:
	var key := kind+str(undead)
	if campaign_models.has(key): return campaign_models[key]
	ball.radial_segments = 12
	ball.rings = 6
	ball.radius = 1
	ball.height = 2
	rod.radial_segments = 10
	rod.bottom_radius = 1
	rod.top_radius = 1
	rod.height = 1
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var cloth := Color("384b49") if undead else Color("663e36")
	var flesh := Color("8b9d86") if undead else SKIN
	if kind == "rock":
		for i in 3:
			solid(ball,Vector3((i-1)*17,12+i*3,(i%2)*13-6),Vector3(22,19,23),Color("666353"))
	elif kind == "log":
		bar(Vector3(-32,12,-19),Vector3(32,12,19),12,LEATHER)
		bar(Vector3(3,12,0),Vector3(12,27,-17),4,LEATHER)
	elif kind == "corpse":
		solid(ball,Vector3(0,8,0),Vector3(13,7,25),Color("655e53"))
		bead(Vector3(0,9,26),9,SHADE)
		for side in [-1,1]: bar(Vector3(side*5,6,-16),Vector3(side*12,5,-33),4,CHARCOAL)
	else:
		plinth(cloth)
		frame.origin.y = 11
		match kind:
			"dog": animal(flesh)
			"maggot": larva()
			"rotfly","flydemon": fly(kind == "flydemon")
			"skull":
				bar(Vector3.ZERO,Vector3(0,30,0),1.5,Color("5b8279"))
				frame.origin.y = 55
				skull()
			"wraith":
				mantle(Color("7f9896"),0.5)
				frame.origin = Vector3(0,84,0)
				skull()
			"skeleton_hammer","skeleton_chain":
				guard("hollow_skeleton_sword" if kind == "skeleton_hammer" else "hollow_skeleton")
				frame = Transform3D(Basis.IDENTITY,Vector3(26,50,20))
				if kind == "skeleton_hammer":
					solid(box,Vector3(0,34,0),Vector3(21,12,14),STEEL,0.6)
				else:
					for i in 10: bead(Vector3(-i*3,-i*3,2),2.3,IRON,0.6)
			_: humanoid(kind,cloth,flesh)
	st.index()
	campaign_models[key] = st.commit()
	return campaign_models[key]

func animal(color:Color):
	solid(ball,Vector3(0,23,0),Vector3(14,15,27),color.darkened(0.25))
	for x in [-10,10]:
		for z in [-17,17]: bar(Vector3(x,23,z),Vector3(x,2,z+3),3.6,color)
	bead(Vector3(0,36,24),12,color)
	solid(ball,Vector3(0,31,35),Vector3(7,6,13),color)
	for x in [-7,7]:
		bar(Vector3(x,43,23),Vector3(x,53,19),3,color.darkened(0.3))
		bead(Vector3(x,38,33),1.7,Color("ce8753"))
	bar(Vector3(0,25,-23),Vector3(5,36,-37),3,color)

func larva():
	for i in 7:
		solid(ball,Vector3(0,12,-25+i*8),Vector3(13,11,9),Color("b3aa83").darkened(i*0.025))
	bead(Vector3(0,14,31),9,LEATHER)
	for x in [-5,5]: bar(Vector3(x,11,36),Vector3(x*2,8,41),2,BONE)

func fly(large:bool):
	var size := 1.2 if large else 0.85
	frame.basis = Basis.IDENTITY.scaled(Vector3.ONE*size)
	solid(ball,Vector3(0,37,-5),Vector3(17,25,17),Color("59634c"))
	bead(Vector3(0,61,10),12,CHARCOAL)
	for x in [-1,1]:
		bead(Vector3(x*8,64,18),7,Color("a46642"))
		solid(ball,Vector3(x*23,45,-7),Vector3(18,3,26),Color("a4a696"),0.2,Basis(Vector3.FORWARD,x*0.4))
		for i in 3:
			bar(Vector3(x*9,32+i*6,0),Vector3(x*28,12+i*4,20-i*12),2,CHARCOAL)

func humanoid(kind:String,cloth:Color,flesh:Color):
	var bulky := kind in ["brute","abomination","revenant","gor"]
	var robes := kind in ["pale_lady","silas","elizabeth","lucas","vlad"]
	if bulky: frame.basis = Basis.IDENTITY.scaled(Vector3(1.08,1.08,1.08))
	if robes:
		mantle(Color("453d55") if kind == "pale_lady" else cloth,0.45)
	else:
		solid(ball,Vector3(0,31,0),Vector3(24 if bulky else 19,28,16),flesh if kind in ["brute","abomination","ghoul"] else cloth)
		solid(rod,Vector3(0,9,0),Vector3(22,8,18),LEATHER)
	for side in [-1,1]:
		bar(Vector3(side*19,45,0),Vector3(side*26,21,12),5,flesh)
		bead(Vector3(side*26,21,12),5,flesh)
	bead(Vector3(0,66,0),12,flesh)
	for side in [-1,1]: bead(Vector3(side*4,68,11),1.7,DARK)
	if kind in ["zombie","ghoul","abomination"]:
		for side in [-1,1]:
			bar(Vector3(side*26,21,12),Vector3(side*23,30,27),4,flesh)
			for i in 3: bar(Vector3(side*23+i*2,30,27),Vector3(side*23+i*2,31,35),0.9,BONE)
		if kind == "abomination":
			bead(Vector3(18,59,0),9,flesh)
			for i in 5: bar(Vector3(-10+i*5,27,16),Vector3(-7+i*5,34,16),0.7,DARK)
		return
	if kind == "bloodkin" or kind == "vlad":
		mantle(Color("6f2839"),0.8)
		for x in [-4,4]: bar(Vector3(x,62,11),Vector3(x,57,13),1.2,BONE)
	if kind in ["pale_lady","silas","elizabeth","lucas"]:
		bar(Vector3(26,2,12),Vector3(26,86,12),2,LEATHER)
		bead(Vector3(26,86,12),6,Color("80b6ab") if kind != "elizabeth" else Color("b5a2c3"))
		if kind == "silas": disc(Vector3(27,70,14),8,3,GOLD,0.5)
		if kind == "lucas":
			bar(Vector3(-7,40,17),Vector3(7,40,17),2,BONE)
			bar(Vector3(0,33,17),Vector3(0,47,17),2,BONE)
		return
	if kind in ["headhunter","skeleton_bow"]:
		cord([Vector3(25,6,18),Vector3(34,32,18),Vector3(25,64,18)],2,2,LEATHER)
		bar(Vector3(25,6,18),Vector3(25,64,18),0.5,BONE)
		bar(Vector3(-24,30,14),Vector3(33,30,23),1,IRON)
		return
	if kind == "whipper":
		cord([Vector3(26,24,12),Vector3(32,53,12),Vector3(20,68,17),Vector3(3,59,23),Vector3(7,45,25)],2,0.6,LEATHER)
		return
	if kind == "revenant":
		solid(ball,Vector3(0,65,0),Vector3(14,15,13),IRON,0.6)
		bar(Vector3(-9,65,12),Vector3(9,65,12),1.5,DARK)
		frame.origin += Vector3(-22,26,20)
		buckler()
		frame = Transform3D(Basis.IDENTITY,Vector3(0,11,0))
	if kind in ["raider","brute","executioner","butcher","hans","revenant","gor"]:
		for side in ([-1,1] if kind=="raider" else [1]):
			bar(Vector3(side*26,8,14),Vector3(side*26,60,14),2,LEATHER)
			solid(box,Vector3(side*22,54,14),Vector3(19,17,4),STEEL,0.6)
		if kind in ["hans","butcher"]: solid(box,Vector3(0,27,17),Vector3(27,32,2),Color("aaa28e"))
	else:
		var old := frame
		frame *= Transform3D(Basis.IDENTITY,Vector3(25,25,14))
		blade(32,STEEL,flesh)
		frame = old
