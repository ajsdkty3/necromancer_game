extends RefCounted
## Permanent, individually replaceable passive slots. Stored as source archetype ids.
const EFFECTS = {
	"ghoul":{"corpse_heal":1,"text":"对尸体造成攻击伤害时，按实际伤害恢复等量生命，不超过上限"},
	"zombie":{"hp":1,"text":"最大生命值+1"},
	"scavenger":{"hp":1,"text":"最大生命值+1"},
	"vagrant":{"bruise":true,"text":"造成攻击伤害时施加挫伤"},
	"raider":{"surround":1,"text":"触发围杀时额外伤害+1"},
	"ambusher":{"surround":1,"text":"触发围杀时额外伤害+1"},
	"butcher":{"wounds":2,"text":"造成攻击伤害时施加2层创伤"},
	"dog":{"wounds":1,"text":"造成攻击伤害时施加1层创伤"},
	"brute":{"surround":1,"push":true,"text":"触发围杀时击退，额外伤害+1"},
	"executioner":{"low_hp":1,"text":"攻击生命低于50%（向下取整）的目标，伤害+1"},
	"headhunter":{"wounded":1,"text":"攻击已有创伤的目标，伤害+1"}
}

static func source(kind: String) -> String:
	return kind.trim_prefix("hollow_").trim_prefix("bound_")

static func capacity(member: Dictionary) -> int:
	return 2 if str(member.type).begins_with("hollow_") else 3

static func hp_bonus(slots: Array) -> int:
	var total := 0
	for key in slots: total += int(EFFECTS.get(key,{}).get("hp",0))
	return total

static func low_hp(target: Dictionary) -> bool:
	return int(target.hp) < floori(float(target.max_hp)/2.0)
