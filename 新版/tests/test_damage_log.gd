extends SceneTree
const Rules = preload("res://scripts/Rules.gd")

func _initialize():
	var e = Rules.new(42,true,0)
	assert(e.unit("hook_a").name == "钩镰兵" and e.unit("hook_b").name == "钩镰兵")
	var second = Rules.new(42,true,2,JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/legacy_bandits.json")))
	assert(second.unit("ambusher_0").name == "伏击者" and second.unit("ambusher_1").name == "伏击者")
	e.unit("guard").position = [4,4]
	e.unit("hook_a").position = [5,4]
	e.unit("hook_b").position = [5,5]
	e.unit("shield").position = [12,8]
	e.hit(e.unit("hook_a"), e.unit("guard"), 3, "架镰")
	var event: Dictionary = e.events.filter(func(x): return x.kind == "damage")[-1]
	assert(event.message.contains("基础伤害3×1＋众志成城1（相邻王国军友军1名）＝4点伤害"))
	assert(event.message.contains("HP 20→16"))
	assert(event.message.contains("钩镰兵(5,4) → 亡骸禁卫(4,4)"))
	assert(event.base_damage == 3 and event.trait_bonus == 1 and event.amount == 4)
	e.unit("hook_b").position = [13,8]
	e.hit(e.unit("hook_a"), e.unit("guard"), 3, "架镰")
	event = e.events.filter(func(x): return x.kind == "damage")[-1]
	assert(event.message.contains("众志成城0（相邻王国军友军0名）＝3点伤害"))
	e.unit("shield").position = [5,5]
	e.unit("shield").protecting = true
	e.hit(e.unit("guard"), e.unit("hook_a"), 20, "竖劈",false,0,2)
	event = e.events.filter(func(x): return x.kind == "damage")[-1]
	assert(event.message.contains("动作基础伤害20＝20点伤害"))
	assert(event.message.contains("护卫替钩镰兵(5,4)承伤") and event.message.contains("HP 30→10"))
	assert(event.message.contains("盾兵(5,5)"))
	assert(event.target == "shield" and event.original_target == "hook_a")
	assert(event.amount == 20 and event.hp_loss == 20 and e.unit("hook_a").hp == 20)
	print("Damage logs: base, multiplier, trait, transfer and capped HP loss passed")
	quit()
