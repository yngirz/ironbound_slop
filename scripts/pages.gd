extends Control

const C = preload("res://scripts/catalog.gd")
const UI = preload("res://scripts/ui_style.gd")
const Marker = preload("res://scripts/map_marker.gd")
const InventoryCell = preload("res://scripts/inventory_cell.gd")
const PanelFog = preload("res://shaders/panel_fog.gdshader")
const ItemCard = preload("res://scripts/item_card.gd")
const HardcoreMap = preload("res://shaders/hardcore_map.gdshader")
const METRICS = {"damage":"Урон","health":"Здоровье","armor":"Броня","crit":"Крит. шанс","speed":"Скорость атаки","res":"Сопротивление","dodge":"Уклонение"}
const GEAR_ORDER = [3,0,2,1,4,6,5,7]
const MAP_IMAGE := Rect2(10,34,600,400)
const GEAR_HEIGHT := 536
const BAG_CELL_SIZE := 52
const LEGACY_TIERS := ["I","II","III","IV"]
const POSITION_NAMES := ["I · Передняя линия","II · Вторая линия","III · Третья линия"]
var app
var game
var page := 0
var content: Control
var viewed := 0
var bag_log := false
var selling := false
var sale_selection := {}
var log_page := 0
var advanced := false
var hero_health: Label
var slot := -1
var slot_return := 0
var choice := ""
var candidates_page := 0
var seal_art: AtlasTexture
var cache_key := ""
var map_buttons: Array[Button] = []
var travel_button: Button
var difficulty: Button
var difficulty_open := false
var roster_scroll: ScrollContainer
var roster_offset := 0
var settings_ticks: Array[ImageTexture] = []
var import_dialog: FileDialog
var exporting := false
var bag_tab := 0
var confirm: ConfirmationDialog
var confirmation: Callable
var legacy_popup: Panel
var legacy_scroll: ScrollContainer
var legacy_offset := 0
var detail_popup: Panel

func _ready() -> void:
	import_dialog = FileDialog.new()
	import_dialog.title = "Импорт сохранения IRONBOUND"
	import_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	import_dialog.access = FileDialog.ACCESS_FILESYSTEM
	import_dialog.add_filter("*.json","JSON сохранения")
	import_dialog.file_selected.connect(transfer_selected)
	import_dialog.theme = dialog_theme()
	add_child(import_dialog)
	confirm = ConfirmationDialog.new()
	confirm.title = "IRONBOUND"
	confirm.borderless = true
	confirm.theme = dialog_theme()
	confirm.min_size = Vector2i(430,176)
	confirm.get_ok_button().custom_minimum_size = Vector2(156,40)
	confirm.get_cancel_button().custom_minimum_size = Vector2(156,40)
	confirm.get_label().add_theme_constant_override("line_spacing",6)
	confirm.confirmed.connect(on_confirmed)
	add_child(confirm)

func dialog_theme() -> Theme:
	var theme := UI.skin()
	theme.default_font_size = 16
	theme.set_stylebox("panel","AcceptDialog",UI.gradient_box(Color("#561b32"),UI.INK,UI.GOLD,3))
	theme.set_stylebox("panel","FileDialog",UI.box(UI.PANEL,UI.GOLD,3))
	return theme

func move_to(index: int) -> void:
	close_legacy_popup()
	close_detail_popup()
	page = index
	slot = -1
	advanced = false
	difficulty_open = false
	if index == 3:
		viewed = game.s.stage
	refresh(true)

func layout_height() -> int:
	return GEAR_HEIGHT

func refresh(force := false) -> void:
	if not is_visible_in_tree() and not force:
		return
	if page == 2 and get_viewport().gui_is_dragging():
		return
	if page == 2 and not sale_selection.is_empty():
		clean_sale_selection()
	var data: Dictionary = game.s
	if page == 0 and not game.active(game.selected):
		for hero: int in data.partySlots:
			if game.active(hero):
				game.select_hero(hero)
				break
	var fields: Array
	if slot >= 0:
		fields = [game.selected,slot,choice,candidates_page,data.bag,game.gear(game.selected),game.used()]
	else:
		match page:
			0:
				fields = [advanced,game.selected,game.hero_level(game.selected),data.meta,game.gear(game.selected),game.points(game.selected),data.partySlots]
				if advanced:
					fields.append_array([data.partySlots,game.experience(game.selected),data.total,data.skills,data.knightExtra,
						data.priestSkills,data.gunnerSkills,data.assassinSkills,game.selected == C.ASSASSIN and data.dodgeBuff > 0])
			1:
				fields = [game.selected,data.meta.slots,game.points(game.selected),data.skills,data.knightExtra,data.priestSkills,data.gunnerSkills,data.assassinSkills,game.hero_level(game.selected)]
				fields.append(data.gold >= game.respec_price(game.selected))
				for index in range(8):
					fields.append(data.gold >= game.talent_price(game.selected,index))
			2: fields = [bag_log,log_page,selling,sale_selection,data.logs if bag_log else data.bag,data.seals,game.seal_cell(),data.auto,game.selected,game.capacity(),game.gear(game.selected),bag_tab]
			3: fields = [data.stage,data.frontier,data.done,data.hardcore,data.hardcoreUnlocked,data.cleared,viewed,difficulty_open]
			4: fields = [game.selected,data.level,data.priestLevel,data.gunnerLevel,data.assassinLevel,data.meta.slots,data.partySlots]
			5: fields = [data.meta]
			6: fields = [data.level,data.gold,data.seals,data.frontier]
			_: fields = []
	var key := str([page,slot,fields])
	if not force and cache_key == key:
		if is_instance_valid(hero_health):
			hero_health.text = health_text(game.selected)
		return
	cache_key = key
	if is_instance_valid(roster_scroll):
		roster_offset = roster_scroll.scroll_vertical
		roster_scroll = null
	if is_instance_valid(content):
		remove_child(content)
		content.queue_free()
	content = Control.new()
	hero_health = null
	size.y = layout_height()
	app.reflow()
	UI.put(self,content,Rect2(0,0,620,size.y))
	if is_instance_valid(detail_popup):
		move_child(detail_popup,-1)
	var outer := UI.plate(content,Rect2(0,0,620,size.y),UI.PANEL,UI.GOLD)
	outer.add_theme_stylebox_override("panel",UI.box(UI.PANEL,UI.BORDER,3))
	var fog := UI.shade(content,Rect2(3,3,614,size.y-6),PanelFog)
	fog.name = "PanelMist"
	for corner in [Vector2(4,4),Vector2(600,4),Vector2(4,size.y-6),Vector2(600,size.y-6)]:
		UI.plate(content,Rect2(corner,Vector2(16,2)),Color("#cb9c63a0"),Color.TRANSPARENT,0)
	if slot >= 0:
		draw_slot()
		return
	match page:
		0: draw_gear()
		1: draw_talents()
		2: draw_bag()
		3: draw_map()
		4: draw_party()
		5: draw_legacy()
		6: draw_debug()
		7: draw_settings()

func head(title: String) -> void:
	UI.banner(content,Rect2(8,5,604,27))
	UI.heading(content,title,Rect2(16,5,588,27),17)

func pick(hero: int) -> void:
	if game.select_hero(hero):
		app.commit()

func hero_picker(top := 7, tall := false, show_portrait := true) -> void:
	var height := 49 if tall else 29
	var heroes: Array = game.s.partySlots.filter(func(hero): return game.active(hero)) if page == 0 else range(C.HERO_IDS.size())
	var width := 600.0/maxi(1,heroes.size())
	for index in range(heroes.size()):
		var hero: int = heroes[index]
		var title: String = C.SHORT[hero]
		var picture: Texture2D = app.icon(C.PORTRAITS[hero]) if show_portrait else null
		var button := UI.button(content,title,Rect2(13+index*width,top,width-6,height),func(): pick(hero),16 if tall else 13,picture)
		if tall:
			button.add_theme_constant_override("icon_max_width",31)
		button.name = "Hero%d" % hero
		button.toggle_mode = true
		button.disabled = not game.available(hero)
		button.set_pressed_no_signal(game.selected == hero)
		button.tooltip_text = C.HEROES[hero] if not button.disabled else "Наследие → Места отряда · ранг "+LEGACY_TIERS[hero]

func item_hero(item: Dictionary, default_hero: int) -> int:
	if item.slot < 2:
		return maxi(0,C.HERO_IDS.find(item.owner))
	return default_hero

func stat_value(key: String, value: float) -> String:
	var percent := key in ["crit","speed","res","dodge"]
	var number := snappedf(value*(100 if percent else 1),.1)
	return str(number) + ("%" if percent else "")

func health_text(hero: int) -> String:
	return "%d / %d" % [ceili(game.s[game.hp_key(hero)]),roundi(game.stats(hero).health)]

func tint(key: String, hero: int) -> Color:
	return C.COLORS.magic if key == "damage" and hero == 1 else C.COLORS[key]

func metric_name(key: String, hero: int) -> String:
	return ("Магический урон" if hero == 1 else "Физический урон") if key == "damage" else METRICS[key]

func item_card_data(item: Dictionary, hero: int) -> Dictionary:
	var old: Variant = game.gear(hero)[item.slot]
	var stats: Dictionary = game.item_stats(item,hero)
	var previous: Dictionary = game.item_stats(old,hero)
	var color: Color = C.RARITY_COLORS[item.q]
	var zone: int = item.get("zone",0)
	var groups := []
	for section in [["Атака",["damage","crit","speed"]],["Защита",["health","armor","res","dodge"]]]:
		var rows := []
		for key: String in section[1]:
			if is_zero_approx(stats[key]) and is_zero_approx(previous[key]):
				continue
			var diff: float = stats[key]-previous[key]
			var delta := "" if is_zero_approx(diff) else ("+" if diff > 0 else "")+stat_value(key,diff)
			rows.append({"key":key,"name":metric_name(key,hero),"value":"+"+stat_value(key,stats[key]),
				"color":tint(key,hero),"delta":delta,"delta_color":C.COLORS.health if diff > 0 else C.COLORS.damage})
		if not rows.is_empty():
			groups.append({"name":section[0],"rows":rows})
	var comparison := "Слот свободен" if old == null else ("Надето на героя" if old == item else "Надето · %s" % old.name)
	if not game.available(hero):
		comparison = "Герой открывается в Наследии"
	return {"name":item.name,"subtitle":"%s · Сила %d" % [C.RARITY[item.q],item.power],
		"equipment_slot":"%s · %s" % [C.slot_name(hero,item.slot),C.SHORT[hero]],
		"icon":app.icon(C.item_icon(hero,item.slot)),"coin":app.icon("coin"),"color":color,"groups":groups,
		"comparison":comparison,"source":"Локация %d" % zone if zone > 0 else "Источник неизвестен",
		"sale":"%d зол." % game.sale_price(item)}

func tile(item: Variant, hero: int, index: int, area: Rect2, action: Callable, framed := false) -> Button:
	var icon: Texture2D = app.icon(C.item_icon(hero,index))
	var value := "" if item == null or area.size.x < 38 else str(int(item.power))
	var button: Button = app.tip_button(value,area,action,content,icon,11)
	if item == null:
		button.tooltip_text = C.slot_name(hero,index)+" · Пусто"
		button.tip = button.tooltip_text
		button.modulate = Color("#948586")
	else:
		var color: Color = C.RARITY_COLORS[item.q]
		button.tooltip_text = item.name
		button.card_data = item_card_data(item,hero)
		button.add_theme_stylebox_override("normal",UI.box(Color("#331b2d"),color,3 if framed else 2))
	return button

func draw_gear() -> void:
	var hero: int = game.selected
	if advanced:
		hero_picker()
		draw_advanced(hero)
		return
	UI.banner(content,Rect2(13,11,594,57))
	UI.heading(content,"С Н А Р Я Ж Е Н И Е",Rect2(22,11,327,57),21,HORIZONTAL_ALIGNMENT_LEFT)
	var stat_button := UI.button(content,"",Rect2(367,18,229,42),func(): more_stats(true))
	stat_button.name = "HeroStats"
	UI.picture(stat_button,app.icon("item1"),Rect2(16,9,24,24))
	UI.heading(stat_button,"Характеристики ›",Rect2(45,0,168,42),17)
	hero_picker(77,true)
	var portrait_area := Rect2(113,136,394,374)
	var portrait_frame := UI.plate(content,portrait_area,UI.WINE,UI.GOLD)
	portrait_frame.add_theme_stylebox_override("panel",UI.box(UI.INK,UI.GOLD,4))
	var portrait := app.icon(C.PORTRAITS[hero]) as Texture2D
	var frame := portrait_area.grow(-6)
	var crop := Control.new()
	crop.clip_contents = true
	crop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.put(content,crop,frame)
	if hero == C.ASSASSIN:
		UI.picture(crop,portrait,Rect2(0,0,frame.size.x,326),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	else:
		var cover_height := frame.size.x / portrait.get_size().aspect()
		UI.picture(crop,portrait,Rect2(0,0,frame.size.x,cover_height),TextureRect.STRETCH_SCALE)
	UI.plate(content,Rect2(119,468,382,35),Color("#23101cda"))
	UI.strong(UI.label(content,"%s · %d" % [C.SHORT[hero].to_upper(),game.hero_level(hero)],Rect2(120,468,380,35),17,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	for i in range(GEAR_ORDER.size()):
		var index: int = GEAR_ORDER[i]
		var x := 13 if i%2 == 0 else 515
		var y := 136+floori(i/2.0)*96
		var item: Variant = game.gear(hero)[index]
		var button := tile(item,hero,index,Rect2(x,y,92,87),func(): open_slot(index),true)
		button.name = "Gear%d" % index
		button.text = ""
		button.icon = null
		UI.picture(button,app.icon(C.item_icon(hero,index)),Rect2(22,7,48,48))
		var dagger := hero == C.ASSASSIN and index < 2
		var color: Color = (UI.TEXT if dagger else UI.DIM) if item == null else C.RARITY_COLORS[item.q]
		UI.strong(UI.label(button,C.slot_name(hero,index),Rect2(2,61,88,20),11 if dagger else 14,color,HORIZONTAL_ALIGNMENT_CENTER))
		if item != null:
			UI.strong(UI.label(button,"✓",Rect2(5,2,22,23),19,C.COLORS.health))
			UI.strong(UI.label(button,"+%d" % item.power,Rect2(29,3,57,17),13,color,HORIZONTAL_ALIGNMENT_RIGHT))

func more_stats(show_more: bool) -> void:
	advanced = show_more
	refresh(true)

func draw_advanced(hero: int) -> void:
	UI.banner(content,Rect2(10,44,600,28))
	UI.heading(content,"ХАРАКТЕРИСТИКИ",Rect2(22,44,396,28),18,HORIZONTAL_ALIGNMENT_LEFT)
	UI.plate(content,Rect2(10,78,600,116),Color("#321623d9"))
	UI.plate(content,Rect2(19,86,75,100),UI.INK,UI.BORDER)
	UI.picture(content,app.icon(C.PORTRAITS[hero]),Rect2(21,88,71,96),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	UI.heading(content,C.HEROES[hero],Rect2(111,88,485,32),25,HORIZONTAL_ALIGNMENT_LEFT)
	var role := UI.strong(UI.label(content,C.HERO_CLASSES[hero],Rect2(112,126,320,25),18,C.HERO_COLORS[hero]))
	role.name = "SquadClass"
	var reach := UI.strong(UI.label(content,"Дальность · %d ед." % int(C.ATTACK_RANGES[hero]),Rect2(390,126,207,25),16,C.COLORS.speed,HORIZONTAL_ALIGNMENT_RIGHT))
	reach.name = "AttackRange"
	UI.label(content,"Уровень %d · XP %d / %d" % [game.hero_level(hero),game.experience(hero),game.need_xp(hero)],Rect2(112,154,254,24),16,UI.TEXT)
	var bonus: float = game.catchup_multiplier(hero)
	if bonus > 1:
		UI.label(content,"Догоняющий опыт · +%d%%" % roundi((bonus-1)*100),Rect2(366,154,230,24),14,C.COLORS.magic)
	UI.button(content,"К экипировке",Rect2(458,47,142,22),func(): more_stats(false),13)
	var stats: Dictionary = game.stats(hero)
	var rows: Array = [[metric_name("damage",hero),stat_value("damage",stats.damage),tint("damage",hero)],
		["Здоровье",health_text(hero),C.HERO_COLORS[hero]],["Броня",stat_value("armor",stats.armor),C.COLORS.armor],
		["Автоатак в секунду","%.2f" % [stats.speed,1/2.4,stats.speed/1.9,stats.speed][hero],C.COLORS.speed],["Критический шанс",stat_value("crit",stats.crit) if hero != 1 else "—",C.COLORS.crit],
		["Сопротивление",stat_value("res",stats.res),C.COLORS.res],["Очки талантов",str(game.points(hero)),UI.GOLD]]
	if hero == 0:
		var dps: float = stats.damage*stats.speed*(1+stats.crit*.7)*(1+.35*game.s.skills[0]/3.0+.55*game.s.skills[3]/5.0)
		rows.append_array([["Средний DPS","%.1f" % dps,C.COLORS.damage],["Критический урон","170%",C.COLORS.crit],
			["Снижение урона",stat_value("res",stats.dr),C.COLORS.armor],["Регенерация / сек.","%.1f" % stats.regen,C.COLORS.health],
			["Вампиризм",stat_value("res",stats.leech),C.COLORS.health],["Шанс предмета",stat_value("res",stats.drop),C.COLORS.res],
			["Бонус золота","%+.1f%%" % ((game.gold_multiplier()-1)*100),C.COLORS.gold],
			["Множитель редкости","%.2f×" % game.rarity_multiplier(),C.COLORS.res],
			["Победы всего",str(game.s.total),UI.GOLD]])
	elif hero == 1:
		rows.append_array([["Исцеление","%.1f" % game.priest_healing(),C.COLORS.health],
			["Священный свет","%.1f" % (stats.damage*1.6*(1+.15*game.s.priestSkills[7])),C.COLORS.magic],
			["Бонус благословения","+%d%%" % (25+3*game.s.priestSkills[3]),C.COLORS.damage],
			["Сокращение КД","%d%%" % (4*game.s.priestSkills[4]),C.COLORS.speed],
			["Регенерация / сек.","%.1f" % (stats.health*.003),C.COLORS.health]])
	elif hero == C.GUNNER:
		rows.append_array([["Урон автоатаки","%.1f" % (stats.damage*.85*(1+.10*game.s.gunnerSkills[4])),C.COLORS.damage],
			["Осадный залп · цель 1","%.1f" % (stats.damage*2.2*(1+.15*game.s.gunnerSkills[5])),C.COLORS.damage],
			["Шквал · цель 1","%.1f" % (stats.damage*2.7*(1+.12*game.s.gunnerSkills[6])),C.COLORS.damage],
			["Бронебойный","%.1f" % (stats.damage*3.1*(1+.15*game.s.gunnerSkills[7])),C.COLORS.damage],
			["Сокращение КД","%d%%" % (4*game.s.gunnerSkills[3]),C.COLORS.speed],
			["Регенерация / сек.","%.1f" % (stats.health*.002),C.COLORS.health]])
	else:
		var talents: Array = game.s.assassinSkills
		rows.append_array([["Уклонение",stat_value("dodge",stats.dodge),C.COLORS.dodge],
			["Бонус «Уворота»","+"+stat_value("dodge",game.assassin_dodge_bonus()),C.COLORS.dodge],
			["Шаг сквозь тень · удар","%.1f" % (stats.damage*2.35),C.COLORS.damage],
			["Время в тылу","%.2f с" % (4+.35*talents[5]),C.COLORS.dodge],
			["Круговой удар · цель 1","%.1f" % (stats.damage*1.45*(1+.12*talents[6])),C.COLORS.damage],
			["Круговой удар · цель 2","%.1f" % (stats.damage*1.05*(1+.12*talents[6])),C.COLORS.damage],
			["Сокращение КД","%d%%" % (4*talents[4]),C.COLORS.speed]])
	for column in range(2):
		var x := 10+column*304
		UI.plate(content,Rect2(x,203,296,319),UI.SOFT_INK)
		for row_index in range(8):
			var i := column*8+row_index
			var y := 209+row_index*39
			UI.plate(content,Rect2(x+5,y,286,34),Color("#281723c3") if row_index%2 == 0 else Color("#21131dd2"),Color("#604035"))
			if i >= rows.size():
				continue
			var row: Array = rows[i]
			UI.label(content,row[0],Rect2(x+12,y,194,34),15)
			var label := UI.strong(UI.label(content,row[1],Rect2(x+203,y,80,34),16,row[2],HORIZONTAL_ALIGNMENT_RIGHT))
			if i == 1:
				hero_health = label

func open_slot(index: int) -> void:
	slot_return = page
	slot = index
	choice = ""
	candidates_page = 0
	refresh(true)

func close_slot() -> void:
	slot = -1
	page = slot_return
	refresh(true)

func draw_slot() -> void:
	var hero: int = game.selected
	head("%s  /  %s" % [C.SHORT[hero],C.slot_name(hero,slot)])
	UI.button(content,"Назад",Rect2(518,7,82,23),close_slot,13)
	var old: Variant = game.gear(hero)[slot]
	var items: Array = game.s.bag.filter(func(item): return item.slot == slot and game.compatible(item,hero))
	items.sort_custom(func(a,b): return a.power > b.power if a.power != b.power else a.q > b.q)
	var chosen: Variant = old
	var maximum_page := maxi(0,ceili(items.size()/18.0)-1)
	candidates_page = mini(candidates_page,maximum_page)
	for i in range(items.size()):
		if items[i].id == choice:
			chosen = items[i]
			break
	UI.plate(content,Rect2(9,42,299,480),UI.INK)
	UI.plate(content,Rect2(316,42,294,480),UI.INK)
	UI.banner(content,Rect2(16,49,285,30))
	UI.heading(content,"ПРЕДМЕТЫ ИЗ СУМКИ",Rect2(17,49,283,30),15)
	UI.banner(content,Rect2(323,49,280,30))
	UI.heading(content,"ХАРАКТЕРИСТИКИ",Rect2(323,49,280,30),15)
	if items.is_empty():
		UI.label(content,"Сумка пуста для этого слота",Rect2(17,94,283,27),15,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)
	for i in range(candidates_page*18,mini(items.size(),candidates_page*18+18)):
		var item: Dictionary = items[i]
		var pos := i%18
		var button := tile(item,hero,slot,Rect2(20+pos%4*72,92+floori(pos/4.0)*74,65,66),func(): choose_item(item.id))
		button.name = "Candidate%d" % pos
		if chosen == item:
			button.add_theme_stylebox_override("normal",UI.box(UI.WINE,UI.GOLD,2))
	if maximum_page > 0:
		UI.button(content,"‹",Rect2(17,477,42,34),func(): slot_page(-1)).disabled = candidates_page == 0
		UI.button(content,"›",Rect2(98,477,42,34),func(): slot_page(1)).disabled = candidates_page == maximum_page
		UI.label(content,"%d/%d" % [candidates_page+1,maximum_page+1],Rect2(60,477,37,34),14,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)
	if old != null:
		var remove := UI.button(content,"Снять",Rect2(204,477,94,34),unequip,15)
		remove.disabled = game.used() >= game.capacity()
		remove.tooltip_text = "Сумка заполнена" if remove.disabled else "Переложить предмет в сумку"
	if chosen != null:
		var details := ItemCard.make(item_card_data(chosen,hero),272,365)
		UI.put(content,details,Rect2(327,91,272,365))
		details.name = "ItemDetails"
		if chosen != old:
			var apply := UI.button(content,"Экипировать",Rect2(327,477,272,34),func(): equip_choice(chosen.id,hero),15)
			apply.name = "Equip"
	else:
		UI.label(content,"Слот пуст",Rect2(328,94,274,27),15,UI.DIM)

func slot_page(offset: int) -> void:
	candidates_page += offset
	refresh(true)

func choose_item(id: String) -> void:
	choice = id
	refresh(true)

func equip_choice(id: String, hero: int) -> void:
	var old: Variant = game.gear(hero)[slot]
	for item in game.s.bag:
		if item.id == id and old != null and item.power < old.power:
			ask("Этот предмет слабее. Всё равно надеть?",func(): equip_now(id,hero))
			return
	equip_now(id,hero)

func equip_now(id: String, hero: int) -> void:
	if game.equip(id,hero):
		choice = ""
		app.commit()

func unequip() -> void:
	if game.unequip(game.selected,slot):
		app.commit()

func draw_talents() -> void:
	var hero: int = game.selected
	UI.banner(content,Rect2(13,12,594,38))
	UI.heading(content,"Т А Л А Н Т Ы",Rect2(13,12,594,38),22)
	hero_picker(58,false,false)
	for visual_row in range(3):
		var level := 2-visual_row
		var y := 102+visual_row*122
		var row: Array = C.TIERS[level]
		var unlocked := true
		for past in range(level):
			var total := 0
			for index in C.TIERS[past]:
				total += game.rank(hero,index)
			unlocked = unlocked and total >= 5
		var panel := UI.plate(content,Rect2(13,y,594,109),UI.SOFT_INK)
		panel.add_theme_stylebox_override("panel",UI.gradient_box(Color("#451725e3"),Color("#21111bd9"),Color("#896344")))
		UI.label(content,["I","II","III"][level],Rect2(25,y+27,96,31),17,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
		if level > 0:
			UI.label(content,"◆" if unlocked else "·",Rect2(25,y+56,96,22),13,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
		var left := 148 + (148 if row.size() == 2 else 0)/2.0
		for i in range(row.size()):
			var index: int = row[i]
			var data: Array = C.TALENTS[hero][index]
			var file: String = ["newtalent%d" % index,C.PRIEST_ICONS[index],"gunner_icon%d" % index,C.ASSASSIN_ICONS[index]][hero]
			var button: Button = app.tip_button("",Rect2(left+i*145,y+6,137,92),func(): buy_talent(index),content)
			button.name = "Talent%d" % index
			var price: int = game.talent_price(hero,index)
			button.disabled = not game.can_rank(hero,index) or game.s.gold < price
			button.add_theme_stylebox_override("normal",UI.box(Color("#2c1825"),UI.BORDER))
			button.add_theme_stylebox_override("disabled",UI.box(Color("#271820"),Color("#745637")))
			UI.plate(button,Rect2(47,6,43,43),UI.INK,UI.GOLD)
			UI.picture(button,app.icon(file),Rect2(49,8,39,39))
			var tint := UI.TEXT if not button.disabled else UI.DIM
			UI.strong(UI.label(button,data[0],Rect2(3,50,131,20),14,tint,HORIZONTAL_ALIGNMENT_CENTER))
			var level_label := "%d/5" % game.rank(hero,index)
			if game.rank(hero,index) < 5:
				level_label += " · %d з." % price
			UI.strong(UI.label(button,level_label,Rect2(3,69,131,18),13,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
			if not unlocked:
				button.modulate = Color("#a2938c")
			button.tooltip_text = data[0]
			button.tip = "[b]%s[/b]\n%s" % [data[0],UI.description(data[1],C.COLORS[data[2]])]
			if level > 0:
				button.tip += "\nДля открытия нужно 5 рангов в каждом предыдущем ряду."
		if visual_row < 2:
			UI.label(content,"▲  │  ▲",Rect2(254,y+105,110,19),15,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	UI.plate(content,Rect2(13,471,594,53),UI.SOFT_INK)
	var reset_price: int = game.respec_price(hero)
	UI.button(content,"Сброс (%d зол.)" % reset_price,Rect2(20,478,245,39),respec,15,app.icon("ui_legacy")).disabled = game.s.gold < reset_price
	UI.strong(UI.label(content,"Свободные очки",Rect2(337,478,183,39),16,UI.GOLD,HORIZONTAL_ALIGNMENT_RIGHT))
	UI.banner(content,Rect2(532,477,67,41))
	var points := UI.heading(content,str(game.points(hero)),Rect2(535,477,61,41),25)
	points.name = "TalentPoints"

func buy_talent(index: int) -> void:
	if game.buy_talent(game.selected,index):
		app.commit()

func respec() -> void:
	if game.respec(game.selected):
		app.commit()

func draw_bag() -> void:
	head("СОКРОВИЩНИЦА")
	for i in range(2):
		var tab := UI.button(content,["Сумка","Журнал"][i],Rect2(10+i*302,38,298,31),func(): set_log(i == 1),16,app.icon(["item6","ui_legacy"][i]))
		tab.name = "LogTab" if i == 1 else "BagTab"
		tab.toggle_mode = true
		tab.set_pressed_no_signal(bag_log == (i == 1))
	if bag_log:
		draw_log()
		return
	var amount: int = game.used()
	var capacity: int = game.capacity()
	bag_tab = clampi(bag_tab,0,game.bag_tabs()-1)
	var full := amount >= capacity
	var summary := "%d / %d ячеек" % [amount,capacity]
	if selling:
		summary += " · Отмечено: %d" % sale_selection.size()
	elif full:
		summary += " · СУМКА ПОЛНА"
	UI.strong(UI.label(content,summary,Rect2(195,69,410,22),15,C.COLORS.damage if full else UI.DIM,HORIZONTAL_ALIGNMENT_RIGHT))
	for tab in range(game.BAG_TAB_LIMIT):
		var button := UI.button(content,["I","II","III"][tab],Rect2(14+tab*52,70,46,20),func(): select_bag_tab(tab),13)
		button.name = "InventoryTab%d" % tab
		button.toggle_mode = true
		button.set_pressed_no_signal(tab == bag_tab)
		button.disabled = tab >= game.bag_tabs()
		button.tooltip_text = "Открывается в Наследии → Сумка" if button.disabled else "Вкладка сумки · 70 ячеек"
		button.set_drag_forwarding(func(_position): return null,
			func(_position,data): return tab != bag_tab and can_drop_bag_item(data,first_free_tab_cell(tab)),
			func(_position,data):
				var destination := first_free_tab_cell(tab)
				if can_drop_bag_item(data,destination):
					bag_tab = tab
					drop_bag_item(data,destination))
	var seal_position: int = game.seal_cell()
	var cells: Dictionary = game.bag_cells()
	for slot_index in range(game.BAG_TAB_SIZE):
		var index: int = bag_tab*game.BAG_TAB_SIZE+slot_index
		var area := Rect2(14+slot_index%10*60,92+floori(slot_index/10.0)*53,BAG_CELL_SIZE,BAG_CELL_SIZE)
		if index == seal_position:
			draw_bag_seal(area,index)
		elif cells.has(index):
			draw_bag_item(cells[index],area,index)
		else:
			var color := Color("#3d2c37") if index >= capacity else Color("#735643")
			var cell := UI.plate(content,area,UI.SOFT_INK,color)
			cell.name = "EmptyBag%d" % index
			if index >= capacity:
				UI.label(content,"🔒",area,17,Color("#907a66"),HORIZONTAL_ALIGNMENT_CENTER)
			else:
				cell.mouse_filter = Control.MOUSE_FILTER_STOP
				add_bag_drag(cell,index,"","",null)
	var auto_button := UI.button(content,"Автоэкипировка %s · %s" % ["вкл." if game.s.auto else "выкл.",C.SHORT[game.selected]],Rect2(10,469,388,27),toggle_auto,15,app.icon("item0"))
	auto_button.name = "AutoEquip"
	var mode := UI.button(content,"Готово" if selling else "Выбрать на продажу",Rect2(403,469,203,27),toggle_sale_mode,15)
	mode.name = "SaleMode"
	var sell_selected := UI.button(content,"Продать выбранное (%d)" % sale_selection.size(),Rect2(10,502,289,27),sell_marked,15,app.icon("coin"))
	sell_selected.disabled = sale_selection.is_empty()
	sell_selected.name = "SellSelected"
	var quick := UI.button(content,"Быстрая продажа",Rect2(307,502,299,27),sell_bag,15,app.icon("coin"))
	quick.disabled = game.s.bag.is_empty()
	quick.name = "QuickSell"
	quick.tooltip_text = "Продаёт все предметы из сумки после подтверждения. Не затрагивает снаряжение и печати."

func select_bag_tab(index: int) -> void:
	bag_tab = index
	refresh(true)

func first_free_tab_cell(tab: int) -> int:
	var cells: Dictionary = game.bag_cells()
	var reserved: int = game.seal_cell()
	for destination in range(tab*game.BAG_TAB_SIZE,mini((tab+1)*game.BAG_TAB_SIZE,game.capacity())):
		if not cells.has(destination) and destination != reserved:
			return destination
	return -1

func make_bag_cell(area: Rect2, color: Color) -> Panel:
	var cell := InventoryCell.new()
	cell.clip_contents = true
	cell.mouse_filter = Control.MOUSE_FILTER_STOP
	cell.add_theme_stylebox_override("panel",UI.box(UI.INK,color,3))
	UI.put(content,cell,area)
	return cell

func draw_bag_item(item: Dictionary, area: Rect2, index: int) -> void:
	var hero := item_hero(item,game.selected)
	var color: Color = C.RARITY_COLORS[item.q]
	var cell = make_bag_cell(area,color)
	cell.name = "Bag%d" % index
	cell.tooltip_text = item.name
	cell.card_data = item_card_data(item,hero)
	cell.allow_sale = selling
	if selling:
		cell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cell.sale_pressed.connect(func(): toggle_sale_item(item.id))
	else:
		cell.mouse_default_cursor_shape = Control.CURSOR_DRAG
	var art: Texture2D = app.icon(C.item_icon(hero,item.slot))
	var width := area.size.x-6
	UI.picture(cell,art,Rect2(Vector2(3,3),area.size-Vector2(6,6)),TextureRect.STRETCH_KEEP_ASPECT_COVERED).name = "ItemArt"
	if sale_selection.has(item.id):
		var tint := UI.plate(cell,Rect2(Vector2.ZERO,area.size),Color("#b33a368f"),Color("#ffac77"))
		tint.name = "SaleOverlay"
		tint.add_theme_stylebox_override("panel",UI.box(Color("#b33a368f"),Color("#ffac77"),2))
		UI.plate(cell,Rect2(3,3,width,15),Color("#4a1515df"),Color.TRANSPARENT,0)
		UI.strong(UI.label(cell,"ПРОДАЖА",Rect2(3,3,width,15),10,Color("#fff0bc"),HORIZONTAL_ALIGNMENT_CENTER))
	UI.plate(cell,Rect2(3,33,width,16),Color("#160e19d6"),Color.TRANSPARENT,0)
	UI.strong(UI.label(cell,"+%d" % item.power,Rect2(4,33,width-4,17),13,color,HORIZONTAL_ALIGNMENT_RIGHT))
	add_bag_drag(cell,index,"item",item.id,art)

func draw_bag_seal(area: Rect2, index: int) -> void:
	if seal_art == null:
		seal_art = AtlasTexture.new()
		seal_art.atlas = app.icon("seal")
		seal_art.region = Rect2(7,1,34,46)
		seal_art.filter_clip = true
	var cell = make_bag_cell(area,UI.GOLD)
	cell.name = "SealCell"
	cell.tooltip_text = "Печать призыва"
	cell.tip = "[b]Печать призыва Пустого короля[/b]\nКоличество: %d\nРасходуется при вызове босса на десятом этапе." % game.s.seals
	var width := area.size.x-4
	UI.picture(cell,seal_art,Rect2(2,2,width,40)).name = "SealArt"
	UI.plate(cell,Rect2(2,37,width,13),Color("#231421ed"),Color.TRANSPARENT)
	UI.strong(UI.label(cell,"Печать ×%d" % game.s.seals,Rect2(2,36,width,15),10,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	cell.mouse_default_cursor_shape = Control.CURSOR_DRAG
	add_bag_drag(cell,index,"seal","",seal_art)

func add_bag_drag(control: Control, cell: int, kind: String, id: String, art: Texture2D) -> void:
	control.set_drag_forwarding(
		func(_position): return drag_bag_item(control,cell,kind,id,art),
		func(_position,data): return can_drop_bag_item(data,cell),
		func(_position,data): drop_bag_item(data,cell)
	)

func drag_bag_item(control: Control, cell: int, kind: String, id: String, art: Texture2D) -> Variant:
	if kind.is_empty():
		return null
	var preview := TextureRect.new()
	preview.texture = art
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.size = Vector2(47,47)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	control.set_drag_preview(preview)
	return {"kind":kind,"bag_item":id,"cell":cell}

func can_drop_bag_item(data: Variant, cell: int) -> bool:
	return data is Dictionary and data.get("kind") in ["item","seal"] and data.get("cell") != cell and cell >= 0 and cell < game.capacity()

func drop_bag_item(data: Variant, cell: int) -> void:
	if not can_drop_bag_item(data,cell):
		return
	var moved: bool = game.move_seals(cell) if data.kind == "seal" else game.move_bag_item(data.bag_item,cell)
	if moved:
		app.call_deferred("commit")

func clean_sale_selection() -> void:
	var keep := {}
	for item in game.s.bag:
		if sale_selection.has(item.id):
			keep[item.id] = true
	sale_selection = keep

func draw_log() -> void:
	const ROWS := 14
	var maximum_page := maxi(0,ceili(game.s.logs.size()/float(ROWS))-1)
	log_page = mini(log_page,maximum_page)
	for line in range(ROWS):
		var i := log_page*ROWS+line
		var y := 77+line*29
		UI.plate(content,Rect2(10,y,600,28),Color("#271623be") if line%2 == 0 else UI.SOFT_INK,Color("#604035"))
		if i < game.s.logs.size():
			UI.label(content,"›  "+game.s.logs[i],Rect2(19,y,580,28),15)
	UI.button(content,"‹",Rect2(456,495,42,29),func(): change_log(-1)).disabled = log_page == 0
	UI.button(content,"›",Rect2(567,495,42,29),func(): change_log(1)).disabled = log_page >= maximum_page
	UI.label(content,"%d / %d" % [log_page+1,maximum_page+1],Rect2(500,495,65,29),14,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)

func change_log(offset: int) -> void:
	log_page += offset
	refresh(true)

func set_log(show_log: bool) -> void:
	bag_log = show_log
	log_page = 0
	refresh(true)

func toggle_sale_item(id: String) -> void:
	if sale_selection.has(id):
		sale_selection.erase(id)
	else:
		sale_selection[id] = true
	refresh(true)

func toggle_auto() -> void:
	game.toggle_auto()
	app.commit()

func sell_bag() -> void:
	open_sale(game.s.bag.map(func(item): return item.id),true)

func toggle_sale_mode() -> void:
	selling = not selling
	refresh(true)

func sell_marked() -> void:
	clean_sale_selection()
	if not sale_selection.is_empty():
		open_sale(sale_selection.keys(),false)

func open_sale(ids: Array, whole_bag: bool) -> void:
	var items: Array = game.s.bag.filter(func(item): return item.id in ids)
	if items.is_empty():
		close_detail_popup()
		return
	var available_ids := items.map(func(item): return item.id)
	var amount := 0
	for item in items:
		amount += game.sale_price(item)
	var frame := detail_frame("БЫСТРАЯ ПРОДАЖА" if whole_bag else "ПРОДАЖА ПРЕДМЕТОВ",309,true)
	frame.name = "SaleConfirmation"
	UI.label(frame,"Предметы со всех вкладок сумки" if whole_bag else "Отмеченные предметы из сумки",Rect2(29,66,472,26),17,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	var summary := UI.plate(frame,Rect2(50,108,430,103),UI.INK,UI.BORDER,2)
	summary.add_theme_stylebox_override("panel",UI.gradient_box(Color("#462632"),Color("#1a131d"),UI.BORDER,2))
	UI.label(summary,"К ПРОДАЖЕ",Rect2(2,9,210,25),13,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)
	UI.heading(summary,str(items.size()),Rect2(3,37,206,45),32)
	UI.plate(summary,Rect2(214,17,2,68),Color("#8b6045"),Color.TRANSPARENT,0)
	UI.label(summary,"К ПОЛУЧЕНИЮ",Rect2(220,9,202,25),13,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)
	UI.heading(summary,"%d зол." % amount,Rect2(219,37,205,45),29).name = "SaleTotal"
	for x in [46,480]:
		UI.label(frame,"◆",Rect2(x-10,222,22,18),13,UI.BORDER,HORIZONTAL_ALIGNMENT_CENTER)
	var cancel := UI.button(frame,"Отмена",Rect2(61,249,194,41),close_detail_popup,17)
	cancel.name = "CancelSale"
	var accept := UI.button(frame,"Продать",Rect2(275,249,194,41),func(): confirm_sale(available_ids,amount,whole_bag),17)
	accept.name = "ConfirmSale"
	cancel.grab_focus()

func confirm_sale(ids: Array, expected: int, whole_bag: bool) -> void:
	var items: Array = game.s.bag.filter(func(item): return item.id in ids)
	var amount := 0
	for item in items:
		amount += game.sale_price(item)
	if items.size() != ids.size() or amount != expected:
		open_sale(ids,whole_bag)
		return
	if not ids.is_empty():
		game.sell_bag(ids)
		sale_selection.clear()
	close_detail_popup()
	app.commit()

func route(points: PackedVector2Array, color: Color, width: float) -> void:
	var line := Line2D.new()
	line.points = points
	line.default_color = color
	line.width = width
	line.antialiased = true
	content.add_child(line)

func draw_map() -> void:
	head("КАРТА")
	UI.plate(content,MAP_IMAGE.grow(1),UI.INK,UI.GOLD)
	var map_art := UI.picture(content,app.icon("worldmap"),MAP_IMAGE)
	map_art.name = "WorldMapArt"
	if game.s.hardcore:
		map_art.modulate = Color("#d7aeb7")
		var corruption := UI.shade(content,MAP_IMAGE,HardcoreMap)
		corruption.name = "HardcoreCorruption"
	var title_width := 334 if game.s.hardcore else 257
	UI.plate(content,Rect2(17,41,title_width,23),Color("#24121dcc"))
	UI.heading(content,"ХАРДКОР  ◆  ОСКВЕРНЁННЫЕ ЗЕМЛИ" if game.s.hardcore else "Земли Железной короны",Rect2(24,41,title_width-14,23),14 if game.s.hardcore else 15,HORIZONTAL_ALIGNMENT_LEFT)
	var points := PackedVector2Array()
	for coordinate in C.MAP_XY:
		points.append(MAP_IMAGE.position+coordinate*MAP_IMAGE.size)
	route(points,Color("#552035") if game.s.hardcore else Color("#5f3928"),6)
	route(points,Color("#ff846f") if game.s.hardcore else Color("#e9ca8d"),2)
	map_buttons.clear()
	for i in range(10):
		var marker_size := Vector2(57,48) if i == 9 else Vector2(46,45)
		var button := UI.button(content,"",Rect2(points[i]-marker_size*.5,marker_size),func(): preview_zone(i),13)
		var locked: bool = i > game.s.frontier
		button.name = "Zone%d" % i
		for style in ["normal","hover","pressed"]:
			button.add_theme_stylebox_override(style,StyleBoxEmpty.new())
		var marker := Marker.new()
		marker.name = "Crown" if i == 9 else "Medallion"
		marker.crown = i == 9
		marker.hardcore = game.s.hardcore
		marker.highlighted = viewed == i or game.s.stage == i
		marker.cleared = game.s.cleared[i]
		marker.locked = locked
		UI.put(button,marker,Rect2(Vector2.ZERO,marker_size))
		button.mouse_entered.connect(func(): marker.modulate = Color(1.25,1.25,1.25))
		button.mouse_exited.connect(func(): marker.modulate = Color.WHITE)
		if i < 9:
			UI.strong(UI.label(button,str(i+1),Rect2(2,1,marker_size.x-4,marker_size.y-3),19,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER))
		button.tooltip_text = C.ZONES[i] + (" · закрыто" if locked else "")
		map_buttons.append(button)
	difficulty = UI.button(content,("Хардкор" if game.s.hardcore else "Обычная") + "  ▾",Rect2(448,404,157,24),toggle_difficulty,12)
	difficulty.name = "Difficulty"
	if game.s.hardcore:
		difficulty.add_theme_stylebox_override("normal",UI.gradient_box(Color("#a93432"),Color("#3c101d"),Color("#ff9d6d"),3))
	difficulty.tooltip_text = "У сложностей отдельный прогресс карты."
	UI.plate(content,Rect2(9,439,602,83),UI.INK)
	var preview: Texture2D = app.icon("bg0")
	if viewed >= 2:
		var thumbnail := AtlasTexture.new()
		thumbnail.atlas = app.icon("biomes")
		thumbnail.region = C.biome_region(viewed,thumbnail.atlas.get_size())
		preview = thumbnail
	UI.picture(content,preview,Rect2(15,446,68,69),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	UI.label(content,"%d. %s" % [viewed+1,C.ZONES[viewed]],Rect2(90,451,228,25),15,UI.GOLD)
	UI.label(content,"Босс · "+C.BOSSES[viewed],Rect2(90,479,228,24),13,UI.DIM)
	var disabled: bool = viewed > game.s.frontier or viewed == game.s.stage
	var caption := "Отправиться"
	if viewed == game.s.stage:
		caption = "Вы уже здесь"
	elif viewed > game.s.frontier:
		caption = "Локация закрыта"
	elif game.s.cleared[viewed]:
		caption = "Вернуться · пройдено"
	travel_button = UI.button(content,caption,Rect2(323,447,135,31),travel,12)
	travel_button.name = "Travel"
	travel_button.disabled = disabled
	var loot_button := UI.button(content,"Лут",Rect2(323,483,135,31),show_loot,15,app.icon("item6"))
	loot_button.name = "ZoneLoot"
	loot_button.tooltip_text = "Шансы добычи в выбранной локации"
	var save := UI.button(content,"Сохранить",Rect2(465,447,139,31),manual_save,13)
	save.name = "Save"
	var transfers := UI.button(content,"Файлы сохранения",Rect2(465,483,139,31),open_transfers,13)
	transfers.name = "SaveFiles"
	if difficulty_open:
		UI.plate(content,Rect2(448,352,157,51),UI.INK,UI.GOLD)
		var normal := UI.button(content,"Обычная",Rect2(451,355,151,21),func(): switch_difficulty(0),12)
		normal.name = "NormalOption"
		var hard := UI.button(content,"Хардкор" if game.s.hardcoreUnlocked else "Хардкор · закрыт",Rect2(451,378,151,21),func(): switch_difficulty(1),12)
		hard.name = "HardcoreOption"
		hard.disabled = not game.s.hardcoreUnlocked

func toggle_difficulty() -> void:
	difficulty_open = not difficulty_open
	refresh(true)

func preview_zone(index: int) -> void:
	difficulty_open = false
	viewed = index
	refresh(true)

func detail_frame(title: String, height: int, centered := false) -> Panel:
	close_detail_popup()
	detail_popup = UI.plate(self,Rect2(0,0,620,GEAR_HEIGHT),Color("#100713dc"),Color.TRANSPARENT,0)
	detail_popup.name = "DetailPopup"
	detail_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	detail_popup.z_index = 5
	var frame := UI.plate(detail_popup,Rect2(45,(GEAR_HEIGHT-height)*.5,530,height),UI.PANEL,UI.GOLD,3)
	UI.shade(frame,Rect2(3,3,524,height-6),PanelFog)
	UI.banner(frame,Rect2(10,10,510,43))
	UI.heading(frame,title,Rect2(29,10,472 if centered else 439,43),22,HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT)
	var close := UI.button(frame,"×",Rect2(478,16,34,31),close_detail_popup,20)
	close.name = "CloseDetail"
	close.grab_focus()
	return frame

func close_detail_popup() -> void:
	if is_instance_valid(detail_popup):
		var old := detail_popup
		detail_popup = null
		remove_child(old)
		old.queue_free()

func _unhandled_key_input(event: InputEvent) -> void:
	if is_instance_valid(detail_popup) and event.is_action_pressed("ui_cancel"):
		close_detail_popup()
		get_viewport().set_input_as_handled()

func odds_text(chance: float, format := "%.2f") -> String:
	var percent := (format % (chance*100)).rstrip("0").rstrip(".")
	return percent.replace(".",",")+" %"

func show_loot(expanded := -1) -> void:
	var frame := detail_frame("Добыча · "+C.ZONES[viewed],500 if expanded >= 0 else 278)
	frame.position.y = 17
	frame.name = "LootTable"
	var mode := "Хардкор" if game.s.hardcore else "Обычная"
	UI.label(frame,mode+"  ·  Шанс за одного поверженного врага",Rect2(21,59,490,28),15,UI.DIM)
	UI.plate(frame,Rect2(15,91,500,29),Color("#341927"),Color("#866244"))
	UI.strong(UI.label(frame,"Редкость",Rect2(27,91,155,29),14))
	UI.strong(UI.label(frame,"Мобы",Rect2(179,91,92,29),14,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER))
	UI.strong(UI.label(frame,"Босс",Rect2(277,91,92,29),14,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER))
	UI.strong(UI.label(frame,"Сила",Rect2(381,91,103,29),14,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER))
	for tier in range(3,-1,-1):
		var y := 125+(3-tier)*35
		var height := 31
		var color: Color = C.RARITY_COLORS[tier]
		var row := UI.button(frame,"",Rect2(15,y,500,height),func(): show_loot(-1 if expanded == tier else tier))
		row.name = "LootRarity%d" % tier
		row.add_theme_stylebox_override("normal",UI.box(Color("#241522").lerp(color,.18 if expanded == tier else .08),color.darkened(.30 if expanded == tier else .48)))
		row.add_theme_stylebox_override("hover",UI.box(Color("#241522").lerp(color,.24),color))
		UI.plate(row,Rect2(3,3,4,height-6),color,color,0)
		UI.strong(UI.label(row,C.RARITY[tier],Rect2(13,0,148,height),16,color))
		for column in range(2):
			var odds: float = game.loot_odds(column == 1,tier,viewed)
			var chance := UI.strong(UI.label(row,odds_text(odds),Rect2(164+98*column,0,92,height),18,color if odds > 0 else UI.DIM,HORIZONTAL_ALIGNMENT_CENTER))
			chance.name = "BossOdds" if column == 1 else "MobOdds"
		var power: Vector2i = game.item_power_bounds(viewed,tier)
		UI.label(row,"%d–%d" % [power.x,power.y],Rect2(366,0,103,height),15,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
		UI.label(row,"▾" if expanded == tier else "›",Rect2(465,0,29,height),19,color,HORIZONTAL_ALIGNMENT_CENTER)
		if expanded == tier:
			row.grab_focus()
	if expanded >= 0:
		draw_loot_items(frame,expanded)

func draw_loot_items(frame: Panel, tier: int) -> void:
	var color: Color = C.RARITY_COLORS[tier]
	UI.plate(frame,Rect2(15,270,500,214),UI.SOFT_INK,color.darkened(.42))
	UI.strong(UI.label(frame,"Предмет",Rect2(27,271,260,25),14,color))
	UI.strong(UI.label(frame,"С моба",Rect2(288,271,94,25),14,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER))
	UI.strong(UI.label(frame,"С босса",Rect2(388,271,100,25),14,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER))
	var scroll := ScrollContainer.new()
	scroll.name = "LootItems"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UI.put(frame,scroll,Rect2(21,298,487,180))
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation",2)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	for slot in range(C.EQUIPMENT_SLOTS):
		var count := C.HERO_IDS.size() if slot < C.WEAPON_SLOTS else 1
		for owner in range(count):
			var item := Panel.new()
			item.name = "Item%d_%d" % [slot,owner]
			item.custom_minimum_size = Vector2(466,33)
			item.mouse_filter = Control.MOUSE_FILTER_PASS
			item.add_theme_stylebox_override("panel",UI.box(Color("#2a1925"),color.darkened(.62),1))
			list.add_child(item)
			UI.picture(item,app.icon(C.item_icon(owner,slot)),Rect2(5,2,29,29))
			UI.label(item,C.item_name(owner,slot,tier),Rect2(42,0,216,33),15,color)
			for column in range(2):
				var chance: float = game.item_loot_odds(column == 1,tier,slot,viewed)
				var value := UI.strong(UI.label(item,odds_text(chance,"%.5f"),Rect2(267+100*column,0,94,33),14,UI.TEXT if chance > 0 else UI.DIM,HORIZONTAL_ALIGNMENT_CENTER))
				value.name = "BossOdds" if column == 1 else "MobOdds"

func travel() -> void:
	if game.travel_to(viewed):
		difficulty_open = false
		app.commit()

func switch_difficulty(index: int) -> void:
	difficulty_open = false
	if game.set_difficulty(index == 1):
		viewed = game.s.stage
		app.commit()
	else:
		refresh(true)

func draw_party() -> void:
	head("СОСТАВ ОТРЯДА  ·  %d / %d" % [C.PARTY_LIMIT-game.s.partySlots.count(-1),C.PARTY_LIMIT])
	for position in range(C.PARTY_LIMIT):
		var hero: int = game.s.partySlots[position]
		var x := 10+(C.PARTY_LIMIT-1-position)*201
		var locked: bool = position >= game.party_capacity()
		var color: Color = C.HERO_COLORS[hero] if hero >= 0 else UI.BORDER
		var box := UI.plate(content,Rect2(x,45,196,105),UI.SOFT_INK,color)
		UI.strong(UI.label(box,POSITION_NAMES[position],Rect2(7,6,182,23),14,color,HORIZONTAL_ALIGNMENT_CENTER))
		var title: String = "Открывается в Наследии" if locked else ("Пустое место" if hero < 0 else C.SHORT[hero]+" · Ур. %d" % game.hero_level(hero))
		var slot_button := UI.button(box,title,Rect2(7,33,182,59),func(): select_party_slot(position),15,app.icon(C.PORTRAITS[hero]) if hero >= 0 else null)
		slot_button.name = "PartySlot%d" % position
		slot_button.disabled = locked
		slot_button.add_theme_constant_override("icon_max_width",36)
	UI.label(content,"В бою герои подходят на дальность атаки. Нажми на место, чтобы изменить строй.",Rect2(12,154,596,23),14,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)
	roster_scroll = ScrollContainer.new()
	roster_scroll.name = "HeroRoster"
	roster_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UI.put(content,roster_scroll,Rect2(10,186,603,334))
	var roster := Control.new()
	roster.custom_minimum_size = Vector2(585,672)
	roster_scroll.add_child(roster)
	roster_scroll.set_deferred("scroll_vertical",roster_offset)
	for hero in range(C.HERO_IDS.size()+3):
		var x := hero%2*294
		var y := floori(hero/2.0)*170
		var card := UI.plate(roster,Rect2(x,y,289,162),UI.SOFT_INK,UI.BORDER)
		if hero >= C.HERO_IDS.size():
			card.name = "FutureHero%d" % (hero-C.HERO_IDS.size()+1)
			UI.heading(card,"?",Rect2(0,30,289,48),35)
			UI.label(card,"В разработке",Rect2(0,89,289,28),16,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)
			continue
		var recruited: bool = game.available(hero)
		var position: int = game.party_position(hero)
		var color: Color = C.HERO_COLORS[hero]
		card.add_theme_stylebox_override("panel",UI.box(UI.SOFT_INK,color if position >= 0 else UI.BORDER))
		var portrait := UI.picture(card,app.icon(C.PORTRAITS[hero]),Rect2(6,6,84,150),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		if not recruited:
			portrait.modulate = Color("#a298aa")
		UI.strong(UI.label(card,C.HEROES[hero],Rect2(96,13,187,25),16,UI.GOLD))
		UI.label(card,C.HERO_CLASSES[hero],Rect2(96,43,187,23),14,color)
		var status: String = "Наследие · ранг "+LEGACY_TIERS[hero]
		if recruited:
			status = "Ур. %d · %s" % [game.hero_level(hero),"место %d" % (position+1) if position >= 0 else "в резерве"]
		UI.label(card,status,Rect2(96,74,187,22),15,UI.DIM)
		var select := UI.button(card,"Выбрать",Rect2(96,111,90,35),func(): pick(hero),14)
		select.name = "SelectHero%d" % hero
		select.disabled = not recruited or game.selected == hero
		var inspect := UI.button(card,"Статы",Rect2(192,111,90,35),func(): open_hero_stats(hero),14)
		inspect.name = "StatsHero%d" % hero
		inspect.disabled = not game.active(hero)

func select_party_slot(position: int) -> void:
	var frame := detail_frame(POSITION_NAMES[position],385)
	frame.name = "PartyPicker"
	UI.label(frame,"Назначить героя на место %d" % (position+1),Rect2(23,61,478,30),16,UI.DIM)
	for hero in range(C.HERO_IDS.size()):
		var current: int = game.party_position(hero)
		var status: String = " · Наследие "+LEGACY_TIERS[hero]
		if game.available(hero):
			status = " · место %d" % (current+1) if current >= 0 else " · в резерве"
		var button := UI.button(frame,C.HEROES[hero]+status,Rect2(17,106+hero*51,496,45),func(): assign_slot(position,hero),16,app.icon(C.PORTRAITS[hero]))
		button.name = "AssignHero%d" % hero
		button.disabled = not game.available(hero) or current == position
		button.add_theme_constant_override("icon_max_width",32)
	var reserve := UI.button(frame,"Освободить место",Rect2(17,325,496,42),func(): assign_slot(position,-1),16)
	reserve.name = "EmptyPartySlot"
	reserve.disabled = game.s.partySlots[position] < 0 or game.s.partySlots.count(-1) >= C.PARTY_LIMIT-1

func assign_slot(position: int, hero: int) -> void:
	if game.assign_party(position,hero):
		close_detail_popup()
		app.commit()

func open_hero_stats(hero: int) -> void:
	if game.select_hero(hero):
		app.switch_page(0)
		more_stats(true)
		app.commit()

func draw_legacy() -> void:
	head("НАСЛЕДИЕ")
	var scroll := ScrollContainer.new()
	scroll.name = "LegacyScroll"
	legacy_scroll = scroll
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	scroll.follow_focus = true
	UI.put(content,scroll,Rect2(10,41,601,451))
	var scrollbar := scroll.get_v_scroll_bar()
	scrollbar.custom_minimum_size.x = 14
	scrollbar.add_theme_stylebox_override("scroll",UI.box(Color("#180f18"),UI.BORDER))
	scrollbar.add_theme_stylebox_override("grabber",UI.box(Color("#885838"),UI.GOLD,2))
	scrollbar.add_theme_stylebox_override("grabber_highlight",UI.box(Color("#a36d42"),UI.GOLD,2))
	scrollbar.add_theme_stylebox_override("grabber_pressed",UI.box(Color("#b9804c"),UI.GOLD,2))
	scrollbar.value_changed.connect(func(value): legacy_offset = roundi(value))
	var previous_offset := legacy_offset
	scroll.set_deferred("scroll_vertical",previous_offset)
	var grid := Control.new()
	grid.custom_minimum_size = Vector2(581,880)
	scroll.add_child(grid)
	for node_tier in range(LEGACY_TIERS.size()):
		var top := node_tier*220
		var row := UI.plate(grid,Rect2(0,top,581,208),UI.INK)
		row.add_theme_stylebox_override("panel",UI.gradient_box(Color("#381626"),UI.INK,UI.BORDER,2))
		UI.heading(row,"Ступень "+LEGACY_TIERS[node_tier],Rect2(10,13,561,31),23)
		var i := 0
		for key in C.LEGACY:
			var definition: Array = C.LEGACY[key]
			var current: int = game.legacy_rank(key,node_tier)
			var limit := C.legacy_limit(key,node_tier)
			var locked: bool = node_tier > 0 and game.legacy_rank(key,node_tier-1) < C.legacy_limit(key,node_tier-1)
			var button := UI.button(row,"",Rect2(8+i*114,57,108,108),func(): confirm_legacy(key,node_tier))
			button.name = "Legacy%s%d" % [key,node_tier]
			button.tooltip_text = "%s · %s\n%s" % [definition[0],LEGACY_TIERS[node_tier],C.legacy_effect(key,node_tier)]
			var color := Color("#725b64") if locked else Color(definition[7])
			button.add_theme_stylebox_override("normal",UI.gradient_box(Color("#39202d"),UI.INK,color,2))
			var emblem := UI.picture(button,app.icon(definition[6]),Rect2(30,8,48,48))
			if locked:
				emblem.modulate = Color("#a18190")
			UI.strong(UI.label(button,["Золото","Опыт","Добыча","Сумка","Отряд"][i],Rect2(3,61,102,19),16,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
			UI.label(button,"🔒  %d/%d" % [current,limit] if locked else "%d/%d" % [current,limit],Rect2(3,82,102,20),15,color,HORIZONTAL_ALIGNMENT_CENTER)
			i += 1
	UI.plate(content,Rect2(10,500,600,25),UI.INK)
	UI.label(content,"Колесо мыши или полоса справа · ступени I–IV",Rect2(18,500,584,25),14,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)

func confirm_legacy(key: String, tier: int) -> void:
	close_legacy_popup()
	var definition: Array = C.LEGACY[key]
	var rank: int = game.legacy_rank(key,tier)
	var limit := C.legacy_limit(key,tier)
	var price: int = game.legacy_price(key,tier)
	var message := "%s\nРанг %d / %d" % [C.legacy_effect(key,tier),rank,limit]
	if price >= 0:
		message += "\nЦена: %d золота." % price
		if game.s.gold < price:
			message += " Не хватает %d." % (price-game.s.gold)
	elif rank >= limit:
		message += "\nДостигнут максимальный ранг."
	else:
		message += "\nСначала полностью улучши предыдущую ступень."
	legacy_popup = UI.plate(self,Rect2(0,0,620,GEAR_HEIGHT),Color("#100913a9"),Color.TRANSPARENT)
	legacy_popup.name = "LegacyPopup"
	legacy_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	legacy_popup.z_index = 4
	var frame := UI.plate(legacy_popup,Rect2(67,131,486,264),UI.PANEL,UI.GOLD)
	frame.add_theme_stylebox_override("panel",UI.box(UI.PANEL,UI.GOLD,2))
	UI.banner(frame,Rect2(9,9,468,40))
	UI.heading(frame,"%s · %s" % [definition[0],LEGACY_TIERS[tier]],Rect2(15,9,456,40),21)
	UI.picture(frame,app.icon(definition[6]),Rect2(20,66,59,59))
	UI.text(frame,UI.safe(message),Rect2(94,66,367,125),18)
	var cancel := UI.button(frame,"Назад",Rect2(17,207,218,40),close_legacy_popup,17)
	cancel.name = "LegacyCancel"
	var buy := UI.button(frame,"Улучшить",Rect2(251,207,218,40),func(): buy_legacy(key,tier),17,app.icon("coin"))
	buy.name = "LegacyConfirm"
	buy.disabled = price < 0 or game.s.gold < price
	cancel.grab_focus()

func close_legacy_popup() -> void:
	if is_instance_valid(legacy_popup):
		remove_child(legacy_popup)
		legacy_popup.queue_free()
	legacy_popup = null

func buy_legacy(key: String, tier: int) -> void:
	if game.buy_legacy(key,tier):
		close_legacy_popup()
		app.commit()

func draw_debug() -> void:
	head("ДЕБАГ")
	UI.plate(content,Rect2(10,44,600,63),Color("#301b28"))
	UI.strong(UI.label(content,"Ур. %d  ·  Золото %d  ·  Печати %d  ·  Открыто областей %d" % [game.s.level,game.s.gold,game.s.seals,game.s.frontier+1],Rect2(20,46,580,59),17,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	UI.plate(content,Rect2(10,119,600,298),UI.INK)
	var items := [["Уровень +1","lv+"],["Золото +1000","gold+"],["Добавить предмет","item"],["Печать +1","seal"],["Открыть область","zone"],["Уровень −1","lv-"],["Золото −1000","gold-"],["Убрать предмет","item-"],["Вылечить отряд","heal"],["Очки талантов +1","point"]]
	for i in range(items.size()):
		var action: Array = items[i]
		var button := UI.button(content,action[0],Rect2(20+i%2*297,130+floori(i/2.0)*55,283,50),func(): debug_action(action[1]),16)
		button.name = "Debug%d" % i
	UI.button(content,"Сбросить весь прогресс",Rect2(10,479,250,42),func(): ask("Удалить весь игровой прогресс?",reset_game),15)

func draw_settings() -> void:
	head("НАСТРОЙКИ")
	UI.plate(content,Rect2(10,48,600,149),UI.INK)
	UI.heading(content,"Масштаб игры",Rect2(24,60,350,34),21,HORIZONTAL_ALIGNMENT_LEFT)
	var percent := UI.label(content,"%d%%" % app.zoom,Rect2(475,60,114,34),23,UI.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	var slider := HSlider.new()
	slider.name = "ZoomSlider"
	slider.min_value = app.MIN_ZOOM
	slider.max_value = app.MAX_ZOOM
	slider.step = 1
	slider.value = app.zoom
	slider.add_theme_stylebox_override("slider",UI.box(Color("#241521"),UI.BORDER,2))
	slider.add_theme_stylebox_override("grabber_area",UI.box(Color("#93603b"),UI.GOLD,1))
	slider.add_theme_stylebox_override("grabber_area_highlight",UI.box(Color("#bd804c"),UI.GOLD,1))
	UI.put(content,slider,Rect2(26,104,558,27))
	slider.value_changed.connect(func(value: float):
		app.set_zoom(roundi(value))
		percent.text = "%d%%" % app.zoom)
	UI.label(content,"Размер ограничен экраном.",Rect2(24,143,300,32),14,UI.DIM)
	var reset_zoom := UI.button(content,"По умолчанию",Rect2(421,143,164,34),func(): slider.value = app.DEFAULT_ZOOM,15)
	reset_zoom.name = "ZoomReset"
	UI.plate(content,Rect2(10,209,600,136),UI.INK)
	UI.heading(content,"Окно",Rect2(24,216,570,31),19,HORIZONTAL_ALIGNMENT_LEFT)
	setting_check("Поверх других окон","SettingPinned",253,app.pinned,func(_enabled): app.toggle_pin())
	var startup := setting_check("Запускать вместе с Windows","WindowsAutostart",294,app.autostart,func(_enabled): pass)
	startup.disabled = not app.supports_autostart()
	startup.tooltip_text = "Доступно в Windows-сборке игры." if startup.disabled else "Открывать игру при входе в Windows."
	startup.toggled.connect(func(enabled: bool):
		if not app.set_autostart(enabled):
			startup.set_pressed_no_signal(app.autostart)
			game.log_entry("Не удалось изменить автозапуск Windows")
			app.paint())
	UI.plate(content,Rect2(10,357,600,109),UI.INK)
	UI.heading(content,"Уведомления",Rect2(24,362,570,28),19,HORIZONTAL_ALIGNMENT_LEFT)
	setting_check("На поле боя","SettingBattleNotices",397,app.show_notices,func(enabled):
		app.show_notices = enabled
		app.save_window_preferences()
		app.paint(),260)
	var alerts := setting_check("На вкладках","SettingTabAlerts",397,app.show_tab_alerts,func(enabled):
		app.show_tab_alerts = enabled
		app.save_window_preferences()
		app.paint(),260)
	alerts.position.x = 309
	UI.button(content,"К снаряжению",Rect2(10,479,180,42),func(): app.switch_page(0),15)
	var debug_button := UI.button(content,"Дебаг",Rect2(430,479,180,42),func(): app.switch_page(6),15)
	debug_button.name = "OpenDebug"

func setting_check(text: String, id: String, y: int, enabled: bool, action: Callable, width := 555) -> CheckBox:
	if settings_ticks.is_empty():
		for selected in [false,true]:
			var image := Image.create_empty(18,18,false,Image.FORMAT_RGBA8)
			image.fill(Color("#bc9860"))
			image.fill_rect(Rect2i(2,2,14,14),Color("#462131") if selected else Color("#211722"))
			if selected:
				for point: Vector2i in [Vector2i(4,8),Vector2i(6,10),Vector2i(8,10),Vector2i(10,8),Vector2i(12,6)]:
					image.fill_rect(Rect2i(point,Vector2i(3,3)),UI.GOLD)
			settings_ticks.append(ImageTexture.create_from_image(image))
	var check := CheckBox.new()
	check.name = id
	check.text = text
	check.add_theme_font_size_override("font_size",17)
	check.add_theme_color_override("font_color",UI.TEXT)
	check.add_theme_icon_override("unchecked",settings_ticks[0])
	check.add_theme_icon_override("checked",settings_ticks[1])
	check.add_theme_icon_override("unchecked_disabled",settings_ticks[0])
	check.add_theme_icon_override("checked_disabled",settings_ticks[1])
	check.set_pressed_no_signal(enabled)
	check.toggled.connect(action)
	UI.put(content,check,Rect2(26,y,width,35))
	return check

func debug_action(action: String) -> void:
	game.debug_action(action)
	app.commit()

func manual_save() -> void:
	app.save_now()
	if game.notice_time <= 0 or not game.last_notice.begins_with("Сохранение недоступно"):
		game.log_entry("Прогресс сохранён")
	app.paint()

func open_transfers() -> void:
	var frame := detail_frame("ФАЙЛЫ СОХРАНЕНИЯ",256)
	UI.label(frame,"Экспортируй копию прогресса или загрузи файл IRONBOUND.",Rect2(22,67,483,31),15,UI.TEXT)
	var export_button := UI.button(frame,"Экспортировать JSON",Rect2(17,109,245,52),func(): open_transfer(true),16)
	export_button.name = "ExportProgress"
	var import_button := UI.button(frame,"Импортировать JSON",Rect2(268,109,245,52),func(): open_transfer(false),16)
	import_button.name = "ImportProgress"
	var folder := UI.button(frame,"Папка журнала прохождения",Rect2(17,180,496,50),open_log_folder,16)
	folder.name = "PlaytestFolder"

func open_transfer(save_copy: bool) -> void:
	exporting = save_copy
	import_dialog.title = "Экспорт сохранения IRONBOUND" if exporting else "Импорт сохранения IRONBOUND"
	import_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE if exporting else FileDialog.FILE_MODE_OPEN_FILE
	if exporting:
		import_dialog.current_file = "ironbound_progress.json"
	import_dialog.popup_centered(Vector2i(560,435))

func open_log_folder() -> void:
	game.flush_fight_reports()
	game.playtest.flush()
	OS.shell_open(ProjectSettings.globalize_path("user://"))

func transfer_selected(path: String) -> void:
	if not exporting:
		import_selected(path)
		return
	var result: Error = app.store.export_game(game,path)
	game.log_entry("Копия сохранения экспортирована" if result == OK else "Не удалось экспортировать сохранение · "+error_string(result))
	app.paint()

func import_selected(path: String) -> void:
	var data: Dictionary = app.store.read_file(path)
	if data.is_empty():
		game.log_entry("Файл не распознан как сохранение IRONBOUND")
		app.paint()
		return
	ask("ИМПОРТ СОХРАНЕНИЯ\nЗаменить текущий прогресс данными из JSON?",func(): install_import(data))

func install_import(data: Dictionary) -> void:
	game.finish_fight_report("save_import")
	game.flush_fight_reports()
	if app.store.install(game,data):
		for key in game.effects:
			game.effects[key] = 0.0
		viewed = game.s.stage
		bag_tab = 0
		game.log_entry("Сохранение импортировано")
		game.record_progress("save_imported",{},true)
		app.commit()

func reset_game() -> void:
	game.finish_fight_report("save_reset")
	game.flush_fight_reports()
	game.record_progress("save_reset",{},true)
	game.reset()
	game.clear_encounter()
	viewed = 0
	app.commit()
	app.switch_page(0)

func ask(message: String, action: Callable) -> void:
	confirmation = action
	confirm.get_ok_button().text = "Подтвердить"
	confirm.get_cancel_button().text = "Отмена"
	confirm.dialog_text = message
	confirm.popup_centered(Vector2i(430,176))

func on_confirmed() -> void:
	var action := confirmation
	confirmation = Callable()
	if action.is_valid():
		action.call()
