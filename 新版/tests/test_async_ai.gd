extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Battle = preload("res://scripts/Battle.gd")
func _initialize(): call_deferred("run")
func run():
	var scene = Battle.new()
	root.add_child(scene)
	scene.set_process(false)
	var e = Rules.new(42,true,2)
	e.phase = "human"
	e.human_index = e.human_order.find("butcher_0")
	scene.install_battle(e)
	var before := JSON.stringify(e.observation())
	scene.advance_ai(false)
	assert(scene.ai_thread != null,"planning dispatched to worker")
	var frames := 0
	var deadline := Time.get_ticks_msec()+15000
	while scene.ai_thread != null and Time.get_ticks_msec() < deadline:
		await process_frame
		frames += 1
		scene.collect_ai()
	assert(scene.ai_thread == null and frames > 0,"main loop keeps running during planning")
	assert(JSON.stringify(e.observation()) == before,"worker never mutates live battle")
	assert(not scene.ai_steps.is_empty() and e.validate(scene.ai_steps[0].action))
	assert(scene.ai_steps.all(func(step): return step.action.actor == "butcher_0"))
	# A completed old plan must not be applied to a newly installed battle.
	scene.ai_steps.clear()
	scene.advance_ai(false)
	var replacement = Rules.new(42,true,1)
	scene.install_battle(replacement)
	while scene.ai_thread != null and Time.get_ticks_msec() < deadline:
		await process_frame
		scene.collect_ai()
	assert(scene.ai_thread == null and scene.ai_steps.is_empty())
	assert(scene.engine == replacement and replacement.history.is_empty())
	print("Async AI: frame progress, isolated snapshot, current-unit plan and stale-result rejection passed; frames=",frames)
	scene.queue_free()
	await process_frame
	quit()
