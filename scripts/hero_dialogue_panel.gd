extends Panel

const UI = preload("res://scripts/ui_style.gd")
const C = preload("res://scripts/catalog.gd")
const Bond = preload("res://scripts/hero_bond.gd")
const Wardrobe = preload("res://scripts/wardrobe.gd")
const STARS = preload("res://assets/legacy_starfield.png")
const MIST = preload("res://shaders/legacy_nebula.gdshader")
const SIZE := Vector2(382,584)
const RED := Color("#d9798e")
const CHARACTERS_PER_SECOND := 37.0
const APPEAR_TIME := .16

var app: Control
var hero := -1
var picker: OptionButton
var caption: Label
var next_topic: Label
var affinity_bar: ProgressBar
var story: VBoxContainer
var scroll: ScrollContainer
var cache := ""
var roster_cache := ""
var new_reply_chapter := -1
var new_reply_followup := false
var reveal_steps: Array[Dictionary] = []
var step_elapsed := 0.0

func _ready() -> void:
	size = SIZE
	clip_contents = true
	add_theme_stylebox_override("panel",UI.ornate_box(Color("#190f1c"),UI.GOLD))
	UI.picture(self,STARS,Rect2(4,4,SIZE.x-8,SIZE.y-8),TextureRect.STRETCH_KEEP_ASPECT_COVERED).texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	UI.shade(self,Rect2(4,4,SIZE.x-8,SIZE.y-8),MIST)
	UI.banner(self,Rect2(11,10,SIZE.x-22,38))
	UI.heading(self,"ДИАЛОГИ ОТРЯДА",Rect2(17,10,SIZE.x-58,38),19)
	var close := UI.button(self,"",Rect2(SIZE.x-47,13,31,31),app.toggle_hero_inbox)
	close.name = "CloseHeroDialogue"
	close.accessibility_name = "Закрыть диалоги"
	close.tooltip_text = "Закрыть диалоги"
	for direction in [-1,1]:
		var mark := Line2D.new()
		mark.position = close.size*.5
		mark.points = PackedVector2Array([Vector2(-5,-5*direction),Vector2(5,5*direction)])
		mark.width = 2.0
		mark.antialiased = true
		mark.default_color = UI.GOLD.lightened(.32)
		close.add_child(mark)
	picker = OptionButton.new()
	picker.name = "DialogueHero"
	picker.add_theme_font_size_override("font_size",15)
	picker.item_selected.connect(func(index: int):
		hero = picker.get_item_id(index)
		refresh())
	UI.put(self,picker,Rect2(18,55,SIZE.x-36,34))
	caption = UI.strong(UI.label(self,"",Rect2(19,95,SIZE.x-38,19),14,UI.GOLD))
	affinity_bar = ProgressBar.new()
	affinity_bar.name = "HeroAffinity"
	affinity_bar.show_percentage = false
	affinity_bar.max_value = 100
	affinity_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	affinity_bar.add_theme_stylebox_override("background",UI.gradient_box(Color("#211424"),Color("#0e0914"),Color("#704052"),1))
	affinity_bar.add_theme_stylebox_override("fill",UI.gradient_box(Color("#eea6a4"),Color("#741d48"),Color("#e59b92"),1))
	UI.put(self,affinity_bar,Rect2(18,118,SIZE.x-36,10))
	next_topic = UI.label(self,"",Rect2(18,131,SIZE.x-36,20),13,UI.TEXT)
	UI.plate(self,Rect2(10,157,SIZE.x-20,SIZE.y-168),Color("#160d18d9"),Color("#6f4061"),1)
	scroll = ScrollContainer.new()
	scroll.name = "DialogueHistory"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UI.put(self,scroll,Rect2(17,164,SIZE.x-33,SIZE.y-183))
	story = VBoxContainer.new()
	story.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story.add_theme_constant_override("separation",8)
	scroll.add_child(story)
	UI.trim(self,Rect2(Vector2.ZERO,SIZE),34)
	set_process(false)

func open_for(selected: int) -> void:
	hero = selected
	cache = ""
	new_reply_chapter = -1
	refresh()

func refresh() -> void:
	if not is_visible_in_tree() or not is_instance_valid(picker):
		return
	var game = app.game
	var members: Array[int] = []
	var inbox: Array[bool] = []
	for member in game.weapon_loot_party():
		if member == 22: continue
		members.append(member)
		inbox.append(Bond.pending(game,member))
	if members.is_empty():
		app.close_hero_inbox(true)
		return
	if hero not in members:
		hero = game.selected if game.selected in members else members[0]
		new_reply_chapter = -1
	var route: int = game.s.bondRoutes[hero]
	var followups: int = game.s.bondFollowups[hero]
	var started := Bond.chapter(route)
	var current := Bond.completed(route,followups)
	var available := Bond.pending(game,hero)
	var roster_key := str([hero,members,inbox])
	if roster_cache != roster_key:
		roster_cache = roster_key
		picker.clear()
		for index in range(members.size()):
			var member := members[index]
			picker.add_item(("%s  •" if inbox[index] else "%s") % C.SHORT[member],member)
		picker.select(members.find(hero))
	var key := str([hero,available,route,followups,Wardrobe.selected_costume(game.s,hero)])
	if cache == key:
		return
	cache = key
	var score := Bond.affinity(game.s,hero)
	var warmth := "Близость" if score >= 90 else ("Доверие" if score >= 45 else "Знакомство")
	caption.text = "%s  ·  Привязанность %d / 100" % [warmth,score]
	affinity_bar.value = score
	affinity_bar.tooltip_text = "Костюмы открываются при 45 и 90 привязанности."
	if current == Bond.LEVELS.size():
		next_topic.text = "Все главы пройдены"
	elif current < started:
		next_topic.text = "Разговор продолжается · %s" % Bond.TOPICS[current]
	elif available:
		next_topic.text = "Новое сообщение · %s" % Bond.TOPICS[current]
	else:
		next_topic.text = "Следующее сообщение на ур. %d героя" % Bond.LEVELS[current]
	reveal_steps.clear()
	step_elapsed = 0.0
	for node in story.get_children():
		story.remove_child(node)
		node.queue_free()
	var earned := 0
	var legacy: int = game.s.bondLegacy[hero]
	for index in range(started):
		var option := Bond.answer_at(route,index)
		topic(Bond.TOPICS[index])
		bubble(Bond.opening(hero,route,index))
		var animate := index == new_reply_chapter and not new_reply_followup
		bubble(Bond.player_line(hero,index,option,false),true,animate)
		bubble(Bond.reply(hero,index,option),false,animate)
		var followup := Bond.answer_at(followups,index)
		if index >= legacy:
			bubble(Bond.CHECK_IN[hero][0] if index == 0 else Bond.voice(hero,Bond.TONES[index][0]),false,animate)
		if followup < 0:
			for finish in range(Bond.CHOICES):
				add_choice(index,finish,true)
			break
		animate = index == new_reply_chapter and new_reply_followup
		if index < legacy and hero < C.Expansion.FIRST and followup < 2:
			bubble(Bond.CHARACTER_CHOICES.LINES[hero][index][3+followup],true)
			bubble(Bond.CHARACTER_CHOICES.ENDING[hero][index] if followup == 0 else Bond.CHARACTER_CHOICES.SIGN_OFF[hero][index])
		elif index < legacy and followup < 2:
			bubble(["Останусь ещё немного.","Спасибо, этого достаточно."][followup],true)
			bubble(Bond.EXTRA.ROLE_REPLIES[hero-C.Expansion.FIRST][followup])
		elif index >= legacy:
			bubble(Bond.player_line(hero,index,followup,true),true,animate)
			bubble(Bond.closing_line(hero,index,followup),false,animate)
		var before := earned
		earned += Bond.chapter_points(hero,index,option,followup,legacy)
		if index >= legacy:
			topic("За разговор +%d  ·  Всего %d / 100" % [earned-before,mini(100,earned)],animate)
		for costume in range(1,Bond.COSTUMES.size()):
			if Wardrobe.supports(hero) and game.s.bondBest[hero] < Bond.COSTUMES[costume] and before < Bond.COSTUMES[costume] and earned >= Bond.COSTUMES[costume]:
				topic("Костюм открыт · "+Wardrobe.TITLES[hero][costume],animate)
	if available and current == started:
		topic(Bond.TOPICS[current],true)
		bubble(Bond.opening(hero,route,current),false,true)
		for option in range(Bond.CHOICES):
			add_choice(current,option,false)
	elif current == Bond.LEVELS.size() and score < 100:
		var repeat := Button.new()
		repeat.text = "Пройти заново · лучший результат сохранится"
		repeat.custom_minimum_size.y = 36
		repeat.add_theme_font_size_override("font_size",13)
		repeat.pressed.connect(func():
			Bond.revisit(app.game,hero)
			app.commit())
		story.add_child(repeat)
		queue_reveal(repeat)
	elif not available and current == 0:
		bubble("Первое письмо придёт, когда герой освоится в отряде.")
	new_reply_chapter = -1
	set_process(not reveal_steps.is_empty())
	scroll_to_latest()

func topic(value: String, animate := false) -> void:
	var title := Label.new()
	title.text = value
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color",UI.GOLD.darkened(.13))
	title.add_theme_font_size_override("font_size",13)
	story.add_child(title)
	if animate:
		queue_reveal(title)

func bubble(value: String, player := false, animate := false) -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END if player else BoxContainer.ALIGNMENT_BEGIN
	row.add_theme_constant_override("separation",7)
	story.add_child(row)
	if not player:
		var portrait := Panel.new()
		portrait.custom_minimum_size = Vector2(34,34)
		portrait.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
		var border := UI.box(Color("#241521"),UI.GOLD,1)
		border.set_corner_radius_all(13)
		portrait.add_theme_stylebox_override("panel",border)
		row.add_child(portrait)
		UI.picture(portrait,app.hero_avatar(hero),Rect2(1,1,32,32),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	var surface := PanelContainer.new()
	surface.size_flags_horizontal = Control.SIZE_EXPAND_FILL if not player else Control.SIZE_SHRINK_END
	var style := UI.box(Color("#4b2337") if player else Color("#251a2bdd"),Color("#a66470") if player else Color("#744556"),1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 7
	style.content_margin_bottom = 8
	surface.add_theme_stylebox_override("panel",style)
	row.add_child(surface)
	var line := Label.new()
	line.text = value
	line.custom_minimum_size.x = 253 if player else 235
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	line.add_theme_font_size_override("font_size",14)
	line.add_theme_color_override("font_color",UI.TEXT)
	surface.add_child(line)
	if animate:
		queue_reveal(row,line)

func add_choice(current: int, slot: int, followup: bool) -> void:
	var option := Bond.choice_id(hero,current,slot,followup)
	var choice := Button.new()
	choice.name = "DialogueReply%d" % slot
	choice.custom_minimum_size.y = 34
	choice.alignment = HORIZONTAL_ALIGNMENT_LEFT
	choice.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	choice.text = "  %d  ·  %s" % [slot+1,Bond.player_line(hero,current,option,followup)]
	var font_size := 13
	var font := choice.get_theme_default_font()
	while font_size > 10 and font.get_string_size(choice.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x > SIZE.x-58:
		font_size -= 1
	choice.add_theme_font_size_override("font_size",font_size)
	choice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	choice.set_meta("interface_fx",RED)
	choice.pressed.connect(func():
		if Bond.answer(app.game,hero,current,option,followup):
			new_reply_chapter = current
			new_reply_followup = followup
			app.commit())
	story.add_child(choice)
	queue_reveal(choice)

func queue_reveal(widget: Control, line: Label = null) -> void:
	widget.hide()
	widget.modulate.a = 0.0
	if line != null:
		line.visible_characters = 0
	reveal_steps.append({"widget":widget,"line":line})

func _process(delta: float) -> void:
	if not is_visible_in_tree() or reveal_steps.is_empty():
		set_process(false)
		return
	var step: Dictionary = reveal_steps.front()
	var widget: Control = step.widget
	var line: Label = step.line
	if not widget.visible:
		widget.show()
		scroll_to_latest()
	step_elapsed += delta
	widget.modulate.a = ease(clampf(step_elapsed/APPEAR_TIME,0.0,1.0),.55)
	var duration := APPEAR_TIME
	if line != null:
		var count := line.get_total_character_count()
		line.visible_characters = clampi(floori((step_elapsed-.09)*CHARACTERS_PER_SECOND),0,count)
		duration = .09+float(count)/CHARACTERS_PER_SECOND+.20
	if step_elapsed >= duration:
		reveal_steps.pop_front()
		step_elapsed = 0.0
		if reveal_steps.is_empty():
			set_process(false)

func scroll_to_latest() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	scroll.scroll_vertical = int(scroll.get_v_scroll_bar().max_value)
