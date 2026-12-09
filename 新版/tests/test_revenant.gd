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
 check(g.ap == 1 and e.unit("enemy").hp == 5,"cleave costs five and deals twice base five")
 check(not e.validate({"actor":"guard","kind":"GUARD_ALLY","target":"enemy"}),"cannot guard enemy")
 check(not e.validate({"actor":"guard","kind":"GUARD_ALLY","target":"guard"}),"cannot guard self")
 e.execute({"actor":"guard","kind":"GUARD_ALLY","target":"ally"})
 check(g.ap == 0 and e.protector(e.unit("ally")).id == "guard","guard costs one and covers chosen ally")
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
 check(not e.validate(move),"guarding prevents voluntary walking")
 e.force_move(e.unit("guard"),Vector2i(1,2),"forced movement")
 check(e.unit("guard").ap == 5 and not e.unit("guard").protecting,"forced movement cancels guard")
 e = setup()
 e.unit("guard").bruises = 1
 e.execute({"actor":"guard","kind":"CLEAVE","target":"enemy"})
 check(e.unit("enemy").hp == 7,"bruised cleave doubles reduced base damage")
 e = setup()
 check(not e.validate({"actor":"guard","kind":"SWEEP"}),"default six AP cannot pay eight for sweep")
 e.execute({"actor":"guard","kind":"SWEEP"})
 check(e.unit("guard").ap == 6 and e.unit("enemy").hp == 15,"unaffordable sweep does not change state")
 e.unit("guard").ap = 8
 e.execute({"actor":"guard","kind":"SWEEP"})
 check(e.unit("guard").ap == 0,"sweep costs eight")
 check(e.unit("enemy").hp == 10 and e.unit("diagonal").hp == 10,"sweep hits orthogonal and diagonal enemies")
 check(e.unit("ally").hp == 5 and e.unit("other").hp == 5,"sweep includes friendly fire")
 print("Revenant: %d failures" % failures)
 quit(1 if failures else 0)
