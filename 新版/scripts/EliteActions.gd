extends RefCounted
## 亲信动作：纯规则，无场景依赖。
const KINDS = ["BLOOD_KISS","BLOOD_FEAST","SHATTER","FEAR_FEED","APPETIZER","PREPARE","CARVE_THREE","HEAL","CORPSE_AID","SOOTHE","AWAKEN","FERRY","MIGRATE","GUARD_ALLY"]
const ATTACKS = ["BLOOD_KISS","BLOOD_FEAST","SHATTER","FEAR_FEED","PREPARE","CARVE_THREE"]
const DESCRIPTIONS = {
	"CLEAVE":"十字一格单体，基础伤害×1",
	"GUARD_ALLY":"选择十字相邻一格，替该格友军承受攻击一回合；自身位置改变立即解除",
	"SWEEP":"周围八格各造成基础伤害×1，含友伤，无围杀加成",
	"BLOOD_KISS":"十字一格单体，基础伤害×1；额外士气伤害等于命中前的创伤层数",
	"BLOOD_FEAST":"十字一格单体，按命中前创伤层数造成伤害并恢复等量生命；不消耗创伤",
	"SHATTER":"十字一格单体，基础伤害×1；目标已崩溃或本次命中将令其崩溃时改为基础伤害×2",
	"FEAR_FEED":"十字一格单体，基础伤害×1；回复目标命中前已损失士气数值的生命",
	"APPETIZER":"永久牺牲十字相邻一名友方仆从，获得其当前基础伤害。成长仅限本场",
	"PREPARE":"十字一格单体，基础伤害×1；击杀存活单位后获得其当前基础伤害，仅限本场",
	"CARVE_THREE":"十字一格单体，连续3次基础伤害×1",
	"HEAL":"自身周围4格内一名友军（可选自身），恢复基础伤害×1生命",
	"CORPSE_AID":"自身周围4格内选择尸体并摧毁；尸体周围1格所有友军按尸体当前生命值回血",
	"SOOTHE":"自身周围3格内选一格，为该格及八邻格尸体恢复基础伤害×1生命，不超过上限",
	"AWAKEN":"自身周围3格内摧毁尸体，原地唤醒临时僵尸；当前生命等于尸体当前生命，上限15，战后消失",
	"FERRY":"先选自身周围6格友军，再选范围内空格瞬移；为其恢复基础伤害×1生命",
	"MIGRATE":"点击自身前方或后方一格选择方向；所有仆从瞬移3格，前方从右往左、后方从左往右逐个判定占位。受阻不移动，所有仆从固定回复1生命"
}
static func handles(kind: String) -> bool: return kind in KINDS
static func distance(a: Vector2i,b: Vector2i) -> int: return maxi(absi(a.x-b.x),absi(a.y-b.y))
static func in_range(e,u: Dictionary,p: Vector2i,kind: String) -> bool:
	var origin: Vector2i = e.cell(u.position)
	if not e.inside(p): return false
	if kind == "MIGRATE": return p == origin+Vector2i.RIGHT or p == origin+Vector2i.LEFT
	var radius: int = {"HEAL":4,"CORPSE_AID":4,"SOOTHE":3,"AWAKEN":3,"FERRY":6}.get(kind,0)
	return distance(origin,p) <= radius if radius > 0 else e.adjacent4(origin,p)
static func action_data(e,u: Dictionary,kind: String) -> Dictionary:
	var d: Dictionary = e.unit_definition(u)
	return {"name":d.normal_name,"cost":d.normal_cost} if kind == d.normal else d.get("extra_actions",{}).get(kind,{})
static func actions(e,u: Dictionary) -> Array:
	var result: Array = []
	var d: Dictionary = e.unit_definition(u)
	var kinds: Array = [d.normal]+d.get("extra_actions",{}).keys()
	for kind in kinds:
		if not handles(kind): continue
		var spec: Dictionary = action_data(e,u,kind)
		if e.resource(u) < int(spec.cost) or (u.disarmed and kind in ATTACKS): continue
		if kind in ["GUARD_ALLY","SOOTHE","MIGRATE"]:
			for y in e.height:
				for x in e.width:
					var p := Vector2i(x,y)
					if in_range(e,u,p,kind): result.append({"actor":u.id,"kind":kind,"cell":[x,y]})
			continue
		for target in e.units:
			if not target.alive or not in_range(e,u,e.cell(target.position),kind): continue
			if kind in ["CORPSE_AID","AWAKEN"]:
				if not target.corpse: continue
			elif kind in ["HEAL","FERRY","APPETIZER"]:
				if target.corpse or target.team != u.team: continue
				if kind == "APPETIZER" and (target.id == u.id or not e.is_hollow(target)): continue
			elif target.corpse or target.team == u.team: continue
			if kind == "FERRY":
				for y in range(maxi(0,e.cell(u.position).y-6),mini(e.height,e.cell(u.position).y+7)):
					for x in range(maxi(0,e.cell(u.position).x-6),mini(e.width,e.cell(u.position).x+7)):
						if not e.blocked(Vector2i(x,y)): result.append({"actor":u.id,"kind":kind,"target":target.id,"cell":[x,y]})
			else: result.append({"actor":u.id,"kind":kind,"target":target.id})
	return result
static func base(e,u: Dictionary) -> int: return maxi(0,int(e.unit_definition(u).damage)-int(u.get("bruises",0)))
static func grow(e,u: Dictionary,amount: int):
	if not u.alive: return
	u.battle_damage_bonus = int(u.get("battle_damage_bonus",0))+amount
	e.emit("status","%s 本场基础伤害+%d" % [e.log_unit(u),amount],{"target":u.id})
static func execute(e,u: Dictionary,a: Dictionary):
	var spec: Dictionary = action_data(e,u,a.kind)
	e.spend(u,int(spec.cost))
	var power: int = base(e,u)
	var target: Dictionary = e.unit(a.get("target",""))
	if a.kind in ATTACKS:
		var wounds: int = int(target.wounds)
		var lost_morale: int = maxi(0,int(target.get("max_morale",0))-int(target.get("morale",0)))
		var harvested: int = base(e,target) if not target.corpse else 0
		var was_living: bool = not target.corpse
		var count: int = 3 if a.kind == "CARVE_THREE" else 1
		for i in count:
			if not target.alive or e.winner != "": break
			var multiplier := 1
			if a.kind == "SHATTER":
				# Preview through the same resolver, including protection and sacrifice morale effects.
				var predicted: bool = target.get("morale_collapsed",false)
				if target.has("morale") and not predicted:
					var saved_units: Array = e.units
					var saved_winner: String = e.winner
					var saved_losses: Dictionary = e.morale_half_loss_applied
					var saved_sim: bool = e.simulation
					e.units = e.units.duplicate(true)
					e.morale_half_loss_applied = e.morale_half_loss_applied.duplicate(true)
					e.simulation = true
					e.hit(e.unit(u.id),e.unit(target.id),int(e.unit_definition(u).damage),spec.name)
					predicted = e.unit(target.id).get("morale_collapsed",false)
					e.units = saved_units
					e.winner = saved_winner
					e.morale_half_loss_applied = saved_losses
					e.simulation = saved_sim
				if predicted: multiplier = 2
			e.emit("attack","%s 使用%s" % [e.log_unit(u),spec.name],{"actor":u.id,"targets":[target.id]})
			if a.kind == "BLOOD_FEAST":
				e.hit(u,target,wounds,spec.name,false,0,1,false,false,true)
			else: e.hit(u,target,int(e.unit_definition(u).damage)*multiplier,spec.name,false,0,multiplier)
		if a.kind == "BLOOD_KISS" and target.alive and not target.corpse: e.lose_morale(target,wounds)
		if a.kind == "BLOOD_FEAST": e.heal_unit(u,wounds)
		if a.kind == "FEAR_FEED": e.heal_unit(u,lost_morale)
		if a.kind == "PREPARE" and was_living and not target.alive: grow(e,u,harvested)
		return
	match a.kind:
		"GUARD_ALLY":
			u.protecting = true
			u.protect_cell = a.cell.duplicate()
			u.erase("protect_target")
			e.emit("stance","%s 护主：守护(%d,%d)，自身位移即解除" % [e.log_unit(u),a.cell[0],a.cell[1]],{"actor":u.id})
		"APPETIZER":
			var gain: int = base(e,target)
			e.die(target)
			grow(e,u,gain)
		"HEAL": e.heal_unit(target,power)
		"CORPSE_AID":
			var hp: int = target.hp
			var origin: Vector2i = e.cell(target.position)
			e.die(target)
			for ally in e.units:
				if ally.team == u.team and distance(e.cell(ally.position),origin) <= 1: e.heal_unit(ally,hp)
		"SOOTHE":
			for corpse in e.units:
				if corpse.alive and corpse.corpse and distance(e.cell(corpse.position),e.cell(a.cell)) <= 1:
					var healed: int = mini(power,int(corpse.max_hp)-int(corpse.hp))
					corpse.hp += healed
					e.emit("heal","尸体恢复%d生命" % healed,{"target":corpse.id,"amount":healed})
		"AWAKEN":
			var hp: int = mini(15,int(target.hp))
			var id: String = "awaken_"+str(e.units.size())
			var current: int = e.undead_order.find(e.active_undead())
			e.summon_zombie_from_corpse(target,id,"唤醒",e.undead_order.slice(0,current+1),hp)
			e.undead_index = maxi(0,current)
		"FERRY":
			e.force_move(target,e.cell(a.cell),"渡魂瞬移")
			e.heal_unit(target,power)
		"MIGRATE":
			var direction: int = 1 if a.cell[0] > u.position[0] else -1
			var followers: Array = e.units.filter(func(t): return t.alive and not t.corpse and t.team == u.team and e.is_hollow(t))
			followers.sort_custom(func(first,second):
				if first.position[0] != second.position[0]: return first.position[0] > second.position[0] if direction == 1 else first.position[0] < second.position[0]
				return first.position[1] < second.position[1])
			for ally in followers:
				var destination: Vector2i = e.cell(ally.position)+Vector2i(direction*3,0)
				if not e.blocked(destination): e.force_move(ally,destination,"迁徙瞬移")
				e.heal_unit(ally,1)
