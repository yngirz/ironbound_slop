extends SceneTree
# Isolated combat, copy lifecycle and save checks.
const Game=preload("res://scripts/combat.gd")
const Save=preload("res://scripts/save_store.gd")
var failures=0
func check(ok,msg):
 if not ok:
  push_error(msg)
  failures+=1
func _initialize():
 var g=Game.new()
 g.s.meta.slots=22
 g.s.heroUnlocked.fill(true)
 g.s.partySlots=[19,20,21]
 g.restore_party()
 g.spawn_enemy()
 var t=g.expansion.trio
 var m=g.s.enemies[0]
 m.hp=900000
 m.max=m.hp
 var hp=g.s.maidHP
 var d=g.stats(20).damage
 t.cast(g,21,0,10)
 check(is_equal_approx(t.curse-g.s.time,12.0),"twelve second curse")
 check(is_equal_approx(g.s.maidHP,hp*.82) and is_equal_approx(g.stats(20).damage,d*.70),"curse")
 var left=g.s.maidHP
 g.credit_heal(20,10,hp,20)
 check(is_equal_approx(g.s.maidHP,left+5),"healing")
 t.curse=0
 t.cast(g,19,0,10)
 left=g.s.maidHP
 var a=g.s.martyrHP
 g.apply_health_hit(20,100,100,false,false,m,false)
 check(is_equal_approx(g.s.maidHP,left-30) and is_equal_approx(g.s.martyrHP,a-42),"redirect")
 t.bond=0
 g.apply_health_hit(19,10000,10000,false,false,m,false)
 check(g.s.martyrHP==1 and t.stand>0,"last stand")
 g.hit_target(m,1300,true,false,21,0)
 t.tick(g)
 check(g.s.martyrHP>1 and t.stand==0,"rescue")
 g.apply_health_hit(19,10000,10000,false,false,m,false)
 check(g.s.martyrHP==0 and t.copy==19,"death")
 g.s.time+=4.2
 t.tick(g)
 check(t.is_copy(19) and is_equal_approx(g.stats(19).health,256.),"replica")
 check(Save.new().persistent_state(g).martyrHP==0,"save copy")
 g.s.cycle=12
 check(g.can_cast(57) and not g.can_cast(58),"replica skills")
 var restored=Game.new()
 check(Save.new().install(restored,g.s.duplicate(true)) and restored.available(21),"roundtrip")
 g.spawn_enemy()
 check(t.copy<0 and g.stats(19).health==640 and g.s.martyrHP==640,"next wave")
 var route=Game.new()
 route.s.gold=1000000000
 for tier in range(7):
  if tier>=4:
   check(route.legacy_price("travel",tier)>=0,"speed branch open")
  while route.buy_legacy("travel",tier):pass
  if tier>=4:check(route.legacy_rank("travel",tier)==10,"ten speed ranks")
 check(is_equal_approx(route.movement_multiplier(),2.16),"speed cap")
 check(Save.new().install(restored,route.s.duplicate(true)) and is_equal_approx(restored.movement_multiplier(),2.16),"speed roundtrip")
 print("Failures ",failures)
 quit(failures)
