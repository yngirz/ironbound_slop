extends Control

const C = preload("res://scripts/catalog.gd")
const UI = preload("res://scripts/ui_style.gd")
const XP_ART = preload("res://assets/progress_level.png")
const XpEffect = preload("res://scripts/xp_effect.gd")

func show_rewards(app, report: Dictionary) -> void:
	name = "OfflineSummary"
	z_index = 180
	size = Vector2(app.frame_size)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var backdrop := ColorRect.new()
	backdrop.color = Color("#0d0911d9")
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var area: Rect2 = app.game_frame.get_rect() if app.strip.visible else Rect2(Vector2.ZERO,size)
	UI.put(self,backdrop,area)

	var height: float = 436.0+report.heroes.size()*64.0
	var fit := minf(1.0,(area.size.y-12)/height)
	var holder := Control.new()
	UI.put(self,holder,Rect2(area.get_center()-Vector2(572,height)*fit*.5,Vector2(572,height)))
	holder.scale = Vector2.ONE*fit
	var card := UI.plate(holder,Rect2(0,0,572,height),UI.PANEL,UI.GOLD,3)
	UI.reveal(card)
	card.add_theme_stylebox_override("panel",UI.ornate_box(UI.PANEL,UI.GOLD))
	UI.trim(card,Rect2(0,0,572,height),38)
	UI.banner(card,Rect2(16,16,540,53))
	UI.heading(card,"ВОЗВРАЩЕНИЕ ОТРЯДА",Rect2(25,16,522,53),25)
	var place := "%s · %d. %s" % [report.difficulty,report.zone+1,C.ZONES[report.zone]]
	UI.strong(UI.label(card,place,Rect2(24,78,524,29),18,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER))
	var time := "%s вне игры  ·  %s фарма (25%%)" % [duration(report.elapsed),duration(report.simulated)]
	if report.elapsed > report.covered:
		time += "  ·  лимит 12 ч"
	UI.label(card,time,Rect2(24,107,524,26),15,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)

	var y := 146.0
	for index in range(report.heroes.size()):
		hero_row(card,report.heroes[index],y,index)
		y += 64.0

	UI.banner(card,Rect2(22,y+6,528,45),true)
	UI.picture(card,app.icon("coin"),Rect2(33,y+13,26,26))
	UI.strong(UI.label(card,"+%s зол." % app.grouped_gold(report.gold),Rect2(65,y+7,200,43),21,UI.GOLD))
	var profile := "Профиль · ур. %d" % report.profile
	if report.profile > report.before_profile:
		profile += "  (+%d)" % (report.profile-report.before_profile)
	UI.strong(UI.label(card,profile,Rect2(263,y+6,271,25),18,C.COLORS.magic,HORIZONTAL_ALIGNMENT_RIGHT))
	UI.label(card,"+%d опыта профиля" % report.profile_xp,Rect2(263,y+28,271,19),13,UI.DIM,HORIZONTAL_ALIGNMENT_RIGHT)
	UI.label(card,"%d врагов  ·  %d предметов  ·  %d печатей" % [report.defeated,report.items,report.seals],
		Rect2(22,y+52,528,27),15,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)

	var drops: Array = report.drops.duplicate()
	drops.sort_custom(func(a,b): return a.q > b.q if a.q != b.q else a.power > b.power)
	UI.heading(card,"ЭПИЧЕСКАЯ И ЛЕГЕНДАРНАЯ ДОБЫЧА",Rect2(22,y+84,528,31),17)
	show_drops(card,app,drops,y+118)
	var button := UI.button(card,"Продолжить",Rect2(179,height-57,214,39),queue_free,17)
	button.name = "OfflineContinue"
	button.grab_focus()

func hero_row(card: Control, member: Dictionary, y: float, index: int) -> void:
	var hero: int = member.hero
	var row := UI.plate(card,Rect2(22,y,528,58),UI.SOFT_INK,UI.BORDER)
	UI.strong(UI.label(row,C.SHORT[hero],Rect2(13,4,236,24),17,C.HERO_COLORS[hero]))
	var gained: int = member.level-member.before
	var levels := "Ур. %d" % member.level
	if gained > 0:
		levels = "Ур. %d → %d  ·  +%d" % [member.before,member.level,gained]
	UI.strong(UI.label(row,levels,Rect2(246,4,268,24),17,UI.GOLD,HORIZONTAL_ALIGNMENT_RIGHT))
	var track := ProgressBar.new()
	track.max_value = 1.0
	track.step = .0001
	track.show_percentage = false
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_theme_stylebox_override("background",UI.gradient_box(UI.INK,UI.PANEL,UI.BORDER,1))
	track.add_theme_stylebox_override("fill",StyleBoxEmpty.new())
	track.value = member.before_progress
	UI.put(row,track,Rect2(13,31,502,19))
	var fill := XpEffect.new()
	fill.target = track
	fill.art = XP_ART
	UI.put(track,fill,Rect2(Vector2.ZERO,track.size))
	UI.strong(UI.label(row,"%d / %d XP" % [member.xp,member.goal],Rect2(14,29,500,23),13,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER))
	var motion := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	motion.tween_interval(.18+index*.13)
	if gained > 0:
		motion.tween_property(track,"value",1.0,.48)
		motion.tween_property(track,"value",0.0,0.0)
	motion.tween_property(track,"value",member.progress,.62)

func show_drops(card: Control, app, drops: Array, y: float) -> void:
	var list := UI.plate(card,Rect2(22,y,528,104),UI.SOFT_INK,UI.BORDER)
	if drops.is_empty():
		UI.label(list,"Предметов этой редкости за время фарма не выпало",Rect2(8,5,512,94),16,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)
		return
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UI.put(list,scroll,Rect2(6,4,516,96))
	var entries := VBoxContainer.new()
	entries.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entries.add_theme_constant_override("separation",3)
	scroll.add_child(entries)
	for drop: Dictionary in drops:
		var color: Color = C.RARITY_COLORS[drop.q]
		var row := Panel.new()
		row.custom_minimum_size = Vector2(498,44)
		row.add_theme_stylebox_override("panel",UI.stone_box(UI.INK,color.darkened(.42),1))
		entries.add_child(row)
		var hero := maxi(0,C.HERO_IDS.find(drop.owner))
		UI.gear_art(row,app.gear_icon(hero,drop.slot,drop),Rect2(5,3,38,38),true)
		UI.strong(UI.label(row,drop.name,Rect2(48,2,345,23),15,color))
		UI.label(row,"%s · локация %d" % [C.RARITY[drop.q],drop.zone],Rect2(48,21,345,20),12,UI.DIM)
		UI.strong(UI.label(row,"+%d" % drop.power,Rect2(401,2,85,40),16,color,HORIZONTAL_ALIGNMENT_RIGHT))

static func duration(seconds: float) -> String:
	var minutes := floori(seconds/60.0)
	return "%d ч %02d мин" % [minutes/60,minutes%60] if minutes >= 60 else "%d мин" % minutes
