extends SceneTree
const Rules = preload("res://scripts/Rules.gd")
var failures := 0
func check(ok: bool, message: String):
 if not ok:
  failures += 1
  push_error(message)
func setup():
 return Rules.new(42,true,1,{"width":8,"height":8,"obstacles":[],"units":[
  {"id":"guard","type":"revenant","team":"undead","position":[2,2]},
  {"id":"ally","type":"bound_zombie","team":"undead","position":[3,2]},
  {"id":"other","type":"bound_zombie","team":"undead","position":[2,3]},
  {"id":"enemy","type":"brute","team":"human","faction":"bandit","position":[2,1]},
  {"id":"diagonal","type":"brute","team":"human","faction":"bandit","position":[1,1]}
 ]})
func _initialize():
 var e = setup()
 var g: Dictionary = e.unit("guard")
 check(g.hp == 20 and g.ap == 6 and g.speed == 3 and e.unit_definition(g).damage == 5,"updated stats")
 check(not e.surrounded(g,e.unit("enemy")),"fixture is not surrounded")
 check(e.validate({"actor":"guard","kind":"CLEAVE","target":"enemy"}),"cleave is a normal attack")
 check(not e.validate({"actor":"guard","kind":"CLEAVE","target":"diagonal"}),"cleave excludes diagonals")
 e.execute({"actor":"guard","kind":"CLEAVE","target":"enemy"})
 check(g.ap == 2 and e.unit("enemy").hp == 20,"cleave costs four and deals twice base five")
 check(not e.validate({"actor":"guard","kind":"GUARD_ALLY","target":"enemy"}),"cannot guard enemy")
 check(not e.validate({"actor":"guard","kind":"GUARD_ALLY","target":"guard"}),"cannot guard self")
 e.execute({"actor":"guard","kind":"GUARD_ALLY","target":"ally"})
 check(g.ap == 1 and e.protector(e.unit("ally")).id == "guard","guard costs one and covers chosen ally")
 check(e.protector(e.unit("other")).is_empty(),"other adjacent ally is not covered")
 e.hit(e.unit("enemy"),e.unit("ally"),3,"test")
 check(g.hp == 15 and e.unit("ally").hp == 10,"damage transfers exactly once")
 e.hit(e.unit("ally"),e.unit("ally"),2,"wounds",true)
 check(g.hp == 15 and e.unit("ally").hp == 8,"independent wounds are not transferred")
 e.begin_phase("undead")
 check(e.protector(e.unit("ally")).is_empty(),"guard expires at own next turn")
 e = setup()
 e.execute({"actor":"guard","kind":"GUARD_ALLY","target":"ally"})
 var move := {"actor":"guard","kind":"MOVE","cell":[1,2]}
 check(e.validate(move),"guarding does not prevent walking")
 e.execute(move)
 check(e.unit("guard").ap == 4 and not e.unit("guard").protecting,"one step costs one AP and cancels guard")
 e.execute({"actor":"guard","kind":"MOVE","cell":[2,2]})
 check(e.protector(e.unit("ally")).is_empty(),"returning adjacent does not restore guard")
 e.hit(e.unit("enemy"),e.unit("ally"),5,"test")
 check(e.unit("guard").hp == 20 and e.unit("ally").hp == 5,"after movement damage stays on the former ward")
 e = setup()
 e.unit("guard").bruises = 1
 e.execute({"actor":"guard","kind":"CLEAVE","target":"enemy"})
 check(e.unit("enemy").hp == 22,"bruised cleave doubles reduced base damage")
 e = setup()
 check(not e.validate({"actor":"guard","kind":"SWEEP"}),"default six AP cannot pay eight for sweep")
 e.execute({"actor":"guard","kind":"SWEEP"})
 check(e.unit("guard").ap == 6 and e.unit("enemy").hp == 30,"unaffordable sweep does not change state")
 e.unit("guard").ap = 8
 e.execute({"actor":"guard","kind":"SWEEP"})
 check(e.unit("guard").ap == 0,"sweep costs eight")
 check(e.unit("enemy").hp == 25 and e.unit("diagonal").hp == 25,"sweep hits orthogonal and diagonal enemies")
 check(e.unit("ally").hp == 5 and e.unit("other").hp == 5,"sweep includes friendly fire")
 print("Revenant: %d failures" % failures)
 quit(1 if failures else 0)
