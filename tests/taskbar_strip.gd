extends SceneTree

const Scene = preload("res://scenes/main.tscn")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	if "--ironbound-test" not in OS.get_cmdline_user_args():
		quit(2)
		return
	run.call_deferred()

func run() -> void:
	var app = Scene.instantiate()
	app.taskbar_mode = true
	root.add_child(app)
	await process_frame
	app.game.s.starterPending = false
	app.game.s.profileXp = 10000
	app.game.restore_party()
	app.game.spawn_enemy()
	app.paint()
	var battle = app.battle
	var normal_scale = app.zoom
	var serial = app.game.encounter_serial
	check(app.compact and app.strip.visible and not app.arena.visible,"Compact startup")
	check(battle.speech_layer.get_parent() == app.strip.field,"Dialogue follows battle")
	if DisplayServer.get_name() != "headless":
		for fraction in [0.0,1.0,.5]:
			app.strip_anchor = fraction
			app.set_zoom(90)
			await process_frame
			check(root.position.y+root.size.y == app.screen_area().end.y,"Taskbar baseline")
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		app.strip.drag_input(press)
		var initial := root.position
		var distance := mini(110,app.strip.limits_x(app.screen_area()).y-initial.x)
		app.strip.drag_to(app.strip.mouse_start+distance)
		check(root.position == initial+Vector2i(distance,0),"Horizontal drag")
		app.strip.dragging = false
	app.strip.get_node("StripSettings").pressed.emit()
	await process_frame
	check(app.pages.page == 7 and not app.compact,"Open settings")
	var slider = app.pages.find_child("ZoomSlider",true,false)
	var before = app.current_zoom()
	slider.drag_started.emit()
	slider.value = before+5
	check(app.current_zoom() == before,"Keep scale during drag")
	slider.drag_ended.emit(true)
	check(app.current_zoom() == before+5,"Apply scale on release")
	app.pages.find_child("TaskbarMode",true,false).button_pressed = false
	await process_frame
	check(app.arena.visible and app.current_zoom() == normal_scale,"Restore normal mode")
	app.find_child("MinimizeGame",true,false).pressed.emit()
	app.game.s.campRemaining = 50
	app.paint()
	await process_frame
	check(app.camp_view.is_visible_in_tree() and app.strip.visible and app.camp_view.strip_info.is_visible_in_tree(),"Camp stays in strip")
	check(not app.farm.visible and not app.portal.visible,"Hide combat actions while resting")
	check(app.strip.menu.z_index > app.camp_view.z_index and app.strip.gear.z_index > app.camp_view.z_index,"Camp below controls")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	app.camp_view.strip_info.gui_input.emit(click)
	check(app.camp_view.leave_dialog.visible,"Confirm leaving strip camp")
	app.camp_view.close_leave_dialog()
	app.game.s.campRemaining = 0
	app.paint()
	await process_frame
	check(battle.is_visible_in_tree() and battle.get_parent() == app.strip.field,"Resume strip")
	app.toggle_compact()
	app.expand_battle()
	check(app.arena.visible and battle.get_parent() == app.arena,"Full battle")
	check(app.game.encounter_serial == serial and app.battle == battle,"Preserve combat")
	app.game.s.frontier = 3
	app.paint()
	check(app.portal.is_visible_in_tree() and app.portal.get_parent() == app.arena,"Portal in full battle")
	app.expanded_battle = false
	app.reflow()
	check(app.portal.get_parent() == app.strip and app.farm.get_parent() == app.strip,"Strip controls")
	check(app.portal_title.text == "Этап - 4" and app.portal.has_meta("own_hover_fx"),"Portal title and custom hover")
	check(app.portal_title.get_rect().get_center().x == app.portal.size.x*.5,"Centered portal label")
	app.farm.pressed.emit()
	check(app.game.s.farmLock,"Repeat from strip")
	app.portal.pressed.emit()
	check(app.game.s.stage == 3 and not app.game.s.farmLock and not app.portal.visible,"Travel to frontier once")
	app.queue_free()
	await process_frame
	print("Taskbar failures: ",failures)
	quit(failures)
