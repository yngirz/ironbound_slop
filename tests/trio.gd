extends SceneTree
# Isolated combat, copy lifecycle and save checks.
const Game=preload("res://scripts/combat.gd")
const Save=preload("res://scripts/save_store.gd")
var failures=0
func check(ok,msg):
 if not ok:
  push_error(msg)
  failures+=1
func attack_count(boost):
 var g=Game.new()
 g.s.meta.slots=22
 g.s.heroUnlocked.fill(true)
 g.s.partySlots=[19,20,21]
 g.restore_party()
 g.spawn_enemy()
 if boost:g.expansion.trio.curse=g.s.time+121
 for i in 1200:
  g.s.time+=g.STEP
  g.tick_new_hero_effects(g.STEP)
  g.new_hero_attack(21,g.stats(21),g.STEP)
 return g.action_serial
func check_trio_talents():
 var g=Game.new()
 g.s.meta.slots=22
 g.s.heroUnlocked.fill(true)
 g.s.partySlots=[19,20,21]
 for h in g.s.partySlots:
  var base=g.stats(h)
  var talents=g.s[g.TALENT_KEYS[h]]
  for n in [1,5]:
   for i in 3:talents[i]=n
   var stats=g.stats(h)
   check(is_equal_approx(stats.damage,base.damage*(1+.07*n)),"Attack talent %d rank %d" % [h,n])
   check(is_equal_approx(stats.health,base.health*(1+.06*n)),"Health talent %d rank %d" % [h,n])
   check(is_equal_approx(stats.crit,base.crit+.02*n),"Crit talent %d rank %d" % [h,n])
  talents.fill(0)
 for n in [0,1,5]:
  var sim=Game.training_copy(g.s,1)
  sim.s[sim.TALENT_KEYS[21]][7]=n
  sim.expansion.trio.coins=6
  sim.expansion.cast(sim,21,2)
  sim.s.time+=1
  sim.expansion.tick(sim,1)
  var power=sim.stats(21).damage*(1+.12*n)
  sim.s.time+=1.1
  sim.expansion.tick(sim,1.1)
  check(is_equal_approx(sim.meter.totals[0],6*1.5*power),"Crown blades rank %d" % n)
  sim.s.time+=.5
  sim.expansion.tick(sim,.5)
  check(is_equal_approx(sim.meter.totals[0],(6*1.5+5)*power),"Crown impact rank %d" % n)

func _initialize():
 check_trio_talents()
 var normal=attack_count(false)
 var fast=attack_count(true)
 print("Auto attacks ",normal," -> ",fast)
 check(normal>0 and absf(float(fast)/normal-1.4)<.04,"measured chain haste")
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
 var d=g.stats(20).damage+g.stats(19).damage+g.stats(21).damage
 var speed=g.stats(21).speed
 var crit=g.stats(21).crit
 t.cast(g,21,0,10)
 check(is_equal_approx(t.curse-g.s.time,12.0),"twelve second curse")
 check(is_equal_approx(g.s.maidHP,hp*.82) and is_equal_approx(g.stats(21).damage,d) and is_equal_approx(g.stats(21).crit,crit+.20),"curse")
 check(is_equal_approx(g.stats(21).speed,speed*1.4),"chain haste")
 var left=g.s.maidHP
 g.credit_heal(20,10,hp,20)
 check(is_equal_approx(g.s.maidHP,left+5),"healing")
 t.curse=0
 check(is_equal_approx(g.stats(21).speed,speed),"chain haste ends")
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
 for h in range(21):
  var b=Game.new()
  b.s.starterPending=false
  b.s.meta.slots=22
  b.s.heroUnlocked.fill(true)
  b.s.partySlots=[h,21,-1]
  b.restore_party()
  b.spawn_enemy()
  b.s.cycle=12
  b.s.enemy.attackIn=99
  b.s.enemy.x=124
  b.s.enemy.hp=1000000
  b.s.enemy.max=1000000
  var tr=b.expansion.trio
  tr.cast(b,21,0,10)
  var start=b.hero_x(h)
  for n in 3:check(not b.can_cast(3*h+n),"active skill blocked "+str(h))
  for step in 230:b.tick(.05)
  check(b.chained(h) and not b.chained(21) and b.hero_x(h)==start,"held in place "+str(h))
  check(not b.new_action.has(h),"no attacks "+str(h))
  if h==17:check(b.expansion.bones>0,"passive resource")
  b.s.time=tr.curse
  check(not b.chained(h),"released "+str(h))
  tr.curse=b.s.time+12
  tr.death(b,21)
  check(not b.chained(h),"release on death")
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
