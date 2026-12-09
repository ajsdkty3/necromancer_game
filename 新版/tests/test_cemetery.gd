extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")
func _initialize():
	var c = Campaign.new()
	c.start_new(42)
	assert(Campaign.CEMETERY_STAGES.is_empty())
	for node in [3,6]:
		c.stage = node
		c.state = "camp"
		assert(c.launch() == null and c.state == "choice")
	c.stage = 9
	c.state = "camp"
	assert(c.launch() != null and c.state == "battle")
	print("Old cemetery nodes removed; nodes 3/6 rewards and 9 final battle passed")
	quit()
