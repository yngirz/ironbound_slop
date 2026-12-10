extends SceneTree

const Game = preload("res://scripts/combat.gd")
const Battle = preload("res://scripts/battle_view.gd")

func make_fixture():
	var game := Game.new()
	var c = Game.C
	game.s.heroUnlocked.fill(true)
	game.s.partySlots = [c.KNIGHT,c.SUCCUBUS,c.RUNEMAGE]
	game.restore_party()
	game.spawn_enemy()
	game.s.enemies.resize(1)
	game.sync_enemies()
	game.s.enemy.species = 0
	game.s.enemy.b = false
	game.s.enemy.x = 260.0
	game.s.enemy.attackIn = 5.0
	game.s.heroX[c.KNIGHT] = 110.0
	game.s.heroX[c.SUCCUBUS] = 24.0
	game.s.heroX[c.RUNEMAGE] = 67.0
	return game

func _initialize() -> void:
	var c = Game.C
	var ordinary = make_fixture()
	var with_charm = make_fixture()
	with_charm.charmed = with_charm.s.enemy.duplicate(true)
	with_charm.charmed.x = 5.0
	with_charm.charmed.hp = 100.0
	with_charm.charmed.max = 100.0
	with_charm.charmed.atk = 10.0
	with_charm.charmed.attackIn = 5.0
	with_charm.charmed.time = 50.0
	with_charm.charmed.buff = 0.0
	with_charm.charmed.pose = 0.0

	# A distant servant is not an aggro target and does not change enemy movement.
	assert(not with_charm.charm_has_priority(with_charm.s.enemy))
	for _i in range(10):
		ordinary.advance_positions(.1,ordinary.living_party())
		with_charm.advance_positions(.1,with_charm.living_party())
	assert(is_equal_approx(ordinary.s.enemy.x,with_charm.s.enemy.x))

	# The servant settles just ahead of Lilith and stays anchored there between attacks.
	with_charm.s.heroX[c.SUCCUBUS] = 70.0
	with_charm.s.enemy.x = 300.0
	with_charm.charmed.x = 5.0
	with_charm.charmed.attackIn = 5.0
	for _i in range(8):
		with_charm.tick_charmed(.1)
	var anchor = clampf(with_charm.hero_x(c.SUCCUBUS)+22.0,8.0,318.0)
	assert(absf(with_charm.charmed.x-anchor) < .01)

	# It can still intercept a hit if it is already inside attack range.
	with_charm.s.enemy.x = with_charm.charmed.x+13.0
	assert(with_charm.charm_has_priority(with_charm.s.enemy))
	var servant_hp: float = with_charm.charmed.hp
	with_charm.enemy_strike()
	assert(with_charm.charmed.hp < servant_hp)

	# Its attack lunge is capped and the view interpolates each simulation step smoothly.
	with_charm.s.enemy.x = with_charm.charmed.x+55.0
	with_charm.charmed.attackIn = .01
	var before: float = with_charm.charmed.x
	with_charm.tick_charmed(.1)
	assert(absf(with_charm.charmed.x-before) <= 22.01)

	var view := Battle.new()
	view.game = with_charm
	with_charm.charmed.x = 100.0
	view.update_charmed_visual(.016)
	assert(is_equal_approx(view.charmed_visual_x,100.0))
	with_charm.charmed.x = 120.0
	view.update_charmed_visual(.05)
	assert(view.charmed_visual_x > 100.0 and view.charmed_visual_x < 120.0)
	view.update_charmed_visual(.05)
	assert(is_equal_approx(view.charmed_visual_x,120.0))
	view.free()

	print("PASS v1.0.70: servant aggro, front position, smooth lunge and render interpolation")
	quit()
