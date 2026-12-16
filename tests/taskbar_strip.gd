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

func strip_screen_x(app) -> int:
	return root.position.x+roundi(app.strip.global_position.x*root.size.x/root.content_scale_size.x)

func check_transition(app, action: Callable) -> void:
	var native_pos := root.position
	var field_pos: Vector2 = app.strip.global_position
	action.call()
	for frame in 4:
		await RenderingServer.frame_post_draw
		check(root.position == native_pos and app.strip.global_position == field_pos,
			"Window and strip must each stay fixed at frame %d" % frame)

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
			if fraction == 0.0:
				check(root.position.x+roundi(app.inbox_button.global_position.x*root.size.x/root.content_scale_size.x) >= app.screen_area().position.x,"Chat arrow stays on the current monitor")
			var anchored := strip_screen_x(app)
			app.strip.menu.pressed.emit()
			await process_frame
			check(strip_screen_x(app) == anchored,"Keep battle fixed on opening menu")
			var menu_x: float = app.game_frame.global_position.x
			for page in [2,8]:
				app.switch_page(page)
				await process_frame
				await process_frame
				check(app.pages.page == page,"Rail page opens")
				check(strip_screen_x(app) == anchored,"Keep battle fixed with rail")
				var shift: float = menu_x-app.game_frame.global_position.x
				check(shift > 0 if fraction == 1.0 else is_zero_approx(shift),"Only shift menu at right edge")
				app.switch_page(0)
				await process_frame
				check(app.game_frame.global_position.x == menu_x,"Restore original menu position")
			app.switch_page(7)
			await process_frame
			await process_frame
			check(strip_screen_x(app) == anchored,"Keep battle fixed in settings")
			check(absf(app.game_frame.get_global_rect().end.x-app.strip.gear.get_global_rect().end.x) < 1.0,"Align battle settings with gear")
			app.strip.menu.pressed.emit()
			await process_frame
			check(strip_screen_x(app) == anchored,"Keep battle fixed on closing menu")
			for cycle in 4:
				await check_transition(app,app.strip.menu.pressed.emit)
				await check_transition(app,app.switch_page.bind(2))
				await check_transition(app,app.switch_page.bind(7))
				await check_transition(app,app.strip.menu.pressed.emit)
				await check_transition(app,app.strip.gear.pressed.emit)
				await check_transition(app,app.strip.menu.pressed.emit)
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		app.strip.drag_input(press)
		var initial := root.position
		var distance := mini(110,app.strip.limits_x(app.screen_area()).y-initial.x)
		app.strip.drag_to(app.strip.mouse_start+distance)
		check(root.position == initial+Vector2i(distance,0),"Horizontal drag")
		app.strip.drag_to(app.strip.mouse_start+app.screen_area().size.x*2)
		var pixels := float(root.size.x)/root.content_scale_size.x
		check(root.position.x+roundi((app.strip.global_position.x+app.strip.gear.get_rect().end.x)*pixels) == app.screen_area().end.x,"Settings reach right edge")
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
	check(app.strip.gear.get_rect().end.x <= app.camp_view.backdrop.get_rect().end.x and app.strip.menu.position.y > 200,"Camp controls stay inside scenery below heroes")
	if DisplayServer.get_name() != "headless":
		app.strip_anchor = 1.0
		app.strip.snap(app.screen_area())
		var scale_x := float(root.size.x)/root.content_scale_size.x
		check(root.position.x+roundi((app.strip.global_position.x+app.strip.gear.get_rect().end.x)*scale_x) == app.screen_area().end.x,"Camp reaches right edge")
		await check_transition(app,app.strip.gear.pressed.emit)
		var frame_right: float = app.game_frame.get_global_rect().end.x
		check(absf(frame_right-app.strip.gear.get_global_rect().end.x) < 1.0,"Align camp settings with right edge")
		await check_transition(app,app.strip.menu.pressed.emit)
		var camp_x := strip_screen_x(app)
		app.strip.gear.pressed.emit()
		await process_frame
		await process_frame
		check(strip_screen_x(app) == camp_x,"Keep camp fixed with settings")
		app.strip.menu.pressed.emit()
		await process_frame
		await process_frame
		check(strip_screen_x(app) == camp_x,"Keep camp fixed after closing settings")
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
	check(app.strip.menu.position.x > app.farm.position.x+app.farm.size.x*app.farm.scale.x,"Restore battle controls")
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
