extends SceneTree
const Board = preload("res://preview/gallows/HeathBoard.gd")
func _initialize():
	var board = Board.new()
	for id in ["a","b"]:
		var piece := Node3D.new()
		board.add_child(piece)
		board.pieces[id] = piece
	board.pieces.b.position = Vector3(1,0,0)
	var a := {"id":"a","alive":true,"corpse":false,"entangled_targets":["b"]}
	var b := {"id":"b","alive":true,"corpse":false,"entangled_targets":[]}
	board.sync_entanglement_chains([a,b])
	assert(board.entanglement_chains.size() == 1)
	var chain = board.entanglement_chains.values()[0]
	assert(chain.multimesh.instance_count == 50)
	assert(chain.previous_a == Vector3.ZERO and chain.previous_b == Vector3(1,0,0))
	board.sync_entanglement_chains([a,b])
	assert(board.entanglement_chains.values()[0] == chain)
	b.entangled_targets = ["a"]
	board.sync_entanglement_chains([a,b])
	assert(board.entanglement_chains.size() == 1)
	board.pieces.b.position += Vector3(0,0,0.1)
	board.sync_entanglement_chains([a,b])
	assert(chain.previous_b == board.pieces.b.position)
	a.entangled_targets = []
	b.entangled_targets = []
	board.sync_entanglement_chains([a,b])
	assert(board.entanglement_chains.is_empty())
	a.entangled_targets = ["b"]
	board.sync_entanglement_chains([a,b])
	assert(board.entanglement_chains.size() == 1)
	b.alive = false
	board.sync_entanglement_chains([a,b])
	assert(board.entanglement_chains.is_empty())
	board.sun.free()
	board.camera.free()
	board.lens.free()
	board.free()
	print("PASS entanglement chain: waist links, reuse, deduplication, motion, release and death")
	quit()
