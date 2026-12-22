extends SceneTree
const Board = preload("res://preview/gallows/HeathBoard.gd")
const Rules = preload("res://scripts/Rules.gd")
func _initialize():
	var e = Rules.new(7,true,1,{"name":"bones","width":14,"height":10,"obstacles":[],"units":[
		{"id":"mage","type":"pale_lady","team":"undead","position":[1,2]},
		{"id":"ally","type":"hollow_zombie","team":"undead","position":[3,2]},
		{"id":"enemy","type":"scavenger","team":"human","position":[9,2]}]})
	var board = Board.new(14,10)
	board.sync_bone_piles(e.units)
	assert(board.bone_piles.is_empty())
	e.die(e.unit("ally"))
	assert(e.occupant(Vector2i(3,2)).is_empty())
	assert(not e.units.any(func(u): return u.corpse))
	board.sync_bone_piles(e.units)
	assert(board.bone_piles.size() == 1)
	var pile = board.bone_piles.values()[0]
	assert(pile.mesh.material.albedo_texture != null)
	board.sync_bone_piles(e.units)
	assert(board.bone_piles.values()[0] == pile)
	var copy: Dictionary = e.unit("ally").duplicate(true)
	copy.id = "another"
	board.sync_bone_piles(e.units+[copy])
	assert(board.bone_piles.size() == 1)
	board.sync_bone_piles([])
	assert(board.bone_piles.is_empty())
	board.sun.free()
	board.camera.free()
	board.lens.free()
	board.free()
	print("PASS bone piles: death only, ground texture, no occupancy/corpse, cached and deduplicated, cleared")
	quit()
