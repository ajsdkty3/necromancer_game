extends RefCounted
static func start(c, seed_value := 42):
	c.start_new(seed_value)
	c.choose_followers(0)
	for i in 3: c.roster[i+1].id = "zombie_%d" % i
	c.stage = 4
	c.state = "camp"
	c.encounters[4] = {"enemies":{"scavenger":2},"reward":{}}
	c.encounters[4].reward = {}
	return c.launch()

static func next_battle(c):
	c.stage = 4
	c.state = "camp"
	c.encounters[4] = c.pool_for(4)[0].duplicate(true)
	c.encounters[4].reward = {}
	return c.launch()
