extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
const Hollow = preload("res://scripts/HollowPolicy.gd")
var failures := 0
func check(value: bool, message: String):
 if not value:
  failures += 1
  push_error(message)
func setup(kind: String, destination: Array, wall := false):
 var e = Rules.new(42,true,1,{"width":6,"height":5,"obstacles":[[2,0],[2,1],[2,3],[2,4]] if wall else [],"units":[
  {"id":"lady","type":"pale_lady","team":"undead","position":[0,0]},
  {"id":"zombie","type":"hollow_zombie","team":"undead","position":[1,2],"autonomous":true},
  {"id":"body","type":"scavenger","team":"human","position":[2,2]},
  {"id":"enemy","type":"scavenger","team":"human","position":[5,3]}
 ]})
 e.die(e.unit("body"))
 e.execute({"actor":"lady","kind":kind,"cell":destination})
 e.execute({"actor":"lady","kind":"END_UNDEAD"})
 return e
func _initialize():
 for kind in ["ORDER_ATTACK","ORDER_DEFEND"]:
  var e = setup(kind,[4,2])
  e.unit("zombie").ap = 1
  var action := Hollow.choose_action(e)
  check(action.kind == "MOVE" and action.cell != [2,2] and e.validate(action),"detour around corpse even when route exceeds AP")
  e = setup(kind,[4,2],true)
  action = Hollow.choose_action(e)
  check(action == {"actor":"zombie","kind":"SCRATCH","target":"body_corpse"},"clear corpse only when wall blocks every route")
 var direct = setup("ORDER_ATTACK",[2,2])
 check(Hollow.choose_action(direct) == {"actor":"zombie","kind":"SCRATCH","target":"body_corpse"},"explicit attack order targets corpse despite open detour")
 var defend = setup("ORDER_DEFEND",[2,2])
 check(Hollow.choose_action(defend).kind == "END_AUTO","defending a corpse position does not authorize attacking it")
 var e = setup("ORDER_ATTACK",[4,2])
 e.unit("enemy").position = [1,3]
 check(Hollow.choose_action(e).get("target","") == "enemy","living enemy takes precedence over unrelated corpse")
 print("Hollow corpse orders: %d failures" % failures)
 quit(1 if failures else 0)
