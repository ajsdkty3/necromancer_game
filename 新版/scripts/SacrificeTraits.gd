extends RefCounted
## Permanent, individually replaceable passive slots. Stored as source archetype ids.
const EFFECTS = {
	"ghost_head":{"name":"幽灵头","death_blast":2,"text":"死亡时对自身八邻格所有非亡灵单位造成2点伤害"},
	"soul_particle":{"name":"游魂粒子","morale":1,"text":"造成伤害时额外造成1点士气伤害"},
	"blood_fang":{"name":"血裔牙","wounds":1,"text":"造成攻击伤害时额外施加1层创伤"},
	"ghoul_stomach":{"name":"食尸鬼之胃","corpse_heal":1,"text":"对尸体造成伤害时回复1生命"},
	"wooden_shield":{"name":"骷髅木盾","ranged_reduction":1,"text":"受到的远程伤害减1（最低为0）"},
	"gor":{"ap":2,"text":"最大AP+2"},
	"bloodkin":{"hp":1,"text":"最大生命值+1"},
	"skeleton":{"hp":1,"text":"最大生命值+1"},
	"maggot":{"hp":1,"text":"最大生命值+1"},
	"wraith":{"morale":1,"text":"攻击造成伤害时额外造成1点士气伤害"},
	"skull":{"death_blast":2,"text":"死亡时对八邻格非亡灵单位造成2点伤害"},
	"abomination":{"extra_corpse":1,"text":"死亡后在八邻空格额外产生1具尸体"},
	"rotfly":{"regen":1,"text":"所属阵营回合开始恢复1生命"},
	"flydemon":{"regen":2,"text":"所属阵营回合开始恢复2生命"},
	"ghoul":{"corpse_heal":1,"text":"对尸体造成攻击伤害时，恢复1点生命，不超过上限"},
	"zombie":{"hp":1,"text":"最大生命值+1"},
	"scavenger":{"hp":1,"text":"最大生命值+1"},
	"vagrant":{"bruise":true,"text":"造成攻击伤害时施加挫伤"},
	"raider":{"surround":1,"text":"触发围杀时额外伤害+1"},
	"whipper":{"surround":1,"text":"触发围杀时额外伤害+1"},
	"butcher":{"wounds":2,"text":"造成攻击伤害时施加2层创伤"},
	"dog":{"wounds":1,"text":"造成攻击伤害时施加1层创伤"},
	"brute":{"push":true,"text":"触发围杀时击退"},
	"executioner":{"low_hp":1,"text":"攻击生命低于50%（向下取整）的目标，伤害+1"},
	"headhunter":{"wounded":1,"text":"攻击已有创伤的目标，伤害+1"}
}

static func source(kind: String) -> String:
	var archetype := kind.trim_prefix("hollow_").trim_prefix("bound_")
	return "skeleton" if archetype in ["skeleton_bow","skeleton_spear","skeleton_sword","skeleton_hammer","skeleton_chain"] else archetype

static func capacity(member: Dictionary) -> int:
	return 2 if str(member.type).begins_with("hollow_") else 3

static func hp_bonus(slots: Array) -> int:
	var total := 0
	for key in slots: total += int(EFFECTS.get(key,{}).get("hp",0))
	return total

static func low_hp(target: Dictionary) -> bool:
	return int(target.hp) < floori(float(target.max_hp)/2.0)

static func ap_bonus(slots: Array) -> int:
	var total := 0
	for key in slots: total += int(EFFECTS.get(key,{}).get("ap",0))
	return total
