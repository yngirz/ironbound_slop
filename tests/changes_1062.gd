extends SceneTree
const Game = preload("res://scripts/combat.gd")
const Bot = preload("res://scripts/auto_progress.gd")
const Store = preload("res://scripts/save_store.gd")
var failures := 0
var checks := 0
func _initialize() -> void:
	call_deferred("run")
func check(ok: bool, label: String) -> void:
	checks += 1
	print(("PASS " if ok else "FAIL ")+label)
	if not ok:
		failures += 1
func run() -> void:
	if "--ironbound-test" not in OS.get_cmdline_user_args():
		quit(2)
		return
	var g := Game.new()
	var b := Bot.new()
	b.start(g,"")
	b.observe(0)
	g.s.retryZone = 1
	g.s.farmLock = true
	for i in range(1,13):
		g.s.activeTime = i*300.0
		g.s.total += 50
		b.observe(g.s.activeTime)
	check(b.strategy == 0 and not b.respec_pending,"one hour planned retry farm no strategy churn")
	g.s.retryZone = -1
	g.s.stage = 1
	g.s.farmLock = false
	b.observe(3600.0)
	for i in range(1,5):
		g.s.activeTime = 3600+i*300.0
		g.s.total += 10
		b.observe(g.s.activeTime)
	check(b.strategy == 0,"wins without route progress are not stall")
	g.s.activeTime = 6000.0
	check(b.observe(6000.0) and b.strategy == 1 and not b.respec_pending,"true stall selects survival without respec")
	g.s.friend_records.wipes += 3
	g.s.activeTime = 6005.0
	check(not b.observe(6005.0),"strategy cooldown")
	b.farm_pending = false
	b.party_locked = true
	g.s.activeTime = 9000.0
	check(not b.observe(9000.0),"locked party strategy unchanged")
	b.stop()
	var h := Game.new()
	h.s.heroUnlocked = Game.filled(Game.C.HERO_IDS.size(),true)
	h.s.partySlots = [Game.C.KNIGHT,Game.C.PRIEST,Game.C.NOON]
	h.s.profileUnlockFloor = 3
	h.s.retryZone = 3
	h.s.farmLock = true
	b.party_locked = false
	b.start(h,"")
	var before: Array = h.s.partySlots.duplicate()
	check(not b.manage_party() and h.s.partySlots == before,"complete party preserved during retry")
	b.respec_pending = true
	var gold_before: int = h.s.gold
	b.manage_talents(true)
	check(not b.respec_pending and h.s.gold == gold_before,"no automatic respec")
	h.s.farmLock = false
	h.s.retryZone = -1
	h.s.hardcore = true
	h.s.stage = 3
	h.s.kills = h.route_goal(3,true)
	h.spawn_enemy()
	check(h.s.enemy.b and is_equal_approx(h.s.enemy.atk,roundf(Game.C.encounter_attack(3,true,true)*.88)),"hardcore fourth boss attack")
	check(is_equal_approx(h.s.enemy.max,roundf(Game.C.encounter_health(3,true,true)*.93)),"hardcore fourth boss health")
	var raw := {"hp":500.0,"max":1000.0,"atk":100.0,"b":true,"balanceRevision":12}
	var result := Store.new().clean_enemy(raw,0,h.s)
	check(is_equal_approx(result.hp,465.0) and is_equal_approx(result.atk,88.0),"saved boss migration")
	var again := Store.new().clean_enemy(result,0,h.s)
	check(is_equal_approx(result.hp,again.hp) and is_equal_approx(result.atk,again.atk),"migration only once")
	check(Game.C.campaign_boss_attack_scale(3,true,true)==1.0 and Game.C.campaign_boss_attack_scale(2,true,false)==1.0,"other early bosses unchanged")
	print("TARGETED: %d checks, %d failed" % [checks,failures])
	quit(0 if failures == 0 else 1)
