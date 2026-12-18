extends SceneTree
const Campaign = preload("res://scripts/Campaign.gd")
func _initialize(): call_deferred("run")
func run():
	for sample in 162:
		var c := Campaign.new(2)
		c.start_new(42)
		assert(c.last_stage == 10 and c.roster.size() == 1)
		var code := sample
		var battles := 0
		var choices := 0
		while c.state != "complete":
			assert(c.relics.is_empty())
			if c.state == "choice":
				var offer_count := 2 if c.stage == 1 else 3
				assert(c.node().offers.size() == offer_count)
				var before := c.roster.size()
				assert(c.choose_followers(code % offer_count))
				assert(c.roster.size() == before+2)
				code = floori(float(code)/offer_count)
				choices += 1
				c.advance()
			else:
				assert(c.state == "battle" and c.stage % 2 == 0)
				battles += 1
				var friendlies: Array = c.battle.units.filter(func(u): return u.team == "undead")
				assert(friendlies.filter(func(u): return u.autonomous).size() <= 9)
				assert(friendlies.filter(func(u): return not u.autonomous).size() <= 3)
				assert(c.battle.width == 20 and c.battle.height == 15)
				var cells := {}
				for unit in c.battle.units:
					assert(not cells.has(str(unit.position)))
					cells[str(unit.position)] = true
					if unit.team != "human": continue
					var ranged: bool = int(c.definitions[unit.type].get("ranged_range",0)) > 0
					assert(unit.position[0] >= (16 if ranged else 13) and unit.position[0] <= (18 if ranged else 15))
				assert(c.scattered_bandit_deployment(c.current_encounter().enemies,c.battle.height,int(c.battle_seeds[c.stage])) == c.scattered_bandit_deployment(c.current_encounter().enemies,c.battle.height,int(c.battle_seeds[c.stage])))
				var enemy_types: Array = c.battle.setup.units.filter(func(u): return u.team == "human").map(func(u): return u.type)
				for u in c.battle.units.duplicate():
					if u.alive and u.team == "human": c.battle.die(u)
				var before := c.roster.size()
				assert(c.resolve(c.battle) and c.roster.size() == before+2)
				var count := 0
				for kind in c.last_reward:
					for i in int(c.last_reward[kind]):
						assert(kind in enemy_types)
						enemy_types.erase(kind)
						count += 1
				assert(count == 2)
				assert(c.confirm_rewards())
				if c.stage < c.last_stage: c.advance()
		assert(battles == 5 and choices == 5 and c.roster.size() == 21)
	print("Route two: all 162 choice paths, 5 battles, random participating-enemy rewards and deployment caps passed")
	quit()
