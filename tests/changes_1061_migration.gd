extends SceneTree
const Game = preload("res://scripts/combat.gd")
const Store = preload("res://scripts/save_store.gd")
func _initialize() -> void:
	var g := Game.new()
	var c = Game.C
	var data := g.s.duplicate(true)
	data.stage = 6
	data.hell = true
	data.hardcore = true
	var raw := {"hp":500.0,"max":1000.0,"atk":330.0,"b":true,"balanceRevision":11}
	var result := Store.new().clean_enemy(raw,0,data)
	assert(is_equal_approx(result.hp,450.0) and is_equal_approx(result.max,900.0) and is_equal_approx(result.atk,245.0))
	var again := Store.new().clean_enemy(result,0,data)
	assert(is_equal_approx(result.hp,again.hp) and is_equal_approx(result.atk,again.atk))
	assert(is_equal_approx(g.stats(c.SUCCUBUS).damage,11.0*.85))
	print("PASS save boss migration, idempotency, Lilith base attack")
	quit()
