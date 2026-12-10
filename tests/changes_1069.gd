extends SceneTree

const Game = preload("res://scripts/combat.gd")
const Pages = preload("res://scripts/pages.gd")
const Battle = preload("res://scripts/battle_view.gd")
const Main = preload("res://scripts/main.gd")

func _initialize() -> void:
	var game := Game.new()
	var c = Game.C

	# Ren's fourth talent rank should reduce both active skill cooldowns.
	game.s.heroUnlocked.fill(false)
	game.s.heroUnlocked[c.SAMURAI] = true
	game.s.partySlots = [c.SAMURAI,-1,-1]
	game.s.samuraiHP = game.stats(c.SAMURAI).health
	game.s.samuraiSkills[4] = 5
	game.s.cycle = 1.0
	game.spawn_enemy()
	game.s.heroX[c.SAMURAI] = 300.0
	assert(game.can_cast(33))
	game.cast_skill(33)
	assert(is_equal_approx(game.cooldown(33),c.COOLDOWNS[33]*.80))

	# Lilith's servant stays just ahead of her, does not lure enemies across the field,
	# can intercept only attacks that are already in reach, and fades on dismissal.
	game.s.heroUnlocked[c.SUCCUBUS] = true
	game.s.partySlots = [c.SUCCUBUS,c.SAMURAI,-1]
	game.s.succubusHP = game.stats(c.SUCCUBUS).health
	game.s.heroX[c.SUCCUBUS] = 100.0
	game.s.enemies = [game.s.enemy]
	game.s.enemy.x = 300.0
	game.sync_enemies()
	game.charmed = game.s.enemy.duplicate(true)
	game.charmed.x = 110.0
	game.charmed.hp = 100.0
	game.charmed.max = 100.0
	game.charmed.atk = 10.0
	game.charmed.attackIn = 5.0
	game.charmed.time = 50.0
	game.charmed.buff = 0.0
	game.charmed.pose = 0.0
	game.tick_charmed(.2)
	assert(is_equal_approx(game.charmed.x,122.0))
	assert(not game.charm_has_priority(game.s.enemy))
	game.s.enemy.x = 125.0
	game.charmed.attackIn = .1
	var enemy_hp: float = game.s.enemy.hp
	game.tick_charmed(.2)
	assert(game.s.enemy.hp < enemy_hp and is_equal_approx(game.charmed.x,122.0))
	assert(game.charm_has_priority(game.s.enemy))
	game.dismiss_charmed()
	assert(game.charmed.is_empty() and not game.charmed_fade.is_empty())
	game.tick_new_hero_effects(.6)
	assert(game.charmed_fade.is_empty())

	# The generated skill icons are wired to all three Lilith abilities.
	assert(c.ACTIVE[12][2] == "lilith_skill_hook")
	assert(c.ACTIVE[13][2] == "lilith_skill_charm")
	assert(c.ACTIVE[14][2] == "lilith_skill_whirl")
	assert(ResourceLoader.exists("res://assets/lilith_skill_hook.webp"))
	assert(ResourceLoader.exists("res://assets/lilith_skill_charm.webp"))
	assert(ResourceLoader.exists("res://assets/lilith_skill_whirl.webp"))
	assert(ResourceLoader.load("res://assets/lilith_skill_hook.webp") is Texture2D)
	assert(ResourceLoader.load("res://assets/lilith_skill_charm.webp") is Texture2D)
	assert(ResourceLoader.load("res://assets/lilith_skill_whirl.webp") is Texture2D)

	print("PASS v1.0.70 regression: Ren cooldown, Lilith servant positioning/fade, skill icons")
	quit()
