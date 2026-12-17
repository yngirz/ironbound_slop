extends Control

const Combat = preload("res://scripts/combat.gd")
const UI = preload("res://scripts/ui_style.gd")
const Battle = preload("res://scripts/battle_view.gd")

var app
var sim: Combat
var field: Control
var panel: Panel
var prompt: Label
var clock: Label
var reset: Button
var remainder := 0.0

func setup(owner_app) -> void:
	app = owner_app
	name = "TrainingArena"
	z_index = 250
	var veil := ColorRect.new()
	veil.color = Color("#09040bec")
	UI.put(self,veil,Rect2(Vector2.ZERO,size))
	panel = UI.plate(self,Rect2(((size-Vector2(620,444))*.5).floor(),Vector2(620,444)))
	panel.add_theme_stylebox_override("panel",UI.ornate_box(UI.PANEL,UI.GOLD))
	UI.heading(panel,"ТРЕНИРОВОЧНАЯ АРЕНА",Rect2(8,6,278,29),16)
	UI.button(panel,"Босс",Rect2(291,6,94,29),start.bind(1),15)
	UI.button(panel,"3 моба",Rect2(390,6,106,29),start.bind(3),15)
	UI.button(panel,"Выйти",Rect2(505,6,106,29),app.close_training,14)
	UI.plate(panel,Rect2(1,38,618,233),UI.INK,UI.GOLD)
	prompt = UI.heading(panel,"Выберите противника для тренировки",Rect2(8,130,604,42),20)
	UI.heading(panel,"БЕССМЕРТИЕ",Rect2(337,282,260,25),16)
	UI.label(panel,"Здоровье восстанавливается\nпосле смертельного удара.\nОпыт и добыча не выдаются.",Rect2(333,308,268,62),14,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	clock = UI.strong(UI.label(panel,"Бой на маршруте приостановлен",Rect2(330,372,278,25),14,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	reset = UI.button(panel,"Начать заново",Rect2(365,401,205,31),restart,14)
	reset.disabled = true
	app.meter_panel.reparent(panel,false)
	app.meter_panel.position = Vector2(8,270)
	app.meter_panel.hide()
	UI.heading(panel,"Сводка появится в начале боя",Rect2(10,326,314,46),15).name = "Placeholder"

func restart() -> void:
	start(sim.training_targets)

func start(targets: int) -> void:
	if field != null:
		field.hide()
		field.queue_free()
	sim = Combat.training_copy(app.game.s,targets)
	remainder = 0.0
	prompt.hide()
	panel.get_node("Placeholder").hide()
	reset.disabled = false
	field = Battle.new()
	field.game = sim
	field.show_dialogue = app.show_dialogue
	field.dialogue_scale = app.dialogue_scale/100.0
	UI.put(panel,field,Rect2(2,39,616,231))
	app.meter_panel.show()
	app.update_meter(sim)

func _process(delta: float) -> void:
	if sim == null or is_queued_for_deletion():
		return
	remainder += minf(.25,delta)
	while remainder >= Combat.STEP:
		sim.tick(Combat.STEP)
		remainder -= Combat.STEP
	if sim.seraph.skill == 2 and remainder > 0.0:
		sim.tick(remainder)
		remainder = 0.0
	field.simulation_remainder = remainder
	clock.text = "%s   ·   %02d:%02d" % ["Босс" if sim.training_targets == 1 else "3 моба",int(sim.meter_time)/60,int(sim.meter_time)%60]
	app.update_meter(sim)
