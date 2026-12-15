extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Campaign = preload("res://scripts/Campaign.gd")
func _initialize():
	var e = Rules.new(42,true,1,{"name":"names","width":12,"height":8,"obstacles":[],"units":[
		{"id":"lady","type":"pale_lady","team":"undead","position":[1,1]},
		{"id":"servant","type":"hollow_vagrant","team":"undead","autonomous":true,"position":[2,1]},
		{"id":"human","type":"vagrant","team":"human","faction":"bandit","position":[9,1]},
		{"id":"scavenger","type":"hollow_scavenger","team":"undead","autonomous":true,"position":[2,2]}]} )
	assert(e.unit("human").name == "骨瘦如柴的肉体")
	assert(e.unit("servant").name == "复生流民")
	assert(e.unit("scavenger").name == "复生拾荒者")
	assert(Rules.follower_prefix(e.unit("servant")) == "仆从")
	assert(Rules.follower_prefix(e.unit("lady")) == "亲信")
	assert(e.unit("human").max_hp == 5 and e.unit("human").max_ap == 6)
	assert(Rules.log_unit(e.unit("human")) == "骨瘦如柴的肉体(9,1)")
	var c = Campaign.new(1)
	assert(c.definitions.hollow_vagrant.name == "复生流民")
	assert(c.definitions.hollow_scavenger.name == "复生拾荒者")
	assert(c.bundle_label({"raider":1,"scavenger":2,"zombie":1}) == "1复生强盗、2复生拾荒者、1僵尸")
	print("Names: human bodies, resurrected followers, ranks and unchanged stats passed")
	quit()
