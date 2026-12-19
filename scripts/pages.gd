extends Control

const C = preload("res://scripts/catalog.gd")
const UI = preload("res://scripts/ui_style.gd")
const HERO_GROUPS := [
	["ТАНКИ",[C.KNIGHT,C.SUCCUBUS,C.KLIN,C.Expansion.EXECUTIONER,C.Expansion.QUEEN,C.Expansion.MARTYR]],
	["ПОДДЕРЖКА",[C.PRIEST,C.RUNEMAGE,C.LINA,C.Expansion.GUIDE,C.Expansion.MOTH,C.Expansion.MAID]],
	["ДАЛЬНИЙ БОЙ",[C.GUNNER,C.ARCHER,C.NOON,C.Expansion.WITCH,C.Expansion.ARCHIVIST,C.Expansion.GOLD,C.Expansion.SERAPH]],
	["БЛИЖНИЙ БОЙ",[C.ASSASSIN,C.SWORDSMAN,C.SAMURAI,C.Expansion.HARLEQUIN]],
]
const TalentButton = preload("res://scripts/talent_button.gd")
const TipButton = preload("res://scripts/tip_button.gd")
const PetProgressEffect = preload("res://scripts/xp_effect.gd")
const PET_PROGRESS_ART = [preload("res://assets/progress_level.png"),preload("res://assets/progress_stage.png"),preload("res://assets/progress_abyss.png")]
const RelicTipButton = preload("res://scripts/relic_tip_button.gd")
const Marker = preload("res://scripts/map_marker.gd")
const InventoryCell = preload("res://scripts/inventory_cell.gd")
const PanelFog = preload("res://shaders/panel_fog.gdshader")
const ItemCard = preload("res://scripts/item_card.gd")
const FriendsPage = preload("res://scripts/friends_page.gd")
const Workshop = preload("res://scripts/workshop_page.gd")
const HardcoreMap = preload("res://shaders/hardcore_map.gdshader")
const Progression = preload("res://scripts/progression.gd")
const PET_PORTRAITS = preload("res://assets/pet_portraits.png")
var pet_scroll: ScrollContainer
var pet_scroll_offset := 0
const METRICS = {"damage":"Урон","health":"Здоровье","armor":"Броня","crit":"Крит. шанс","speed":"Скорость атаки","res":"Сопротивление","dodge":"Уклонение"}
const GEAR_ORDER = [3,0,2,1,4,6,5,7]
const MAP_IMAGE := Rect2(10,34,600,400)
const CAMPAIGN_MAP = preload("res://assets/campaign_parchment.png")
const MAP_EMBLEMS := [
	Rect2(140,727,181,205), Rect2(237,524,168,177), Rect2(110,311,157,175),
	Rect2(432,279,164,188), Rect2(654,435,157,172), Rect2(725,172,145,160),
	Rect2(903,261,148,174), Rect2(1021,439,151,169), Rect2(1130,283,155,169),
	Rect2(1260,142,166,172),
]
const GEAR_HEIGHT := 536
const BAG_CELL_SIZE := 60
const TALENT_HERO_NAMES := {C.GUNNER:"Стрелок",C.SUCCUBUS:"Суккуб",C.RUNEMAGE:"Руновед"}
const Wardrobe = preload("res://scripts/wardrobe.gd")
const LEGACY_JEWELS = preload("res://assets/legacy_jewels.png")
const LEGACY_PENTAGON := [Vector2(64,2),Vector2(126,46),Vector2(101,121),Vector2(26,121),Vector2(2,46)]
static var legacy_badges: Dictionary = {}
const LEGACY_TIERS := ["I","II","III","IV","Галоп","Вихрь","Буря"]
const POSITION_NAMES := ["I · Передняя линия","II · Вторая линия","III · Третья линия"]
const HERO_BIOS = [
	"Танк передней линии. Оглушает врагов рядом и становится неуязвимым, когда поднимает щиты.",
	"Лечит героя с наименьшей долей здоровья, усиливает автоатаки героя на передней занятой линии и бьёт магией.",
	"Дальний боец. Накрывает несколько врагов залпом и пробивает броню одиночной цели.",
	"Боец ближнего боя. Уклоняется от ударов, заходит врагам за спину и ранит до двух целей круговым ударом.",
	"Танк с плетью. Подтягивает стрелков и переманивает одного обычного врага на сторону отряда.",
	"Маг поддержки. Отмечает врагов для усиленных ударов и лечения при попадании, а раненых союзников защищает щитом.",
	"Ткачиха жизни. Связывает отряд и делит входящий урон между живыми героями. «Тихое плетение» каждые 2,6с лечит каждого живого героя на 0,6% максимального HP Лины.",
	"Белый бастион. Голубое поле принимает урон перед корпусом. Клин чинит собственное поле и превращает поглощённый урон в усиленную атаку.",
	"Лучница дальнего боя. Пробивает броню, пускает веер стрел по трём врагам и сковывает приоритетную цель.",
	"Боец с двуручным мечом. Рассекает группу врагов, усиливает Приговор по раненым целям и снижает входящий урон в стойке.",
	"Огненная лиса-маг. Её луч достаёт весь вражеский строй, огненный шар поражает ближайшую цель, а ярость ускоряет атаки.",
	"Самурай в синем. Стремительно проходит весь строй, возвращается на свою позицию и оставляет раны, которые продолжают кровоточить."
]
var app
var game
var page := 0
var content: Control
var viewed := 0
var bag_log := false
var sale_selection := {}
var log_page := 0
var advanced := false
var hero_health: Label
var debug_summary: Label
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
var talent_scroll: ScrollContainer
var talent_offset := -1
var settings_ticks: Array[ImageTexture] = []
var import_dialog: FileDialog
var exporting := false
var bag_tab := 0
var workshop_mode := -1
var workshop_quality := 0
var workshop_slot := 0
var workshop_hero := 0
var salvage_selection := {}
var salvage_page := 0
var workshop_effect: Control
var inventory_animation := false
var inventory_blocker: Control
var confirm: ConfirmationDialog
var confirmation: Callable
var legacy_popup: Panel
var legacy_camera := Vector2.ZERO
var legacy_zoom := .74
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
	return theme

func move_to(index: int) -> void:
	if is_instance_valid(inventory_blocker):
		inventory_blocker.visible = index == 2
	if page == 2 and index != 2:
		ack_bag_view()
	close_legacy_popup()
	close_detail_popup()
	clear_workshop_effect()
	if page != index or (index == 2 and workshop_mode >= 0):
		workshop_mode = -1
		salvage_selection.clear()
		sale_selection.clear()
		salvage_page = 0
	if index == 2:
		bag_log = false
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
	if page == 2 and (inventory_animation or get_viewport().gui_is_dragging()):
		return
	if page == 2 and not sale_selection.is_empty():
		clean_sale_selection()
	var data: Dictionary = game.s
	if page in [0,1] and not game.active(game.selected):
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
				fields = [advanced,game.selected,game.hero_level(game.selected),data.meta,game.gear(game.selected),game.points(game.selected),data.partySlots,data.relics,data.relicSlots,Wardrobe.selected_costume(data,game.selected)]
				if advanced:
					fields.append_array([data.partySlots,game.experience(game.selected),data.total,data.skills,data.knightExtra,
						game.TALENT_KEYS.map(func(key): return data[key]),game.selected == C.ASSASSIN and data.dodgeBuff > 0,game.noon_rage > 0])
			1:
				fields = [game.selected,data.meta.slots,game.points(game.selected),data.knightExtra,data[game.TALENT_KEYS[game.selected]],data.partySlots,game.POINT_KEYS.map(func(points_key): return data[points_key]),game.hero_level(game.selected)]
				fields.append(data.upperTalents[game.selected])
				for index in range(C.TALENT_COUNT):
					fields.append(data.gold >= game.talent_price(game.selected,index))
			2:
				if workshop_mode < 0:
					fields = [bag_log,log_page,data.logs if bag_log else data.bag,data.seals,data.fragments,data.catalysts,data.supplySlots,data.runeStock,data.auto,game.selected,game.capacity(),game.gear(game.selected),bag_tab]
				else:
					fields = workshop_refresh_fields()
			3: fields = [data.stage,data.frontier,data.done,data.hardcore,data.hell,data.hardcoreUnlocked,data.cleared,viewed,difficulty_open,data.abyss,data.abyssActive,data.abyssWave,data.abyssBest,game.abyss_unlocked(),data.worldEventHour,data.worldEventZone,data.worldEventKind,game.event_minutes_left()]
			4: fields = [game.selected,game.LEVEL_KEYS.map(func(key): return data[key]),data.heroUnlocked,data.meta.slots,data.partySlots,data.starterPending,game.active_synergies()]
			5: fields = [data.meta]
			6: fields = [game.profile_level(),data.bondCostumesDebug]
			9: fields = [data.petMobKills,data.petFastBoss,data.hardcoreUnlocked,data.petSelected,game.available(C.NOON),game.pet_best_boss_time(),game.pet_campaign_clears()]
			_: fields = []
	var key := str([page,slot,fields,game.profile_access_level()])
	if not force and cache_key == key:
		if page == 6 and is_instance_valid(debug_summary):
			debug_summary.text = debug_caption()
		if is_instance_valid(hero_health):
			update_stat_number(hero_health,health_text(game.selected))
		return
	cache_key = key
	if is_instance_valid(roster_scroll):
		roster_offset = roster_scroll.scroll_vertical
		roster_scroll = null
	if is_instance_valid(talent_scroll):
		talent_offset = talent_scroll.scroll_vertical
		talent_scroll = null
	if is_instance_valid(pet_scroll):
		pet_scroll_offset = pet_scroll.scroll_vertical
		pet_scroll = null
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
	outer.add_theme_stylebox_override("panel",UI.stone_box(UI.PANEL,UI.BORDER,3))
	var fog := UI.shade(content,Rect2(3,3,614,size.y-6),PanelFog)
	fog.name = "PanelMist"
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
		8: draw_friends()
		9: draw_pets()

func draw_pets() -> void:
	head("ПИТОМЦЫ")
	UI.heading(content,"СПУТНИКИ ОТРЯДА",Rect2(22,36,576,31),21)
	UI.label(content,"Один активный спутник · не получает урон и не привлекает врагов",Rect2(20,66,580,22),13,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)
	pet_scroll = ScrollContainer.new()
	pet_scroll.name = "PetScroll"
	pet_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pet_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	UI.put(content,pet_scroll,Rect2(18,92,584,433))
	var stack := Control.new()
	stack.custom_minimum_size = Vector2(566,150*game.PET_NAMES.size())
	stack.mouse_filter = Control.MOUSE_FILTER_PASS
	pet_scroll.add_child(stack)
	for pet: int in game.PET_NAMES.size():
		var y := 4+pet*150
		var unlocked: bool = game.pet_unlocked(pet)
		var active: bool = game.pet_active() == pet
		var color: Color = game.PET_COLORS[pet]
		var card := UI.plate(stack,Rect2(3,y,558,142),UI.INK,color if active else UI.BORDER,2)
		card.add_theme_stylebox_override("panel",UI.stone_box(UI.WINE.darkened(.34),color if active else UI.BORDER,2))
		UI.trim(card,Rect2(0,0,558,142),24)
		var portrait := UI.plate(card,Rect2(13,15,104,112),UI.SOFT_INK,color if unlocked else UI.BORDER,2)
		var frame := AtlasTexture.new()
		frame.atlas = PET_PORTRAITS
		var cell := PET_PORTRAITS.get_size()*0.5
		frame.region = Rect2(Vector2(pet%2,pet/2)*cell,cell).grow(-2)
		frame.filter_clip = true
		if pet == game.FINEK:
			frame.atlas = preload("res://assets/finek_portrait.png")
			frame.region = Rect2(Vector2.ZERO,frame.atlas.get_size())
		var art := UI.picture(portrait,frame,Rect2(2,6,100,100),TextureRect.STRETCH_KEEP_ASPECT_CENTERED)
		art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		if pet == game.FINEK:
			var eyes := ShaderMaterial.new()
			eyes.shader = preload("res://shaders/finek.gdshader")
			eyes.set_shader_parameter("portrait",true)
			art.material = eyes
		if not unlocked:
			art.modulate = Color(.72,.72,.76,1)
		UI.heading(card,game.PET_NAMES[pet],Rect2(126,5,418,27),20)
		UI.label(card,game.PET_ATTACKS[pet],Rect2(126,31,418,20),14,color,HORIZONTAL_ALIGNMENT_CENTER)
		var requirement: String = game.PET_GOALS[pet]
		var goal := UI.label(card,requirement,Rect2(128,50,414,27),12,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)
		goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var progress := ProgressBar.new()
		progress.name = "PetProgress%d" % pet
		progress.max_value = 1.0
		progress.step = .0001
		progress.show_percentage = false
		progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
		progress.add_theme_stylebox_override("background",UI.gradient_box(UI.INK,UI.PANEL,UI.BORDER,1))
		progress.add_theme_stylebox_override("fill",StyleBoxEmpty.new())
		progress.value = 1.0 if unlocked else game.pet_progress(pet)
		UI.put(card,progress,Rect2(146,80,378,22))
		var effect := PetProgressEffect.new()
		effect.art = PET_PROGRESS_ART[1 if pet == game.FINEK else pet]
		effect.fade_end = false
		effect.target = progress
		effect.displayed = progress.value
		UI.put(progress,effect,Rect2(Vector2.ZERO,progress.size))
		effect.set_process(false)
		var text: String
		match pet:
			0: text = "%d / 300" % int(game.s.petMobKills)
			1:
				var best: float = game.pet_best_boss_time()
				text = "Рекорд: %.1fс / 30с" % best if best > 0.0 else "Рекорда пока нет · цель < 30с"
			Progression.FINEK: text = "Нун ещё не открыта"
			_: text = "Боссы: %d / 10" % game.pet_campaign_clears()
		var track_text := UI.strong(UI.label(progress,"Испытание выполнено" if unlocked else text,Rect2(4,0,370,22),14,Color("#fff6d1"),HORIZONTAL_ALIGNMENT_CENTER))
		track_text.add_theme_color_override("font_outline_color",Color("#160f21"))
		track_text.add_theme_constant_override("outline_size",6)
		var button := UI.button(card,"Активен · убрать" if active else ("Выбрать" if unlocked else "Не открыт"),Rect2(214,108,242,28),func():
			if game.select_pet(pet):
				app.commit(),15)
		button.name = "Pet%d" % pet
		button.disabled = not unlocked
	pet_scroll.set_deferred("scroll_vertical",pet_scroll_offset)

func draw_friends() -> void:
	head("ДРУЗЬЯ")
	var page_view := FriendsPage.new()
	page_view.app = app
	page_view.social = app.social
	page_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.put(content,page_view,Rect2(0,0,620,GEAR_HEIGHT))

func head(title: String) -> void:
	UI.banner(content,Rect2(8,5,604,27))
	UI.heading(content,title,Rect2(16,5,588,27),17)
	app.add_window_drag_handle(content,Rect2(8,5,604,27))

func pick(hero: int) -> void:
	if game.select_hero(hero):
		app.commit()

func hero_picker(top := 7, tall := false, show_portrait := true) -> Rect2:
	var height := 49 if tall else 29
	var heroes: Array = game.s.partySlots.filter(game.active)
	var band := Rect2(193,top,234,height) if heroes.size() == 1 else Rect2(13,top,594,height)
	var width := (band.size.x+6)/maxi(1,heroes.size())
	for index in range(heroes.size()):
		var hero: int = heroes[index]
		var title: String = TALENT_HERO_NAMES.get(hero,C.SHORT[hero]) if page == 1 else C.SHORT[hero]
		if page == 1:
			title += "  ·  %d оч." % game.points(hero)
		var picture: Texture2D = app.hero_portrait(hero) if show_portrait else null
		var button := UI.button(content,title,Rect2(band.position.x+index*width,top,width-6,height),func(): pick(hero),17 if tall else 16,null if tall else picture)
		if tall:
			button.add_theme_stylebox_override("pressed",UI.red_bar())
			UI.picture(button,picture,Rect2(7,7,32,35),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		button.name = "Hero%d" % hero
		button.toggle_mode = true
		button.disabled = not game.available(hero)
		button.set_pressed_no_signal(game.selected == hero)
		button.tooltip_text = C.HEROES[hero] if not button.disabled else "Открой героя во вкладке «Герои» за очко выбора"
	return band

func item_hero(item: Dictionary, default_hero: int) -> int:
	if item.slot < 2:
		return maxi(0,C.HERO_IDS.find(item.owner))
	return default_hero

func stat_value(key: String, value: float) -> String:
	var percent := key in ["crit","speed","res","dodge"]
	var number := snappedf(value*(100 if percent else 1),.1)
	return str(number) + ("%" if percent else "")

func health_text(hero: int) -> String:
	return "%s / %s" % [app.grouped_gold(ceili(game.s[game.hp_key(hero)])),app.grouped_gold(roundi(game.stats(hero).health))]

func update_stat_number(label: Label, value: String) -> void:
	if label.text == value and label.has_theme_font_size_override("font_size"):
		return
	var font := label.get_theme_font("font")
	var width := font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
	var font_size := clampi(floori(16.0*(label.size.x-3.0)/maxf(1.0,width)),9,16)
	label.add_theme_font_size_override("font_size",font_size)
	label.text = value

func tint(key: String, hero: int) -> Color:
	return C.COLORS.magic if key == "damage" and hero in [C.PRIEST,C.RUNEMAGE,C.LINA,C.NOON] else C.COLORS[key]

func metric_name(key: String, hero: int) -> String:
	return ("Магический урон" if hero in [C.PRIEST,C.RUNEMAGE,C.LINA,C.NOON] else "Физический урон") if key == "damage" else METRICS[key]

func item_card_data(item: Dictionary, hero: int) -> Dictionary:
	var old: Variant = game.gear(hero)[item.slot]
	var stats: Dictionary = game.base_item_stats(item,hero)
	var previous: Dictionary = game.base_item_stats(old,hero)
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
	var bonuses: Dictionary = game.item_affixes(item)
	var old_bonuses: Dictionary = game.item_affixes(old)
	var bonus_rows := []
	for key: String in bonuses:
		var diff: float = bonuses[key]-old_bonuses.get(key,0.0)
		bonus_rows.append({"key":"Bonus"+key,"name":metric_name(key,hero),"value":"+"+stat_value(key,bonuses[key]),
			"color":color,"delta":("" if is_zero_approx(diff) else ("+" if diff > 0 else "")+stat_value(key,diff)),
			"delta_color":C.COLORS.health if diff > 0 else C.COLORS.damage})
	groups.append({"name":"Доп. свойства · %d" % bonuses.size(),"rows":bonus_rows})
	if Progression.sockets(item) > 0:
		var stones: Array = item.get("runes",[])
		var rows := []
		for i in Progression.sockets(item):
			var k := int(stones[i]) if i < stones.size() else -1
			rows.append({"key":"rune","name":Progression.rune_label(k) if k >= 0 else "Пусто","value":Progression.rune_text(k) if k >= 0 else "◇","color":Progression.RUNE_COLORS[k%4] if k >= 0 else UI.DIM,"delta":"","delta_color":UI.DIM})
		groups.append({"name":"Гнёзда рун","rows":rows})
	var source := "Локация %d" % zone if zone > 0 else "Без источника"
	match item.get("origin",""):
		"craft": source = "Крафт · №%d" % zone
		"shop": source = "Магазин · №%d" % zone
		"abyss": source = "Бездна · Ад %d" % zone
	var comparison := "Слот свободен" if old == null else ("Надето на героя" if old == item else "Надето · %s" % old.name)
	if not game.available(hero):
		comparison = "Герой открывается в Наследии"
	return {"name":item.name,"subtitle":"%s · Сила %d" % [C.RARITY[item.q],item.power],
		"equipment_slot":"%s · %s" % [C.slot_name(hero,item.slot),C.SHORT[hero]],
		"icon":app.gear_icon(hero,item.slot,item),"coin":app.icon("coin"),"color":color,"groups":groups,
		"comparison":comparison,"source":source,
		"sale":"%d зол." % game.sale_price(item),"pinned":game.item_pinned(item)}

func tile(item: Variant, hero: int, index: int, area: Rect2, action: Callable, framed := false) -> Button:
	var icon: Texture2D = app.gear_icon(hero,index,item)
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
		button.add_theme_stylebox_override("normal",UI.stone_box(Color("#331b2d"),color,3 if framed else 2))
	return button

func framed_portrait(hero: int) -> Texture2D:
	if hero < C.Expansion.FIRST or (hero >= 19 and Wardrobe.selected_costume(game.s,hero) == 0):
		return app.hero_portrait(hero)
	var outfit := Wardrobe.selected_costume(game.s,hero)
	if outfit > 0:
		return Wardrobe.portrait(hero,outfit,app.hero_portrait(hero,0),true)
	var index := hero-C.Expansion.FIRST
	var art := AtlasTexture.new()
	art.atlas = preload("res://assets/hero_wide_portraits.png")
	var side := art.atlas.get_width()/4
	art.region = Rect2(index%4*side,index/4*side,side,side)
	art.filter_clip = true
	return art

func draw_gear() -> void:
	var hero: int = game.selected
	if advanced:
		hero_picker()
		draw_advanced(hero)
		return
	var heading_band := UI.banner(content,Rect2(11,7,598,61),false,false)
	heading_band.name = "EquipmentStone"
	var rail := UI.picture(content,UI.RAIL,Rect2(11,64,598,6),TextureRect.STRETCH_SCALE)
	rail.name = "EquipmentGoldRail"
	rail.z_index = 1
	var heading_ornament := UI.crest(content,Rect2(182,0,256,69))
	heading_ornament.z_index = 2
	var nameplate := UI.plate(content,Rect2(16,13,253,45),UI.INK,UI.GOLD_EDGE,3)
	nameplate.name = "EquipmentNameplate"
	nameplate.z_index = 3
	nameplate.add_theme_stylebox_override("panel",UI.gradient_box(Color("#252123"),Color("#0f0d11"),UI.GOLD_EDGE,3,11,UI.SLATE))
	UI.heading(nameplate,"С Н А Р Я Ж Е Н И Е",Rect2(10,0,233,45),21)
	app.add_window_drag_handle(content,Rect2(11,7,598,61))
	var stat_button := UI.button(content,"",Rect2(373,16,217,40),func(): more_stats(true))
	stat_button.name = "HeroStats"
	stat_button.z_index = 2
	UI.picture(stat_button,app.icon("item1"),Rect2(12,8,25,24))
	UI.heading(stat_button,"Характеристики ›",Rect2(43,0,167,40),17)
	var band := hero_picker(77,true)
	var hero_trim := Control.new()
	hero_trim.name = "EquipmentBandTrim"
	hero_trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero_trim.z_index = 2
	UI.put(content,hero_trim,band)
	UI.trim(hero_trim,Rect2(Vector2.ZERO,band.size),24)
	var portrait_area := Rect2(123,135,374,382)
	var portrait_frame := UI.plate(content,portrait_area,UI.WINE,UI.GOLD)
	portrait_frame.add_theme_stylebox_override("panel",UI.slate_box(UI.GOLD_EDGE))
	var portrait := framed_portrait(hero)
	var frame := portrait_area.grow(-6)
	var crop := Control.new()
	crop.clip_contents = true
	crop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.put(content,crop,frame)
	var portrait_width := maxf(frame.size.x,frame.size.y*portrait.get_size().aspect())
	if hero == C.GUNNER:
		var muzzle_y := .92 if Wardrobe.selected_costume(game.s,hero) == 0 else .79
		portrait_width = minf(portrait_width,frame.size.y*.91*portrait.get_size().aspect()/muzzle_y)
	var cover_height := portrait_width/portrait.get_size().aspect()
	var left := (frame.size.x-portrait_width)*.5
	UI.picture(crop,portrait,Rect2(left,0,portrait_width,cover_height),TextureRect.STRETCH_SCALE).name = "SquadPortrait"
	for relic_slot in range(2):
		var relic_id := int(game.s.relicSlots[relic_slot])
		var accent: Color = C.RELIC_RED if relic_id >= 0 else Color("#916b72")
		var x := 130 if relic_slot == 0 else 428
		var relic_card := UI.plate(content,Rect2(x,157,62,62),Color("#21131b"),accent,2)
		relic_card.name = "SquadRelicCard%d" % relic_slot
		relic_card.z_index = 4
		var relic_button := RelicTipButton.new()
		relic_button.text = ""
		relic_button.focus_mode = Control.FOCUS_NONE
		relic_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		relic_button.pressed.connect(func(): open_relic_picker(relic_slot))
		UI.put(relic_card,relic_button,Rect2(2,2,58,58))
		relic_button.name = "PartyRelicSlot%d" % relic_slot
		relic_button.z_index = 5
		relic_button.add_theme_stylebox_override("normal",UI.ornate_box(Color("#2e1927"),accent))
		relic_button.add_theme_stylebox_override("hover",UI.ornate_box(Color("#3a1b25"),C.RELIC_RED))
		if relic_id >= 0:
			var relic: Dictionary = C.RELICS[relic_id]
			UI.picture(relic_button,app.icon(relic.icon),Rect2(9,4,40,40))
			UI.label(relic_button,"I" if relic_slot == 0 else "II",Rect2(0,43,58,13),10,C.RELIC_RED,HORIZONTAL_ALIGNMENT_CENTER)
			relic_button.set_relic_tip(relic.name,relic.desc,app.icon(relic.icon),"Нажми, чтобы открыть коллекцию и сменить реликвию.")
		else:
			relic_button.set_relic_tip("Пустой слот реликвии","Здесь можно установить одну из шести уникальных реликвий. Эффект действует на весь отряд.",app.icon("relic_empty"),"Нажми, чтобы открыть коллекцию.")
	UI.banner(content,Rect2(129,474,362,37),true)
	UI.label(content,"✦",Rect2(155,475,34,35),16,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(content,"✦",Rect2(431,475,34,35),16,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	UI.strong(UI.label(content,"%s · %d" % [C.SHORT[hero].to_upper(),game.hero_level(hero)],Rect2(190,475,240,35),19,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	var portrait_trim := Control.new()
	portrait_trim.name = "PortraitTrim"
	portrait_trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_trim.z_index = 2
	UI.put(content,portrait_trim,portrait_area)
	UI.trim(portrait_trim,Rect2(Vector2.ZERO,portrait_area.size),39)
	var costume := UI.button(content,"",Rect2(448,410 if hero == C.GUNNER else 432,43,43),func(): open_wardrobe(hero))
	costume.name = "HeroCostume"
	costume.visible = Wardrobe.supports(hero)
	costume.z_index = 5
	costume.tooltip_text = "Костюмы · гардероб"
	costume.modulate.a = .66
	UI.picture(costume,preload("res://assets/wardrobe_hanger.svg"),Rect2(5,5,33,33))
	costume.mouse_entered.connect(func(): costume.modulate.a = 1.0)
	costume.mouse_exited.connect(func(): costume.modulate.a = 1.0 if costume.has_focus() else .66)
	costume.focus_entered.connect(func(): costume.modulate.a = 1.0)
	costume.focus_exited.connect(func(): costume.modulate.a = 1.0 if costume.is_hovered() else .66)
	for i in range(GEAR_ORDER.size()):
		var index: int = GEAR_ORDER[i]
		var x := 19 if i%2 == 0 else 505
		var y := 135+floori(i/2.0)*98
		var item: Variant = game.gear(hero)[index]
		var button := tile(item,hero,index,Rect2(x,y,96,88),func(): open_slot(index),true)
		UI.gear_button(button,UI.GOLD if item == null else C.RARITY_COLORS[item.q],item != null)
		button.modulate = Color.WHITE
		button.name = "Gear%d" % index
		button.text = ""
		button.icon = null
		UI.gear_art(button,app.gear_icon(hero,index,item),Rect2(20,7,56,52),item != null)
		var dagger := hero == C.ASSASSIN and index < 2
		UI.strong(UI.label(button,C.slot_name(hero,index),Rect2(3,60,90,22),11 if dagger else 15,UI.DIM if item == null else UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER))
		if item != null:
			var color: Color = C.RARITY_COLORS[item.q]
			UI.gear_rarity_glow(button,Vector2(96,88),item.q)
			draw_sockets(button,item,Vector2(5,23),16,true)
			UI.strong(UI.label(button,"+%d" % item.power,Rect2(34,3,55,17),12,color,HORIZONTAL_ALIGNMENT_RIGHT))

func more_stats(show_more: bool) -> void:
	advanced = show_more
	refresh(true)

func draw_advanced(hero: int) -> void:
	UI.banner(content,Rect2(10,38,600,39))
	UI.heading(content,"ХАРАКТЕРИСТИКИ",Rect2(23,38,421,39),18,HORIZONTAL_ALIGNMENT_LEFT)
	app.add_window_drag_handle(content,Rect2(10,38,440,39))
	var back := UI.button(content,"",Rect2(453,43,149,29),func(): more_stats(false),17)
	back.name = "BackToEquipment"
	back.accessibility_name = "Назад"
	UI.strong(UI.label(back,"‹ Назад",Rect2(0,0,149,29),17,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER)).name = "BackLabel"
	UI.plate(content,Rect2(10,78,600,116),Color("#321623d9"))
	UI.plate(content,Rect2(19,86,75,100),UI.INK,UI.BORDER)
	UI.picture(content,app.hero_portrait(hero),Rect2(21,88,71,96),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	UI.heading(content,C.HEROES[hero],Rect2(111,88,485,32),25,HORIZONTAL_ALIGNMENT_LEFT)
	var role := UI.strong(UI.label(content,C.HERO_CLASSES[hero],Rect2(112,126,320,25),18,C.HERO_COLORS[hero]))
	role.name = "SquadClass"
	var reach := UI.strong(UI.label(content,"Дальность · %d ед." % int(C.ATTACK_RANGES[hero]),Rect2(390,126,207,25),16,C.COLORS.speed,HORIZONTAL_ALIGNMENT_RIGHT))
	reach.name = "AttackRange"
	UI.label(content,"Уровень %d · XP %d / %d" % [game.hero_level(hero),game.experience(hero),game.need_xp(hero)],Rect2(112,154,254,24),16,UI.TEXT)
	var bonus: float = game.catchup_multiplier(hero)
	if bonus > 1:
		UI.label(content,"Догоняющий опыт · +%d%%" % roundi((bonus-1)*100),Rect2(366,154,230,24),14,C.COLORS.magic)
	var stats: Dictionary = game.stats(hero)
	var rows: Array = [[metric_name("damage",hero),stat_value("damage",stats.damage),tint("damage",hero)],
		["Здоровье",health_text(hero),C.HERO_COLORS[hero]],["Броня",stat_value("armor",stats.armor),C.COLORS.armor],
		["Автоатак в секунду","%.2f" % (1.0/2.4 if hero == C.PRIEST else stats.speed/C.GUNNER_SHOT_INTERVAL if hero == C.GUNNER else stats.speed),C.COLORS.speed],["Критический шанс",stat_value("crit",stats.crit) if hero != 1 else "—",C.COLORS.crit],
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
		rows.append_array([["Урон автоатаки","%.1f" % (stats.damage*C.GUNNER_AUTO_SCALE*(1+.10*game.s.gunnerSkills[4])),C.COLORS.damage],
			["Осадный залп · цель 1","%.1f" % (stats.damage*2.2*(1+.15*game.s.gunnerSkills[5])),C.COLORS.damage],
			["Шквал · цель 1","%.1f" % (stats.damage*2.7*(1+.12*game.s.gunnerSkills[6])),C.COLORS.damage],
			["Бронебойный","%.1f" % (stats.damage*3.1*(1+.15*game.s.gunnerSkills[7])),C.COLORS.damage],
			["Сокращение КД","%d%%" % (4*game.s.gunnerSkills[3]),C.COLORS.speed],
			["Регенерация / сек.","%.1f" % (stats.health*.002),C.COLORS.health]])
	elif hero == C.ASSASSIN:
		var talents: Array = game.s.assassinSkills
		rows.append_array([["Уклонение",stat_value("dodge",stats.dodge),C.COLORS.dodge],
			["Бонус «Уворота»","+"+stat_value("dodge",game.assassin_dodge_bonus()),C.COLORS.dodge],
			["Шаг сквозь тень · удар","%.1f" % (stats.damage*2.35),C.COLORS.damage],
			["Время в тылу","%.2fс" % (4+.35*talents[5]),C.COLORS.dodge],
			["Круговой удар · цель 1","%.1f" % (stats.damage*1.45*(1+.12*talents[6])),C.COLORS.damage],
			["Круговой удар · цель 2","%.1f" % (stats.damage*1.05*(1+.12*talents[6])),C.COLORS.damage],
			["Сокращение КД","%d%%" % (4*talents[4]),C.COLORS.speed]])
	elif hero == C.SUCCUBUS:
		var talents: Array = game.s.succubusSkills
		rows.append_array([["Снижение урона",stat_value("res",stats.dr),C.COLORS.armor],
			["Здоровье слуги","%d%%" % (30+3*talents[5]),C.COLORS.health],
			["Урон слуги","%d%%" % (25+3*talents[7]),C.COLORS.damage],
			["Сокращение КД","%d%%" % (4*talents[4]),C.COLORS.speed]])
	elif hero == C.LINA:
		var talents: Array = game.s.linaSkills
		rows.append_array([["Время общей нити","%.1fс" % game.lina_link_duration(),C.COLORS.health],
			["Доля стежка","%d%%" % (35+4*talents[3]),C.COLORS.health],
			["Пассивное исцеление","%.1f / 2,6с" % (stats.health*.006*(1+.15*talents[5])),C.COLORS.health]])
	elif hero == C.KLIN:
		var talents: Array = game.s.klinSkills
		rows.append_array([["Ёмкость поля","%.0f" % game.klin_shield_max(),C.HERO_COLORS[hero]],
			["Восстановление поля","%d%%" % (48+4*talents[3]),C.COLORS.armor],
			["Защита корпуса","%.1fс" % (2.4+.3*talents[6]),C.COLORS.armor]])
	elif hero == C.ARCHER:
		var talents: Array = game.s.archerSkills
		rows.append_array([["Сквозная стрела","%.1f" % (stats.damage*2.25*(1+.12*talents[3])),C.COLORS.damage],
			["Сковывание моба","%.2fс" % (2.1+.15*talents[6]),C.COLORS.speed],
			["Сокращение КД","%d%%" % (4*talents[4]),C.COLORS.speed]])
	elif hero == C.SWORDSMAN:
		var talents: Array = game.s.swordsmanSkills
		rows.append_array([["Приговор · добивание","%.1f" % (stats.damage*3.60*(1+.12*talents[5])),C.COLORS.damage],
			["Стальная стойка","−%d%% · %.1fс" % [34+3*talents[6],4.0+.3*talents[7]],C.COLORS.armor],
			["Сокращение КД","%d%%" % (4*talents[4]),C.COLORS.speed]])
	elif hero == C.SAMURAI:
		var talents: Array = game.s.samuraiSkills
		rows.append_array([["Синий вихрь · удар","%.1f" % (stats.damage*.65*(1+.12*talents[3])),C.COLORS.damage],
			["Лазурный выпад","%.1f" % (stats.damage*1.50*(1+.12*talents[5])),C.COLORS.damage],
			["Кровотечение / сек.","%.1f" % (stats.damage*.07*(1+.10*talents[6])),C.COLORS.damage],
			["Макс. зарядов кровотечения",str(5+talents[7]),C.COLORS.damage],
			["Сокращение КД","%d%%" % (4*talents[4]),C.COLORS.speed]])
	else:
		var talents: Array = game.s.runemageSkills
		rows.append_array([["Знак охоты","%d%%" % (18+3*talents[3]),C.COLORS.magic],
			["Щит защиты","%.0f" % (stats.health*(.22+.03*talents[5])+stats.damage*.5),C.COLORS.armor],
			["Вампиризм метки","%d%%" % (14+2*talents[6]),C.COLORS.health],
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
			var numeric_width := 182 if i == 1 else clampi(ceili(UI.bold.get_string_size(row[1],HORIZONTAL_ALIGNMENT_LEFT,-1,16).x)+7,82,132)
			var caption := UI.label(content,row[0],Rect2(x+12,y,266-numeric_width,34),15)
			var caption_width := caption.get_theme_font("font").get_string_size(row[0],HORIZONTAL_ALIGNMENT_LEFT,-1,15).x
			caption.add_theme_font_size_override("font_size",clampi(floori(15.0*(caption.size.x-2.0)/maxf(1.0,caption_width)),11,15))
			var label := UI.strong(UI.label(content,"",Rect2(x+283-numeric_width,y,numeric_width,34),16,row[2],HORIZONTAL_ALIGNMENT_RIGHT))
			label.name = "HeroStatValue%d" % i
			update_stat_number(label,row[1])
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
	UI.banner(content,Rect2(8,1,604,39))
	UI.heading(content,"%s  /  %s" % [C.SHORT[hero],C.slot_name(hero,slot)],Rect2(16,1,451,39),17)
	app.add_window_drag_handle(content,Rect2(8,1,459,39))
	UI.button(content,"‹ Назад",Rect2(473,6,127,29),close_slot,15)
	var old: Variant = game.gear(hero)[slot]
	var items: Array = game.s.bag.filter(func(item): return item.slot == slot and game.compatible(item,hero))
	items.sort_custom(func(a,b): return a.power > b.power if a.power != b.power else a.q > b.q)
	var chosen: Variant = old
	var maximum_page := maxi(0,ceili(items.size()/12.0)-1)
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
	for i in range(candidates_page*12,mini(items.size(),candidates_page*12+12)):
		var item: Dictionary = items[i]
		var pos := i%12
		var button := tile(item,hero,slot,Rect2(20+pos%3*95,92+floori(pos/3.0)*91,88,86),func(): choose_item(item.id))
		button.name = "Candidate%d" % pos
		button.text = ""
		button.icon = null
		UI.gear_button(button,C.RARITY_COLORS[item.q],true)
		UI.gear_art(button,app.gear_icon(hero,slot,item),Rect2(16,6,56,52),true)
		UI.strong(UI.label(button,"+%d" % item.power,Rect2(2,58,84,24),17,C.RARITY_COLORS[item.q],HORIZONTAL_ALIGNMENT_CENTER))
		draw_sockets(button,item,Vector2(5,23),14,true)
		if chosen == item:
			button.add_theme_stylebox_override("normal",UI.stone_box(UI.WINE,UI.GOLD,2))
	if maximum_page > 0:
		UI.button(content,"‹",Rect2(17,477,42,34),func(): slot_page(-1)).disabled = candidates_page == 0
		UI.button(content,"›",Rect2(98,477,42,34),func(): slot_page(1)).disabled = candidates_page == maximum_page
		UI.label(content,"%d/%d" % [candidates_page+1,maximum_page+1],Rect2(60,477,37,34),14,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)
	if old != null:
		var remove := UI.button(content,"Снять",Rect2(204,477,94,34),unequip,15)
		remove.disabled = game.used() >= game.capacity()
		remove.tooltip_text = "Сумка заполнена" if remove.disabled else "Переложить предмет в сумку"
	if chosen != null:
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		UI.put(content,scroll,Rect2(327,91,272,377))
		var details := ItemCard.make(item_card_data(chosen,hero),256,365)
		scroll.add_child(details)
		details.name = "ItemDetails"
		if Progression.sockets(chosen) > 0:
			UI.button(content,"Руны",Rect2(327,477,96,34),func(): open_runes(chosen.id),15)
		if chosen != old:
			var apply := UI.button(content,"Экипировать",Rect2(430,477,169,34) if Progression.sockets(chosen) else Rect2(327,477,272,34),func(): equip_choice(chosen.id,hero),15)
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
	var item: Dictionary = game.bag_item_by_id(id)
	if item.is_empty():
		return
	var worn: Variant = game.gear(hero)[item.slot]
	if worn != null and item.power < worn.power:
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
	app.add_window_drag_handle(content,Rect2(13,12,594,38))
	hero_picker(58,false,false)
	const ROW_STEP := 120
	talent_scroll = ScrollContainer.new()
	talent_scroll.name = "TalentScroll"
	talent_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UI.put(content,talent_scroll,Rect2(13,94,594,358))
	var tree := Control.new()
	var tiers: Array = game.talent_tiers(hero)
	tree.custom_minimum_size = Vector2(576,ROW_STEP*tiers.size()-6)
	talent_scroll.add_child(tree)
	var initial_offset := ROW_STEP*tiers.size() if talent_offset < 0 else talent_offset
	var current_scroll := talent_scroll
	current_scroll.set_deferred("scroll_vertical",initial_offset)
	current_scroll.get_v_scroll_bar().changed.connect(func():
		if is_instance_valid(current_scroll):
			current_scroll.scroll_vertical = initial_offset, CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	for visual_row in range(tiers.size()):
		var level := tiers.size()-1-visual_row
		var y := visual_row*ROW_STEP
		var row: Array = tiers[level]
		var unlocked := true
		for past in range(level):
			var total := 0
			for index in tiers[past]:
				total += game.rank(hero,index)
			unlocked = unlocked and total >= 5
		var panel := UI.plate(tree,Rect2(0,y,576,114),UI.SOFT_INK)
		panel.add_theme_stylebox_override("panel",UI.gradient_box(Color("#451725e3"),Color("#21111bd9"),Color("#896344")))
		UI.label(panel,["I","II","III","IV","V"][level],Rect2(10,26,105,32),22,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
		if level > 0:
			UI.label(panel,"◆" if unlocked else "Закрыта",Rect2(10,62,105,24),14,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)
		var left := 124 + (146 if row.size() == 2 else 0)/2.0
		for i in range(row.size()):
			var index: int = row[i]
			var data := C.talent(hero,index)
			var button := TalentButton.new()
			button.pressed.connect(buy_talent.bind(index))
			UI.put(panel,button,Rect2(left+i*146,6,139,102))
			button.name = "Talent%d" % index
			var price: int = game.talent_price(hero,index)
			button.disabled = not game.can_rank(hero,index) or game.s.gold < price
			button.add_theme_stylebox_override("normal",UI.gradient_box(Color("#4b3426"),Color("#291a21"),Color("#e4ab58"),2))
			button.add_theme_stylebox_override("disabled",UI.stone_box(Color("#271820"),Color("#745637")))
			UI.plate(button,Rect2(42,5,55,55),UI.INK,UI.GOLD)
			var icon := UI.picture(button,app.icon(C.talent_icon(hero,index)),Rect2(46,9,47,47))
			icon.name = "TalentIcon"
			var tint := UI.TEXT if not button.disabled else UI.DIM
			var heading := UI.strong(UI.label(button,data[0],Rect2(3,59,133,23),16,tint,HORIZONTAL_ALIGNMENT_CENTER))
			var heading_size := 16
			while heading_size > 12 and UI.bold.get_string_size(heading.text,HORIZONTAL_ALIGNMENT_LEFT,-1,heading_size).x > 132:
				heading_size -= 1
			heading.add_theme_font_size_override("font_size",heading_size)
			UI.plate(button,Rect2(13,82,113,1),Color(C.COLORS[data[2]],.67),Color.TRANSPARENT,0)
			var level_label := "%d/5" % game.rank(hero,index)
			if game.rank(hero,index) < 5:
				var cost: int = game.talent_point_cost(index)
				level_label += " · %s з." % app.grouped_gold(price) if cost == 1 else " · %sз · %dоч" % [app.grouped_gold(price),cost]
			UI.strong(UI.label(button,level_label,Rect2(3,83,133,18),13,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER)).name = "TalentRank"
			if game.rank(hero,index) >= 5:
				button.add_theme_stylebox_override("disabled",UI.gradient_box(Color("#694023"),Color("#301c19"),Color("#f8c269"),3))
				button.set_meta("talent_fx",2)
				UI.strong(UI.label(button,"МАКС",Rect2(100,8,32,20),10,Color("#ffe397"),HORIZONTAL_ALIGNMENT_CENTER)).name = "TalentMasteredBadge"
			elif not button.disabled:
				button.set_meta("talent_fx",1)
				button.add_theme_stylebox_override("normal",UI.gradient_box(Color("#36513c"),Color("#1c2921"),Color("#8edd8c"),3))
			if button.has_meta("talent_fx"):
				app.interface_fx.watch_talent(button)
			if not unlocked:
				button.modulate = Color("#a2938c")
			button.enable_talent_hover()
			button.talent_card = {"name":data[0],"color":C.COLORS[data[2]],"icon":icon.texture,
				"description":UI.description(data[1],C.COLORS[data[2]]),"locked":not unlocked,
				"rank":"Ранг %d/5 · %d оч. за улучшение" % [game.rank(hero,index),game.talent_point_cost(index)]}
	UI.plate(content,Rect2(13,471,594,53),UI.SOFT_INK)
	var reset := UI.button(content,"Бесплатный сброс",Rect2(20,478,245,39),respec,15,app.icon("ui_legacy"))
	reset.name = "TalentReset"
	reset.disabled = game.spent_talent_points(hero) == 0
	var reset_area := reset.get_rect()
	var badge := UI.banner(content,Rect2(389,reset_area.position.y,210,reset_area.size.y))
	UI.strong(UI.label(badge,"Свободные очки",Rect2(9,-1,143,39),16,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	UI.plate(badge,Rect2(153,8,2,23),UI.BORDER,Color.TRANSPARENT,0)
	var points := UI.strong(UI.label(badge,str(game.points(hero)),Rect2(157,-2,48,39),24,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	points.name = "TalentPoints"

func buy_talent(index: int) -> void:
	if game.buy_talent(game.selected,index):
		app.commit()

func respec() -> void:
	var hero: int = game.selected
	var frame := detail_frame("СБРОС ТАЛАНТОВ",310,true)
	frame.name = "TalentResetConfirmation"
	UI.picture(frame,app.hero_portrait(hero),Rect2(56,65,58,58),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	UI.heading(frame,C.HEROES[hero],Rect2(128,65,348,30),21,HORIZONTAL_ALIGNMENT_LEFT)
	UI.label(frame,"Все ранги талантов будут сброшены бесплатно.",Rect2(128,94,352,29),15,UI.TEXT)
	var refund := UI.plate(frame,Rect2(56,139,418,86),UI.INK,UI.BORDER,2)
	refund.add_theme_stylebox_override("panel",UI.gradient_box(Color("#522635"),UI.INK,UI.BORDER,2))
	UI.label(refund,"ВСЕ ПОТРАЧЕННЫЕ ОЧКИ",Rect2(0,8,209,23),14,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)
	UI.heading(refund,str(game.spent_talent_points(hero)),Rect2(0,33,209,41),28).name = "TalentPointsRefund"
	UI.plate(refund,Rect2(208,12,2,62),UI.BORDER,Color.TRANSPARENT,0)
	UI.label(refund,"75% ПОТРАЧЕННОГО ЗОЛОТА",Rect2(210,8,208,23),14,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)
	UI.heading(refund,app.grouped_gold(game.talent_refund(hero)),Rect2(210,33,208,41),28).name = "TalentGoldRefund"
	var cancel := UI.button(frame,"Отмена",Rect2(56,247,201,43),close_detail_popup,17)
	cancel.name = "CancelTalentReset"
	UI.button(frame,"Сбросить",Rect2(273,247,201,43),func(): apply_respec(hero),17).name = "ConfirmTalentReset"
	cancel.grab_focus()

func apply_respec(hero: int) -> void:
	close_detail_popup()
	if game.respec(hero):
		app.commit()

func draw_bag() -> void:
	var workshop := Workshop.new()
	workshop.pages = self
	workshop.game = game
	workshop.app = app
	UI.put(content,workshop,Rect2(0,0,620,GEAR_HEIGHT))
	workshop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	workshop.rail(content,workshop_mode)
	if workshop_mode >= 0:
		head(["РАЗБОР","МАГАЗИН","КРАФТ","МАГАЗИН · СНАРЯЖЕНИЕ","ПРОДАЖА"][workshop_mode])
		UI.button(content,"‹ Сумка",Rect2(15,6,98,25),func(): select_workshop(-1),14).name = "WorkshopReturn"
		workshop.draw(workshop_mode)
		return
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
	if full:
		summary += " · СУМКА ПОЛНА"
	UI.strong(UI.label(content,summary,Rect2(171,69,304,22),15,C.COLORS.damage if full else UI.DIM,HORIZONTAL_ALIGNMENT_RIGHT))
	var sort_button := UI.button(content,"Сортировка ▾",Rect2(483,69,123,22),open_inventory_sort,13)
	sort_button.name = "InventorySort"
	for tab in range(maxi(game.BAG_TAB_LIMIT,game.bag_tabs())):
		var button := UI.button(content,["I","II","III","IV"][tab],Rect2(14+tab*39,70,36,20),func(): select_bag_tab(tab),13)
		button.name = "InventoryTab%d" % tab
		button.toggle_mode = true
		button.set_pressed_no_signal(tab == bag_tab)
		button.disabled = tab >= game.bag_tabs()
		if game.s.bag.any(func(item): return item.get("new",false) and floori(float(item.get("cell",-1))/game.BAG_TAB_SIZE) == tab):
			UI.new_item_badge(button,Rect2(22,2,13,14))
		button.tooltip_text = "Открывается в Наследии → Сумка" if button.disabled else "Вкладка сумки · 54 ячейки"
		button.set_drag_forwarding(func(_position): return null,
			func(_position,data): return tab != bag_tab and can_drop_bag_item(data,first_free_tab_cell(tab)),
			func(_position,data):
				var destination := first_free_tab_cell(tab)
				if can_drop_bag_item(data,destination):
					ack_bag_view()
					bag_tab = tab
					drop_bag_item(data,destination))
	var cells: Dictionary = game.bag_cells()
	for slot_index in range(game.BAG_TAB_SIZE):
		var index: int = bag_tab*game.BAG_TAB_SIZE+slot_index
		var area := Rect2(16+slot_index%9*66,94+floori(slot_index/9.0)*64,BAG_CELL_SIZE,BAG_CELL_SIZE)
		if cells.has(index):
			var entry: Dictionary = cells[index]
			match entry.get("kind",""):
				"rune": draw_bag_rune(area,index,entry)
				"seal": draw_bag_seal(area,index,entry)
				"fragments","catalysts": draw_bag_supply(area,index,entry)
				_: draw_bag_item(entry,area,index)
		else:
			var color := Color("#3d2c37") if index >= capacity else Color("#735643")
			var cell := UI.plate(content,area,UI.SOFT_INK,color)
			cell.name = "EmptyBag%d" % index
			if index >= capacity:
				UI.label(content,"🔒",area,17,Color("#907a66"),HORIZONTAL_ALIGNMENT_CENTER)
			else:
				cell.mouse_filter = Control.MOUSE_FILTER_STOP
				UI.bag_hover(cell)
				add_bag_drag(cell,index,"","",null)
	var auto_button := UI.button(content,"Автоэкипировка %s · %s" % ["вкл." if game.s.auto else "выкл.",C.SHORT[game.selected]],Rect2(13,481,594,39),toggle_auto,15,app.icon("item0"))
	auto_button.name = "AutoEquip"

func open_inventory_sort() -> void:
	var menu := bag_menu_frame(Vector2(598,90),166)
	menu.name = "InventorySortMenu"
	UI.heading(menu,"СОРТИРОВКА СУМКИ",Rect2(10,6,298,31),17)
	for mode in range(3):
		var choice := CheckBox.new()
		choice.name = ["SortByPower","SortByType","SortOff"][mode]
		choice.text = ["По силе","По типу","Без сортировки"][mode]
		choice.set_pressed_no_signal(game.s.bagSortMode == mode)
		choice.add_theme_font_size_override("font_size",15)
		choice.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		choice.pressed.connect(func(): sort_bag(mode))
		UI.put(menu,choice,Rect2(20,43+mode*39,278,32))

func sort_bag(mode: int) -> void:
	close_detail_popup()
	if inventory_animation:
		return
	var before := inventory_positions()
	if bag_tab != 0:
		ack_bag_view()
	if mode == 2:
		game.restore_inventory_layout()
	else:
		game.sort_inventory(mode == 1)
	bag_tab = 0
	app.commit()
	animate_inventory_sort(before)

func select_bag_tab(index: int) -> void:
	if index != bag_tab:
		ack_bag_view()
	bag_tab = index
	refresh(true)

func first_free_tab_cell(tab: int) -> int:
	var cells: Dictionary = game.bag_cells()
	for destination in range(tab*game.BAG_TAB_SIZE,mini((tab+1)*game.BAG_TAB_SIZE,game.capacity())):
		if not cells.has(destination):
			return destination
	return -1

func make_bag_cell(area: Rect2, color: Color) -> Panel:
	var cell := InventoryCell.new()
	cell.clip_contents = true
	cell.mouse_filter = Control.MOUSE_FILTER_STOP
	cell.add_theme_stylebox_override("panel",UI.stone_box(UI.INK,color,3))
	UI.put(content,cell,area)
	UI.bag_hover(cell)
	return cell

func ack_bag_view() -> void:
	if page != 2 or bag_log or workshop_mode >= 0 or app.compact:
		return
	var changed := false
	for item: Dictionary in game.s.bag:
		var cell: int = item.get("cell",-1)
		if cell >= 0 and int(cell/game.BAG_TAB_SIZE) == bag_tab and item.erase("new"):
			changed = true
	if changed:
		game.changed()
		app.save_now()

func draw_bag_item(item: Dictionary, area: Rect2, index: int) -> void:
	var hero := item_hero(item,game.selected)
	var color: Color = C.RARITY_COLORS[item.q]
	var cell = make_bag_cell(area,color)
	cell.name = "Bag%d" % index
	cell.add_theme_stylebox_override("panel",UI.bag_background(color,3))
	cell.set_meta("gear_fx_id",item.id)
	cell.set_meta("inventory_motion_key","item:"+str(item.id))
	cell.tooltip_text = item.name
	cell.card_data = item_card_data(item,hero)
	var pinned: bool = game.item_pinned(item)
	cell.context_pressed.connect(func(point: Vector2): open_bag_menu(item.id,get_global_transform().affine_inverse()*point))
	cell.mouse_default_cursor_shape = Control.CURSOR_ARROW
	var art: Texture2D = app.gear_icon(hero,item.slot,item)
	var width := area.size.x-6
	UI.picture(cell,art,Rect2(Vector2(3,3),area.size-Vector2(6,6)),TextureRect.STRETCH_KEEP_ASPECT_COVERED).name = "ItemArt"
	if item.q == C.VOID:
		UI.gear_rarity_glow(cell,area.size,item.q)
	UI.plate(cell,Rect2(3,41,width,16),Color("#160e19d6"),Color.TRANSPARENT,0)
	UI.strong(UI.label(cell,"+%d" % item.power,Rect2(4,41,width-4,17),13,color,HORIZONTAL_ALIGNMENT_RIGHT))
	if pinned:
		var outline := UI.plate(cell,Rect2(Vector2.ZERO,area.size),Color.TRANSPARENT,UI.GOLD,3)
		outline.name = "PinnedOutline"
		UI.plate(cell,Rect2(3,3,14,13),UI.INK,UI.GOLD,1)
		UI.label(cell,"★",Rect2(3,2,14,14),11,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	if item.get("new",false):
		UI.new_item_badge(cell,Rect2(area.size.x-18,2,16,15))
		cell.mouse_entered.connect(func(): acknowledge_bag_item(item,cell),CONNECT_ONE_SHOT)
	draw_sockets(cell,item,Vector2(5,17),11)
	add_bag_drag(cell,index,"item",item.id,art)

func acknowledge_bag_item(item: Dictionary, cell: Control) -> void:
	if not item.erase("new"):
		return
	var badge := cell.get_node_or_null("NewItemBadge") as Control
	if badge != null:
		badge.hide()
		badge.queue_free()
	var page_has_new: bool = game.s.bag.any(func(entry):
		return entry.get("new",false) and floori(float(entry.get("cell",-1))/game.BAG_TAB_SIZE) == bag_tab)
	if not page_has_new:
		var current_tab := content.get_node_or_null("InventoryTab%d" % bag_tab)
		if current_tab != null and current_tab.has_node("NewItemBadge"):
			current_tab.get_node("NewItemBadge").hide()
	app.update_tab_alerts()
	app.save_now()

func bag_menu_frame(anchor: Vector2, height: int) -> Panel:
	close_detail_popup()
	detail_popup = UI.plate(self,Rect2(0,0,620,GEAR_HEIGHT),Color.TRANSPARENT,Color.TRANSPARENT,0)
	detail_popup.name = "BagMenuOverlay"
	detail_popup.z_index = 5
	detail_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	detail_popup.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.pressed:
			close_detail_popup())
	const WIDTH := 318
	var x := clampf(anchor.x+4,4,616-WIDTH)
	var y := anchor.y+4 if anchor.y+height+8 <= GEAR_HEIGHT else anchor.y-height-4
	var frame := UI.plate(detail_popup,Rect2(x,clampf(y,4,GEAR_HEIGHT-height-4),WIDTH,height),UI.PANEL,UI.GOLD,3)
	frame.mouse_filter = Control.MOUSE_FILTER_STOP
	UI.shade(frame,Rect2(3,3,WIDTH-6,height-6),PanelFog)
	UI.trim(frame,Rect2(0,0,WIDTH,height),25)
	UI.reveal(frame)
	return frame

const RUNE_ART := [preload("res://assets/rune_spark.svg"),preload("res://assets/rune_storm.svg"),preload("res://assets/rune_blood.svg"),preload("res://assets/rune_granite.svg")]

func draw_bag_rune(area: Rect2, index: int, entry: Dictionary) -> void:
	var code := int(entry.q)
	var color: Color = C.RARITY_COLORS[1+floori(code/4.0)]
	var cell = make_bag_cell(area,color)
	cell.name = "RuneCell%d" % index
	cell.set_meta("inventory_motion_key",game.inventory_entry_key(entry))
	cell.add_theme_stylebox_override("panel",UI.bag_background(color,3))
	cell.tooltip_text = game.rune_label(code)
	cell.tip = "[b]Руна «%s»[/b]\n%s\nПКМ · Выбрать предмет или перетащи руну на вещь" % [UI.colored(game.rune_label(code),color),game.rune_text(code)]
	UI.picture(cell,RUNE_ART[code%4],Rect2(5,3,50,50))
	UI.strong(UI.label(cell,"×%d" % entry.count,Rect2(4,38,51,18),14,color,HORIZONTAL_ALIGNMENT_RIGHT))
	cell.context_pressed.connect(func(_point): select_rune_target(code))
	add_bag_drag(cell,index,"rune","",RUNE_ART[code%4])

func popup_list(frame: Control, y: int, height: int) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UI.put(frame,scroll,Rect2(12,y,294,height))
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	return list

func select_rune_target(code: int) -> void:
	var frame := bag_menu_frame(Vector2(147,50),408)
	UI.heading(frame,game.rune_label(code),Rect2(8,9,260,32),17)
	UI.button(frame,"×",Rect2(274,11,30,30),close_detail_popup,19)
	UI.label(frame,game.rune_text(code)+" · Выбери предмет",Rect2(12,46,294,29),14,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	var list := popup_list(frame,83,310)
	for hero in [game.selected]+game.s.partySlots.filter(func(h): return h >= 0 and h != game.selected)+[-1]:
		var pieces: Array = game.s.bag if hero < 0 else game.gear(hero)
		for item in pieces:
			if item == null or game.sockets(item) <= item.get("runes",[]).size():
				continue
			var title: String = ("Сумка" if hero < 0 else C.SHORT[hero])+" · "+item.name
			var row := UI.button(list,title,Rect2(0,0,270,42),func(): confirm_rune(item.id,code),14)
			row.custom_minimum_size = Vector2(0,42)
			row.clip_text = true
			app.hover_hint.bind_text(row,title)
	if list.get_child_count() == 0:
		UI.label(list,"Нет подходящих свободных гнёзд",Rect2(0,0,270,40),14,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)

func draw_sockets(parent: Control, item: Dictionary, start: Vector2, side: int, bind_menu := false) -> void:
	if bind_menu and Progression.sockets(item) > 0:
		parent.gui_input.connect(func(event: InputEvent):
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
				parent.accept_event()
				open_runes(item.id))
	var stones: Array = item.get("runes",[])
	for i in Progression.sockets(item):
		var pos := start + Vector2(i%2, floori(i/2.0))*(side+2)
		var k := int(stones[i]) if i < stones.size() else -1
		var tint: Color = Progression.RUNE_COLORS[k%4] if k >= 0 else Color("#bc9a67")
		var hole := UI.plate(parent,Rect2(pos,Vector2.ONE*side),Color("#110b14"),tint,2)
		hole.name = "Socket%d" % i
		if k >= 0:
			var gem := ColorRect.new()
			gem.color = tint
			gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
			UI.put(hole,gem,Rect2(Vector2.ONE*side*.5,Vector2.ONE*side*.48))
			gem.rotation = PI/4
			gem.position.y -= side*.34

func open_runes(id: String) -> void:
	var item: Dictionary = game.rune_item(id) if id != "" else {}
	if id != "" and item.is_empty():
		close_detail_popup()
		return
	var frame := bag_menu_frame(Vector2(147,50),408)
	frame.name = "RunePanel"
	UI.banner(frame,Rect2(9,9,300,35))
	UI.heading(frame,"РУНЫ",Rect2(12,9,292,35),18)
	UI.button(frame,"×",Rect2(274,11,30,30),close_detail_popup,19)
	var stones: Array = item.get("runes",[])
	var count := Progression.sockets(item) if id != "" else 0
	if count:
		UI.label(frame,item.name,Rect2(10,48,298,23),14,C.RARITY_COLORS[item.q],HORIZONTAL_ALIGNMENT_CENTER)
		for i in count:
			var k := int(stones[i]) if i < stones.size() else -1
			var hole := UI.button(frame,"◇" if k < 0 else "",Rect2(159-count*25+i*50+4,77,42,42),func(): edit_rune(id,i,true),21)
			hole.disabled = k < 0
			if k >= 0:
				UI.picture(hole,RUNE_ART[k%4],Rect2(3,3,36,36))
				var full: bool = game.s.runeStock[k]%game.STACK_LIMIT == 0 and game.used() >= game.capacity()
				hole.disabled = full
				app.hover_hint.bind_text(hole,game.rune_label(k)+" · "+game.rune_text(k)+(" · Освободи место в сумке" if full else ""))
		UI.label(frame,"Нажми на руну в гнезде, чтобы вынуть",Rect2(6,122,306,23),13,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		UI.label(frame,"Открой вещь в отряде или нажми ПКМ\nпо ней в сумке и выбери «Руны».\nБожественный · 1   Запредельный · 2\nПустотный · 3–4",Rect2(9,48,300,95),14,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	var list := popup_list(frame,148,200)
	for k in range(game.s.runeStock.size()-1,-1,-1):
		if game.s.runeStock[k] <= 0:
			continue
		var color: Color = C.RARITY_COLORS[1+floori(k/4.0)]
		var row := UI.button(list,"",Rect2(0,0,272,46),func(): confirm_rune(id,k))
		row.name = "Rune%d" % k
		row.custom_minimum_size = Vector2(0,46)
		row.disabled = stones.size() >= count
		UI.picture(row,RUNE_ART[k%4],Rect2(3,3,40,40))
		UI.strong(UI.label(row,game.rune_label(k),Rect2(45,2,193,20),14,color))
		UI.label(row,game.rune_text(k),Rect2(45,21,198,21),14,UI.TEXT)
		UI.label(row,"×%d" % game.s.runeStock[k],Rect2(229,6,40,34),15,color,HORIZONTAL_ALIGNMENT_RIGHT)
	if list.get_child_count() == 0:
		UI.label(list,"В сумке пока нет рун",Rect2(0,0,270,40),15,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(frame,"Шанс за бой · 0,0335%   Босс · 0,67%\nБонусы одинаковых рун складываются",Rect2(6,351,306,44),13,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)


func rune_block_reason(item: Dictionary, code: int) -> String:
	if item.is_empty() or code < 0 or code >= game.s.runeStock.size() or game.s.runeStock[code] <= 0:
		return "Предмет или руна уже недоступны"
	if not game.sockets(item):
		return "У предмета нет гнёзд для рун"
	var stones: Array = item.get("runes",[])
	if stones.size() >= game.sockets(item):
		return "Все гнёзда заняты"
	return ""

func confirm_rune(id: String, code: int) -> void:
	var item: Dictionary = game.rune_item(id)
	var reason := rune_block_reason(item,code)
	var frame := bag_menu_frame(Vector2(147,109),296)
	frame.name = "RuneConfirmation"
	UI.banner(frame,Rect2(9,9,300,35))
	UI.heading(frame,"ВСТАВИТЬ РУНУ?" if reason.is_empty() else "РУНА НЕ ПОДХОДИТ",Rect2(9,9,300,35),17)
	if item.is_empty() or code < 0 or code >= game.s.runeStock.size():
		close_detail_popup()
		return
	var tint: Color = C.RARITY_COLORS[item.q]
	UI.plate(frame,Rect2(59,56,66,66),UI.INK,C.RARITY_COLORS[1+floori(code/4.0)],2)
	UI.picture(frame,RUNE_ART[code%4],Rect2(63,60,58,58))
	UI.heading(frame,"›",Rect2(130,56,58,66),32)
	UI.plate(frame,Rect2(193,56,66,66),UI.INK,tint,2)
	UI.picture(frame,app.gear_icon(item_hero(item,game.selected),item.slot,item),Rect2(197,60,58,58))
	UI.strong(UI.label(frame,game.rune_label(code),Rect2(8,126,302,23),16,Progression.RUNE_COLORS[code%4],HORIZONTAL_ALIGNMENT_CENTER))
	UI.label(frame,game.rune_text(code),Rect2(8,149,302,22),15,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	UI.strong(UI.label(frame,item.name,Rect2(5,178,308,23),14,tint,HORIZONTAL_ALIGNMENT_CENTER))
	var summary := "+%d   ·   Гнёзда  %d → %d из %d" % [item.power,item.get("runes",[]).size(),item.get("runes",[]).size()+1,game.sockets(item)]
	var status := UI.label(frame,summary if reason.is_empty() else reason,Rect2(6,204,306,25),14,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)
	UI.button(frame,"Отмена",Rect2(12,243,142,40),close_detail_popup,16).name = "CancelRune"
	var accept := UI.button(frame,"Вставить",Rect2(164,243,142,40),func():
		var error := rune_block_reason(game.rune_item(id),code)
		if not error.is_empty():
			status.text = error
			return
		edit_rune(id,code,false),16)
	accept.name = "ConfirmRune"
	accept.disabled = not reason.is_empty()

func edit_rune(id: String, index: int, remove: bool) -> void:
	var success: bool = game.remove_rune(id,index) if remove else game.socket_rune(id,index)
	if success:
		game.apply_inventory_sort()
		app.commit()
		refresh(true)
	open_runes(id)

func open_bag_menu(id: String, anchor: Vector2) -> void:
	var item: Dictionary = game.bag_item_by_id(id)
	if item.is_empty():
		return
	var slots := Progression.sockets(item)
	var menu := bag_menu_frame(anchor,204 if slots else 165)
	if slots:
		UI.button(menu,("Вставить руну · %d/%d" if item.get("runes",[]).size() < slots else "Управление рунами · %d/%d") % [item.get("runes",[]).size(),slots],Rect2(8,161,302,34),func(): open_runes(id),16).name = "BagRunes"
	menu.name = "BagItemMenu"
	UI.banner(menu,Rect2(8,8,302,33))
	UI.strong(UI.label(menu,item.name,Rect2(17,8,284,33),15,C.RARITY_COLORS[item.q],HORIZONTAL_ALIGNMENT_CENTER))
	var pinned: bool = game.item_pinned(item)
	var equip := UI.button(menu,"Экипировать на героя  ›",Rect2(8,46,302,34),func(): open_bag_equip(id,anchor),16)
	equip.name = "BagEquipMenu"
	equip.disabled = compatible_bag_heroes(item).is_empty()
	var sell := UI.button(menu,"Продать  ·  %s зол." % app.grouped_gold(game.sale_price(item)),Rect2(8,85,302,32),func(): open_sale([id],false),15,app.icon("coin"))
	sell.name = "BagSellItem"
	sell.disabled = pinned
	sell.tooltip_text = "Сними закрепление, чтобы продать." if pinned else ""
	var lock := UI.button(menu,"★  Снять закрепление" if pinned else "☆  Закрепить",Rect2(8,122,302,34),func():
		close_detail_popup()
		if game.set_item_pinned(id,not pinned):
			sale_selection.erase(id)
			app.commit(),16)
	if item.has("runes"):
		lock.disabled = true
		lock.text = "Защищено рунами"
		sell.tooltip_text = "Сначала извлеки руны."
	lock.name = "BagPinItem"
	equip.grab_focus()

func compatible_bag_heroes(item: Dictionary) -> Array:
	var heroes := []
	for hero in range(C.HEROES.size()):
		if game.available(hero) and game.compatible(item,hero):
			heroes.append(hero)
	return heroes

func open_bag_equip(id: String, anchor: Vector2) -> void:
	var item: Dictionary = game.bag_item_by_id(id)
	if item.is_empty():
		close_detail_popup()
		return
	var heroes := compatible_bag_heroes(item)
	var menu := bag_menu_frame(anchor,51+heroes.size()*47)
	menu.name = "BagEquipChoices"
	UI.button(menu,"‹ Назад",Rect2(8,8,112,32),func(): open_bag_menu(id,anchor),15)
	UI.heading(menu,"ЭКИПИРОВАТЬ",Rect2(126,8,178,32),16)
	for index in range(heroes.size()):
		var hero: int = heroes[index]
		var worn: Variant = game.gear(hero)[item.slot]
		var row := UI.button(menu,"",Rect2(8,43+index*47,302,43),func(): equip_from_bag(id,hero),15)
		row.name = "BagEquipHero%d" % hero
		UI.picture(row,app.hero_portrait(hero) if worn == null else app.gear_icon(hero,item.slot,worn),Rect2(6,5,33,33),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		UI.strong(UI.label(row,C.HEROES[hero],Rect2(47,2,247,20),15,C.HERO_COLORS[hero]))
		var current := "Сейчас · пустой слот" if worn == null else "%s · +%d" % [worn.name,worn.power]
		var current_label := UI.label(row,current,Rect2(47,22,247,18),13,UI.DIM if worn == null else C.RARITY_COLORS[worn.q])
		current_label.name = "CurrentGear"
		row.tooltip_text = current

func equip_from_bag(id: String, hero: int) -> void:
	close_detail_popup()
	equip_choice(id,hero)

func draw_bag_supply(area: Rect2, index: int, stack: Dictionary) -> void:
	var fragments: bool = stack.kind == "fragments"
	var kind := "Осколки" if fragments else "Катализатор"
	var color: Color = C.RARITY_COLORS[stack.q]
	var cell := make_bag_cell(area,color)
	cell.name = "SupplyCell%d" % index
	cell.set_meta("inventory_motion_key",game.inventory_entry_key(stack))
	cell.tooltip_text = kind
	cell.tip = "[b]%s[/b] · %s\nВ стопке: %d / %d\nИспользуется в крафте." % [
		kind,UI.colored(C.RARITY[stack.q],color),stack.count,game.STACK_LIMIT]
	var texture: Texture2D = Workshop.SALVAGE_ICON if fragments else Workshop.CATALYST_ICON
	var art := UI.picture(cell,texture,Rect2(6,2,40,37))
	art.modulate = Color.WHITE.lerp(color,.48)
	UI.plate(cell,Rect2(3,36,46,13),UI.INK,Color.TRANSPARENT,0)
	UI.strong(UI.label(cell,"×%d" % stack.count,Rect2(3,34,46,16),13,color,HORIZONTAL_ALIGNMENT_RIGHT)).name = "StackCount"
	cell.mouse_default_cursor_shape = Control.CURSOR_ARROW
	add_bag_drag(cell,index,stack.kind,"",texture)

func draw_bag_seal(area: Rect2, index: int, stack: Dictionary) -> void:
	if seal_art == null:
		seal_art = AtlasTexture.new()
		seal_art.atlas = app.icon("seal")
		seal_art.region = Rect2(7,1,34,46)
		seal_art.filter_clip = true
	var cell = make_bag_cell(area,UI.GOLD)
	cell.name = "SealCell" if stack.stack == 0 else "SealCell%d" % stack.stack
	cell.set_meta("inventory_motion_key",game.inventory_entry_key(stack))
	cell.tooltip_text = "Печать призыва"
	cell.tip = "[b]Печать призыва Пустого короля[/b]\nВ стопке: %d / %d · Всего: %d\nРасходуется при вызове босса на десятом этапе." % [stack.count,game.STACK_LIMIT,game.s.seals]
	var width := area.size.x-4
	UI.picture(cell,seal_art,Rect2(2,2,width,40)).name = "SealArt"
	UI.plate(cell,Rect2(2,37,width,13),Color("#231421ed"),Color.TRANSPARENT)
	UI.strong(UI.label(cell,"Печать ×%d" % stack.count,Rect2(2,36,width,15),10,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	cell.mouse_default_cursor_shape = Control.CURSOR_ARROW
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
	var payload := {"kind":kind,"bag_item":id,"cell":cell}
	if kind == "rune":
		payload.code = game.bag_cells().get(cell,{}).get("q",-1)
	return payload

func can_drop_bag_item(data: Variant, cell: int) -> bool:
	return data is Dictionary and data.get("kind") in ["item","seal","fragments","catalysts","rune"] and data.get("cell") != cell and cell >= 0 and cell < game.capacity()

func drop_bag_item(data: Variant, cell: int) -> void:
	if not can_drop_bag_item(data,cell):
		return
	var cells: Dictionary = game.bag_cells()
	var target: Dictionary = cells.get(cell,{})
	if data.kind == "rune" and target.has("id"):
		var code := int(data.get("code",cells.get(data.cell,{}).get("q",-1)))
		confirm_rune(target.id,code)
		return
	if data.kind == "item" and target.get("kind") == "rune":
		confirm_rune(data.bag_item,target.q)
		return
	var moved: bool = game.move_bag_item(data.bag_item,cell) if data.kind == "item" else game.move_inventory_stack(data.cell,cell,data.kind)
	if moved:
		app.call_deferred("commit")

func clean_sale_selection() -> void:
	var keep := {}
	for item in game.s.bag:
		if sale_selection.has(item.id) and not game.item_pinned(item):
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
	if show_log:
		ack_bag_view()
	bag_log = show_log
	log_page = 0
	refresh(true)

func toggle_sale_item(id: String) -> void:
	var item: Dictionary = game.bag_item_by_id(id)
	if item.is_empty() or game.item_pinned(item):
		return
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

func sell_marked() -> void:
	clean_sale_selection()
	if not sale_selection.is_empty():
		open_sale(sale_selection.keys(),false)

func open_sale(ids: Array, whole_bag: bool) -> void:
	var items: Array = game.s.bag.filter(func(item): return item.id in ids and not game.item_pinned(item))
	if items.is_empty():
		close_detail_popup()
		return
	var available_ids := items.map(func(item): return item.id)
	var amount := 0
	for item in items:
		amount += game.sale_price(item)
	var frame := detail_frame("БЫСТРАЯ ПРОДАЖА" if whole_bag else "ПРОДАЖА ПРЕДМЕТОВ",309,true)
	frame.name = "SaleConfirmation"
	UI.label(frame,"Предметы со всех вкладок сумки" if whole_bag else ("Предмет из сумки" if items.size() == 1 else "Отмеченные предметы из сумки"),Rect2(29,66,472,26),17,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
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
	if ids.is_empty():
		close_detail_popup()
		return
	var items: Array = game.s.bag.filter(func(item): return item.id in ids and not game.item_pinned(item))
	var amount := 0
	for item in items:
		amount += game.sale_price(item)
	if items.size() != ids.size() or amount != expected:
		open_sale(ids,whole_bag)
		return
	var effects := snapshot_trade_effects(items,false)
	game.sell_bag(ids,false)
	for id in ids:
		sale_selection.erase(id)
	close_detail_popup()
	finish_inventory_trade(ids,effects,false)

func draw_map() -> void:
	if game.s.abyss:
		draw_abyss_map()
		return
	head("КАРТА")
	UI.plate(content,MAP_IMAGE.grow(1),UI.INK,UI.GOLD)
	var map_art := UI.picture(content,CAMPAIGN_MAP,MAP_IMAGE)
	map_art.name = "WorldMapArt"
	map_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if game.s.hardcore:
		map_art.modulate = Color("#f1c3a3") if game.s.hell else Color("#eed6d7")
		var corruption := UI.shade(content,MAP_IMAGE,HardcoreMap)
		corruption.name = "HellCorruption" if game.s.hell else "HardcoreCorruption"
		corruption.material.set_shader_parameter("intensity",.83 if game.s.hell else .62)
		if game.s.hell:
			corruption.material.set_shader_parameter("inferno",1.0)
			corruption.material.set_shader_parameter("shadow_tint",Color("#47121b"))
			corruption.material.set_shader_parameter("vein_tint",Color("#ff853b"))
	var title_width := 334 if game.s.hardcore else 257
	UI.plate(content,Rect2(17,41,title_width,23),Color("#24121dcc"))
	var map_title := "АД  ◆  ПЕПЕЛ ЖЕЛЕЗНОЙ КОРОНЫ" if game.s.hell else ("ХАРДКОР  ◆  ОСКВЕРНЁННЫЕ ЗЕМЛИ" if game.s.hardcore else "Земли Железной короны")
	UI.heading(content,map_title,Rect2(24,41,title_width-14,23),14 if game.s.hardcore else 15,HORIZONTAL_ALIGNMENT_LEFT)
	var event_kind: int = game.s.worldEventKind
	var event_zone: int = game.s.worldEventZone if game.s.worldEventHour >= 0 else -1
	if event_zone >= 0:
		var color: Color = game.WORLD_EVENT_COLORS[event_kind]
		var ribbon := UI.plate(content,Rect2(309,351,286,48),Color("#23172bee"),color.darkened(.28),2)
		UI.picture(ribbon,app.icon(game.WORLD_EVENT_ICONS[event_kind]),Rect2(7,9,30,30))
		UI.strong(UI.label(ribbon,"%d · %s" % [event_zone+1,game.WORLD_EVENT_TITLES[event_kind]],Rect2(43,3,179,22),14,color))
		UI.label(ribbon,game.WORLD_EVENT_BONUSES[event_kind].strip_edges(),Rect2(43,25,232,18),13,UI.TEXT)
		UI.strong(UI.label(ribbon,"%d мин" % game.event_minutes_left(),Rect2(222,3,56,22),14,color,HORIZONTAL_ALIGNMENT_RIGHT)).name = "WorldEventTimer"
		ribbon.tooltip_text = C.ZONES[event_zone]
		ribbon.name = "WorldEventRibbon"
	var scale := MAP_IMAGE.size/CAMPAIGN_MAP.get_size()
	map_buttons.clear()
	for i in range(MAP_EMBLEMS.size()):
		var emblem: Rect2 = MAP_EMBLEMS[i]
		var marker_size := emblem.size*scale
		var button := UI.button(content,"",Rect2(MAP_IMAGE.position+emblem.position*scale,marker_size),func(): preview_zone(i),13)
		var locked: bool = i > game.s.frontier
		button.name = "Zone%d" % i
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		for style in ["normal","hover","pressed","focus"]:
			button.add_theme_stylebox_override(style,StyleBoxEmpty.new())
		var marker := Marker.new()
		marker.name = "Crown" if i == 9 else "Medallion"
		marker.hardcore = game.s.hardcore
		marker.current = game.s.stage == i
		marker.selected = viewed == i
		marker.cleared = not locked and game.s.cleared[i]
		marker.locked = locked
		UI.put(button,marker,Rect2(Vector2.ZERO,marker_size))
		button.tooltip_text = "%d · %s" % [i+1,C.ZONES[i]]
		if locked:
			button.tooltip_text += " · закрыто"
		elif i == game.s.stage:
			button.tooltip_text += " · вы здесь"
		if marker.cleared:
			button.tooltip_text += " · пройдено"
		if i == event_zone:
			var color: Color = game.WORLD_EVENT_COLORS[event_kind]
			var chip := UI.plate(button,Rect2(marker_size.x-10,marker_size.y*.48,25,25),UI.INK,color,2)
			chip.name = "WorldEventMarker"
			chip.add_theme_stylebox_override("panel",UI.gradient_box(Color("#422437"),UI.INK,color,2))
			UI.picture(chip,app.icon(game.WORLD_EVENT_ICONS[event_kind]),Rect2(3,3,19,19))
			button.tooltip_text += "\n"+game.WORLD_EVENT_TITLES[event_kind]+" · "+game.WORLD_EVENT_BONUSES[event_kind].strip_edges()
		map_buttons.append(button)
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
	var caption := "Перейти"
	if viewed == game.s.stage:
		caption = "Вы уже здесь"
	elif viewed > game.s.frontier:
		caption = "Локация закрыта"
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
	draw_difficulty_controls()

func draw_abyss_map() -> void:
	head("БЕЗДНА")
	map_buttons.clear()
	UI.plate(content,MAP_IMAGE.grow(1),Color("#1a112b"),Color("#c795ff"),3)
	var map_art := UI.picture(content,app.icon("worldmap"),MAP_IMAGE)
	map_art.modulate = Color("#715199")
	var fog := UI.shade(content,MAP_IMAGE,HardcoreMap)
	fog.material.set_shader_parameter("shadow_tint",Color("#271539"))
	fog.material.set_shader_parameter("vein_tint",Color("#bc73ff"))
	var card := UI.plate(content,Rect2(61,124,498,194),Color("#211431f2"),Color("#c795ff"),3)
	UI.trim(card,Rect2(Vector2.ZERO,card.size),29)
	UI.heading(card,"БЕСКОНЕЧНАЯ ЦЕПЬ БОССОВ",Rect2(14,17,470,40),23).add_theme_color_override("font_color",Color("#e4c0ff"))
	UI.label(card,"Каждый следующий босс сильнее предыдущего.",Rect2(22,71,454,32),17,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	UI.label(card,"Забег идёт до поражения или выхода из режима.",Rect2(22,109,454,32),16,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	UI.strong(UI.label(card,"Рекорд · %s" % game.abyss_record_label(),Rect2(22,150,454,28),16,Color("#d0a0ff"),HORIZONTAL_ALIGNMENT_CENTER))
	UI.plate(content,Rect2(9,439,602,83),UI.INK,UI.BORDER)
	UI.label(content,"Побеждено боссов · %d" % game.s.abyssWave,Rect2(19,453,230,31),16,Color("#d0a0ff"))
	var start := UI.button(content,"Забег идёт" if game.s.abyssActive else "Начать забег",Rect2(242,453,199,49),app.summon_boss,16)
	start.name = "AbyssStart"
	start.disabled = game.s.abyssActive
	UI.button(content,"Сохранить",Rect2(450,446,153,31),manual_save,14).name = "Save"
	UI.button(content,"Файлы сохранения",Rect2(450,482,153,31),open_transfers,13).name = "SaveFiles"
	draw_difficulty_controls()

func draw_difficulty_controls() -> void:
	difficulty = UI.button(content,game.difficulty_name()+"  ▾",Rect2(448,404,157,24),toggle_difficulty,12)
	difficulty.name = "Difficulty"
	if game.s.abyss:
		difficulty.add_theme_stylebox_override("normal",UI.gradient_box(Color("#632e87"),Color("#291239"),Color("#d0a0ff"),3))
	elif game.s.hell:
		difficulty.add_theme_stylebox_override("normal",UI.gradient_box(Color("#c84220"),Color("#3a1014"),Color("#ff9562"),3))
	elif game.s.hardcore:
		difficulty.add_theme_stylebox_override("normal",UI.gradient_box(Color("#a93432"),Color("#3c101d"),Color("#ff9d6d"),3))
	difficulty.tooltip_text = "У сложностей отдельный прогресс."
	if not difficulty_open:
		return
	UI.plate(content,Rect2(448,302,157,100),UI.INK,UI.GOLD)
	var normal := UI.button(content,"Обычная",Rect2(451,305,151,21),func(): switch_difficulty(0),12)
	normal.name = "NormalOption"
	var hard := UI.button(content,"Хардкор" if game.s.hardcoreUnlocked else "Хардкор · закрыт",Rect2(451,329,151,21),func(): switch_difficulty(1),12)
	hard.name = "HardcoreOption"
	hard.disabled = not game.s.hardcoreUnlocked or game.profile_access_level() < 8
	hard.tooltip_text = UI.profile_lock_hint("Хардкор",8)+"\nЗаверши обычную кампанию." if hard.disabled else ""
	var hell := UI.button(content,"Ад" if game.abyss_unlocked() else "Ад · закрыт",Rect2(451,353,151,21),func(): switch_difficulty(3),12)
	hell.name = "HellOption"
	hell.disabled = not game.abyss_unlocked()
	hell.add_theme_stylebox_override("normal",UI.gradient_box(Color("#a3351e"),Color("#321017"),Color("#f68c54"),2))
	hell.tooltip_text = "Заверши Хардкор." if hell.disabled else "Усиленные враги, больше золота и опыта, более редкая и сильная добыча."
	var unlocked: bool = game.abyss_unlocked() and game.profile_access_level() >= 12
	var abyss := UI.button(content,"Бездна" if unlocked else "Бездна · закрыта",Rect2(451,377,151,21),func(): switch_difficulty(2),12)
	abyss.name = "AbyssOption"
	abyss.disabled = not unlocked
	abyss.add_theme_color_override("font_color",Color("#d0a0ff"))
	abyss.add_theme_stylebox_override("normal",UI.gradient_box(Color("#572575"),Color("#24112f"),Color("#a673d4"),2))
	abyss.tooltip_text = UI.profile_lock_hint("Бездна",12)+"\nПобеди финального босса на Хардкоре." if not unlocked else "Боссы подряд · рекорд времени\nДобыча по силе этапов 9–10 Ада."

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
	detail_popup.z_index = 100
	detail_popup.z_as_relative = false
	var frame := UI.plate(detail_popup,Rect2(45,(GEAR_HEIGHT-height)*.5,530,height),UI.PANEL,UI.GOLD,3)
	UI.shade(frame,Rect2(3,3,524,height-6),PanelFog)
	UI.trim(frame,Rect2(0,0,530,height),44)
	UI.banner(frame,Rect2(10,10,510,43))
	UI.heading(frame,title,Rect2(29,10,472 if centered else 439,43),22,HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT)
	var close := UI.button(frame,"×",Rect2(478,16,34,31),close_detail_popup,20)
	close.name = "CloseDetail"
	close.grab_focus()
	UI.reveal(frame)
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

func odds_text(chance: float, format := "%.3f") -> String:
	if chance > 0.0 and float(format % (chance*100)) == 0.0:
		format = "%.8f"
	var percent := (format % (chance*100)).rstrip("0").rstrip(".")
	return percent.replace(".",",")+" %"

func show_loot(expanded := -1) -> void:
	if expanded >= C.VOID:
		expanded = -1
	var frame := detail_frame("Добыча · "+C.ZONES[viewed],500 if expanded >= 0 else 350)
	frame.position.y = 17
	frame.name = "LootTable"
	var mode: String = game.difficulty_name()
	UI.label(frame,mode+"  ·  Шанс за одного поверженного врага",Rect2(21,59,490,28),15,UI.DIM)
	UI.plate(frame,Rect2(15,91,500,29),Color("#341927"),Color("#866244"))
	UI.strong(UI.label(frame,"Редкость",Rect2(27,91,155,29),14))
	UI.strong(UI.label(frame,"Мобы" if viewed < 9 else "Без мобов",Rect2(179,91,92,29),14,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER))
	UI.strong(UI.label(frame,"Босс",Rect2(277,91,92,29),14,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER))
	UI.strong(UI.label(frame,"Сила",Rect2(381,91,103,29),14,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER))
	for tier in range(C.VOID-1,-1,-1):
		var y := 125+(C.VOID-1-tier)*35
		var height := 31
		var color: Color = C.RARITY_COLORS[tier]
		var row := UI.button(frame,"",Rect2(15,y,500,height),func(): show_loot(-1 if expanded == tier else tier))
		row.name = "LootRarity%d" % tier
		row.add_theme_stylebox_override("normal",UI.stone_box(Color("#241522").lerp(color,.18 if expanded == tier else .08),color.darkened(.30 if expanded == tier else .48)))
		row.add_theme_stylebox_override("hover",UI.stone_box(Color("#241522").lerp(color,.24),color))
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
	UI.plate(frame,Rect2(15,340,500,144),UI.SOFT_INK,color.darkened(.42))
	UI.strong(UI.label(frame,"Предмет",Rect2(27,341,260,25),14,color))
	UI.strong(UI.label(frame,"С моба" if viewed < 9 else "Без мобов",Rect2(288,341,94,25),14,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER))
	UI.strong(UI.label(frame,"С босса",Rect2(388,341,100,25),14,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER))
	var scroll := ScrollContainer.new()
	scroll.name = "LootItems"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UI.put(frame,scroll,Rect2(21,368,487,110))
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
			item.add_theme_stylebox_override("panel",UI.stone_box(Color("#2a1925"),color.darkened(.62),1))
			list.add_child(item)
			UI.picture(item,app.gear_icon(owner,slot),Rect2(5,2,29,29))
			var title := UI.label(item,C.item_name(owner,slot,tier),Rect2(42,0,216,33),14,color)
			title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			for column in range(2):
				var chance: float = game.item_loot_odds(column == 1,tier,slot,viewed,owner)
				var value := UI.strong(UI.label(item,odds_text(chance,"%.5f"),Rect2(267+100*column,0,94,33),14,UI.TEXT if chance > 0 else UI.DIM,HORIZONTAL_ALIGNMENT_CENTER))
				value.name = "BossOdds" if column == 1 else "MobOdds"

func travel() -> void:
	if game.travel_from_map(viewed):
		difficulty_open = false
		app.commit()

func switch_difficulty(index: int) -> void:
	difficulty_open = false
	if (game.enter_abyss() if index == 2 else game.set_difficulty(index == 1,index == 3)):
		viewed = game.s.stage
		app.commit()
	else:
		refresh(true)

func draw_party() -> void:
	var starter: bool = game.s.starterPending
	head("ВЫБЕРИ ПЕРВОГО ГЕРОЯ" if starter else "СОСТАВ ОТРЯДА  ·  %d / %d" % [C.PARTY_LIMIT-game.s.partySlots.count(-1),C.PARTY_LIMIT])
	for position in range(C.PARTY_LIMIT):
		var hero: int = game.s.partySlots[position]
		var x := 10+(C.PARTY_LIMIT-1-position)*201
		var locked: bool = position >= game.party_capacity()
		var color: Color = C.HERO_COLORS[hero] if hero >= 0 else UI.BORDER
		var box := UI.plate(content,Rect2(x,45,196,105),UI.SOFT_INK,color)
		UI.strong(UI.label(box,POSITION_NAMES[position],Rect2(7,6,182,23),14,color,HORIZONTAL_ALIGNMENT_CENTER))
		var title: String = "Открой ещё героя" if locked else ("Пустое место" if hero < 0 else C.SHORT[hero]+" · Ур. %d" % game.hero_level(hero))
		var slot_button := UI.button(box,title,Rect2(7,33,182,59),func(): select_party_slot(position),15,app.hero_portrait(hero) if hero >= 0 else null)
		slot_button.name = "PartySlot%d" % position
		slot_button.disabled = locked
		slot_button.add_theme_constant_override("icon_max_width",36)
	UI.plate(content,Rect2(10,156,600,28),UI.INK,UI.BORDER)
	UI.label(content,"Первый герой бесплатный. «Инфо» покажет навыки." if starter else "Очки выбора покупаются в Наследии. Нажми «Открыть».",Rect2(18,156,402,28),14,UI.DIM)
	UI.strong(UI.label(content,"ОЧКИ ВЫБОРА · %d" % game.hero_choices(),Rect2(406,156,195,28),16,UI.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)).name = "HeroChoices"
	var synergy_panel := UI.button(content,"",Rect2(10,190,600,30),func(): open_synergy_codex(),13)
	synergy_panel.name = "PartySynergies"
	synergy_panel.add_theme_stylebox_override("normal",UI.ornate_box(Color("#3a2419"),Color("#c87936")))
	synergy_panel.add_theme_stylebox_override("hover",UI.ornate_box(Color("#512b1b"),Color("#f0a04e")))
	synergy_panel.add_theme_stylebox_override("pressed",UI.ornate_box(Color("#5a2c20"),Color("#ffd18b")))
	synergy_panel.tooltip_text = "Открыть справочник всех пяти синергий, условий активации и боевых бонусов."
	var synergy_emblem := UI.plate(synergy_panel,Rect2(6,3,24,24),Color("#4b2b18"),Color("#d9823c"),1)
	UI.strong(UI.label(synergy_emblem,"✦",Rect2(0,0,24,24),15,Color("#ffb56a"),HORIZONTAL_ALIGNMENT_CENTER))
	var synergy_text: String = game.synergy_summary()
	var synergy_caption := "АКТИВНО: "+synergy_text if not synergy_text.is_empty() else "Соберите двух героев с одинаковой ролью"
	UI.strong(UI.label(synergy_panel,synergy_caption,Rect2(38,1,438,28),12,Color("#ffd39a"),HORIZONTAL_ALIGNMENT_CENTER))
	UI.strong(UI.label(synergy_panel,"ВСЕ СВЯЗКИ ›",Rect2(478,1,114,28),10,Color("#f0b76e"),HORIZONTAL_ALIGNMENT_CENTER))
	roster_scroll = ScrollContainer.new()
	roster_scroll.name = "HeroRoster"
	roster_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UI.put(content,roster_scroll,Rect2(10,224,603,296))
	var roster := Control.new()
	roster_scroll.add_child(roster)
	roster_scroll.set_deferred("scroll_vertical",roster_offset)
	var groups := HERO_GROUPS + [
		["В РАЗРАБОТКЕ",range(C.HERO_IDS.size(),C.HERO_IDS.size()+3)]
	]
	var positions := {}
	var top := 0
	for group: Array in groups:
		UI.banner(roster,Rect2(0,top,583,28))
		UI.heading(roster,group[0],Rect2(8,top,568,28),16,HORIZONTAL_ALIGNMENT_LEFT)
		top += 34
		for index in range(group[1].size()):
			positions[group[1][index]] = Vector2i(index%2*294,top+floori(index/2.0)*170)
		top += ceili(group[1].size()/2.0)*170
	roster.custom_minimum_size = Vector2(585,top)
	for hero: int in positions:
		var x: int = positions[hero].x
		var y: int = positions[hero].y
		var card := UI.plate(roster,Rect2(x,y,289,162),UI.SOFT_INK,UI.BORDER)
		if hero >= C.HERO_IDS.size():
			card.name = "FutureHero%d" % (hero-C.HERO_IDS.size()+1)
			UI.heading(card,"?",Rect2(0,30,289,48),35)
			UI.label(card,"В разработке",Rect2(0,89,289,28),16,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)
			continue
		var recruited: bool = game.available(hero)
		var position: int = game.party_position(hero)
		var color: Color = C.HERO_COLORS[hero]
		card.add_theme_stylebox_override("panel",UI.stone_box(UI.SOFT_INK,color if position >= 0 else UI.BORDER))
		var portrait := UI.picture(card,app.hero_portrait(hero),Rect2(6,6,84,150),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		if not recruited and not starter:
			portrait.modulate = Color("#a298aa")
		var identity := UI.strong(UI.label(card,C.HEROES[hero],Rect2(96,7,187,42),15,UI.GOLD))
		identity.name = "HeroIdentity%d" % hero
		identity.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		identity.tooltip_text = C.HEROES[hero]
		UI.label(card,C.HERO_CLASSES[hero],Rect2(96,50,187,21),13,color)
		var status: String = "Открытие · 3 очка" if hero == C.Expansion.SERAPH else ("Доступен для старта" if starter else "Открытие · 1 очко")
		if recruited:
			status = "Ур. %d · %s" % [game.hero_level(hero),"место %d" % (position+1) if position >= 0 else "резерв · 40% XP"]
		UI.label(card,status,Rect2(96,74,187,22),15,UI.DIM)
		var select := UI.button(card,"Начать" if starter else ("В отряд" if recruited else "Открыть"),Rect2(96,111,105,35),func():
			if starter or not recruited:
				confirm_recruit(hero)
			else:
				choose_slot_for_hero(hero),14)
		select.name = ("PlaceHero%d" if recruited and not starter else "RecruitHero%d") % hero
		select.disabled = not recruited and game.hero_choices() < game.recruit_cost(hero)
		var inspect := UI.button(card,"Инфо",Rect2(207,111,75,35),func(): open_hero_info(hero),14)
		inspect.name = "InfoHero%d" % hero

func synergy_role_name(role: String) -> String:
	match role:
		"tank": return "ТАНК"
		"melee": return "БЛИЖНИЙ БОЙ"
		"ranged": return "ДАЛЬНИЙ БОЙ"
		"support": return "ПОДДЕРЖКА"
		"magic": return "МАГИЯ"
	return role.to_upper()

func synergy_role_count(role: String) -> int:
	var count := 0
	for hero: int in game.s.partySlots.slice(0,game.party_capacity()):
		if game.available(hero) and C.has_role(hero,role):
			count += 1
	return count

func synergy_role_members(role: String) -> String:
	var names: Array[String] = []
	for hero in range(C.HERO_ROLE_TAGS.size()):
		if C.has_role(hero,role):
			names.append(C.SHORT[hero])
	return ", ".join(names)

func open_synergy_codex() -> void:
	var frame := detail_frame("СИНЕРГИИ ОТРЯДА",520,true)
	frame.name = "SynergyCodex"
	UI.label(frame,"Пять связок · условия, подходящие герои и точные эффекты",Rect2(18,57,494,23),13,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)
	var scroll := ScrollContainer.new()
	scroll.name = "SynergyCollection"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	UI.put(frame,scroll,Rect2(13,86,504,350))
	var list := VBoxContainer.new()
	list.name = "SynergyRows"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",5)
	scroll.add_child(list)
	for index in range(C.SYNERGIES.size()):
		var synergy: Dictionary = C.SYNERGIES[index]
		var required: int = int(synergy.required)
		var count: int = synergy_role_count(str(synergy.role))
		var active: bool = count >= required
		var edge := Color("#d9823c") if active else Color("#725b52")
		var fill := Color("#3d241b") if active else Color("#211922")
		var row := Panel.new()
		row.name = "SynergyEntry%d" % index
		row.custom_minimum_size = Vector2(490,64)
		row.add_theme_stylebox_override("panel",UI.stone_box(fill,edge,2))
		list.add_child(row)
		var emblem := UI.plate(row,Rect2(8,14,34,34),Color("#4b2b18") if active else Color("#29202a"),edge,1)
		UI.strong(UI.label(emblem,"✦",Rect2(0,0,34,34),18,Color("#ffbd72") if active else UI.DIM,HORIZONTAL_ALIGNMENT_CENTER))
		var title := UI.strong(UI.label(row,str(synergy.name),Rect2(50,3,310,20),15,UI.GOLD if active else UI.TEXT))
		title.name = "SynergyTitle%d" % index
		var status_text := "АКТИВНА · %d/%d" % [count,required] if active else "ЕЩЁ %d · %d/%d" % [required-count,count,required]
		var status := UI.strong(UI.label(row,status_text,Rect2(360,4,122,18),10,Color("#ffb56a") if active else UI.DIM,HORIZONTAL_ALIGNMENT_RIGHT))
		status.name = "SynergyStatus%d" % index
		var effect := UI.label(row,str(synergy.desc),Rect2(50,24,430,18),12,UI.TEXT if active else UI.DIM)
		effect.name = "SynergyEffect%d" % index
		var requirement := "УСЛОВИЕ: %d героя · %s · Подходят: %s" % [required,synergy_role_name(str(synergy.role)),synergy_role_members(str(synergy.role))]
		var role_line := UI.label(row,requirement,Rect2(50,44,430,16),10,Color("#d8ad83") if active else UI.DIM)
		role_line.name = "SynergyRequirement%d" % index
	UI.label(frame,"Бонусы складываются. Один герой может входить сразу в несколько связок.",Rect2(20,441,490,23),11,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)

func open_relic_picker(slot_index: int) -> void:
	var frame := detail_frame("РЕЛИКВИИ · СЛОТ %d" % (slot_index+1),520)
	frame.name = "RelicPicker"
	var unlocked_count: int = game.s.relics.count(true)
	UI.label(frame,"Уникальная коллекция · открыто %d из %d · реликвии не продаются и не теряются." % [unlocked_count,C.RELICS.size()],Rect2(20,57,490,24),12,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER)
	var scroll := ScrollContainer.new()
	scroll.name = "RelicCollection"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	UI.put(frame,scroll,Rect2(13,84,504,364))
	var list := VBoxContainer.new()
	list.name = "RelicRows"
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation",4)
	scroll.add_child(list)
	for index in range(C.RELICS.size()):
		var relic: Dictionary = C.RELICS[index]
		var unlocked: bool = game.relic_unlocked(index)
		var equipped_slot: int = game.s.relicSlots.find(index)
		var accent: Color = C.RELIC_RED if unlocked else UI.BORDER
		var normal_style := UI.stone_box(UI.SOFT_INK,accent,1)
		var hover_style := UI.stone_box(Color("#38202a") if unlocked else Color("#29242c"),C.RELIC_RED.lightened(.25) if unlocked else Color("#9b8995"),2)
		var row := TipButton.new()
		row.name = "RelicEntry%d" % index
		row.custom_minimum_size = Vector2(504,58)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.focus_mode = Control.FOCUS_NONE
		row.text = ""
		row.add_theme_stylebox_override("normal",normal_style)
		row.add_theme_stylebox_override("hover",hover_style)
		row.add_theme_stylebox_override("pressed",hover_style)
		row.add_theme_stylebox_override("disabled",normal_style)
		list.add_child(row)
		var art := UI.picture(row,app.icon(relic.icon),Rect2(7,7,44,44))
		art.name = "RelicIcon%d" % index
		if not unlocked:
			art.modulate = Color("#706873")
		var title := UI.strong(UI.label(row,relic.name,Rect2(60,4,308,21),14,C.RELIC_RED if unlocked else UI.DIM))
		title.name = "RelicName%d" % index
		var description: String = relic.desc if unlocked else str(relic.unlock)
		var desc := UI.label(row,description,Rect2(60,25,308,29),12,UI.TEXT if unlocked else UI.DIM)
		desc.name = "RelicDescription%d" % index
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		desc.clip_text = false
		var action := "В СЛОТЕ %d" % (equipped_slot+1) if equipped_slot == slot_index else ("ПЕРЕНЕСТИ" if equipped_slot >= 0 else "УСТАНОВИТЬ")
		if not unlocked:
			action = "ЗАКРЫТА"
		var status := UI.strong(UI.label(row,action,Rect2(382,13,112,32),11,C.RELIC_RED if unlocked else UI.DIM,HORIZONTAL_ALIGNMENT_CENTER))
		status.name = "RelicStatus%d" % index
		row.tooltip_text = relic.name
		row.tip = "[b][color=#e4515d]%s[/color][/b]\n%s\n[color=#c9b5a2]%s[/color]" % [relic.name,description,"Уникальная реликвия · общий эффект для всего отряда" if unlocked else "Откройте условие, чтобы добавить её в коллекцию."]
		row.pressed.connect(func():
			if unlocked and equipped_slot != slot_index:
				choose_relic(slot_index,index)
		)
		row.mouse_entered.connect(func():
			art.modulate = Color.WHITE if unlocked else Color("#a99daa")
		)
		row.mouse_exited.connect(func():
			art.modulate = Color.WHITE if unlocked else Color("#706873")
		)
	var remove := UI.button(frame,"Снять реликвию из слота",Rect2(18,466,494,40),func(): choose_relic(slot_index,-1),15)
	remove.name = "RemoveRelic"
	remove.disabled = int(game.s.relicSlots[slot_index]) < 0

func choose_relic(slot_index: int, relic_id: int) -> void:
	if game.equip_relic(slot_index,relic_id):
		close_detail_popup()
		app.commit()

func show_starter_guide() -> void:
	var frame := detail_frame("ПЕРВЫЙ ГЕРОЙ",308,true)
	frame.name = "StarterGuide"
	UI.heading(frame,"С кем начнётся поход?",Rect2(25,63,480,38),24)
	var instructions := UI.label(frame,"Выбери любого героя из списка. Открой «Инфо», чтобы посмотреть его роль и навыки.",Rect2(40,113,450,58),17,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var notice := UI.label(frame,"После выбора вкладка «Герои» снова откроется на 3-м уровне профиля.",Rect2(48,180,434,54),16,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var proceed := UI.button(frame,"К выбору героя",Rect2(139,247,252,42),close_detail_popup,17)
	proceed.name = "StarterGuideContinue"
	proceed.grab_focus()

func confirm_recruit(hero: int) -> void:
	var starter: bool = game.s.starterPending
	var frame := detail_frame("НАЧАТЬ ПОХОД" if starter else "ОТКРЫТЬ ГЕРОЯ",237,true)
	UI.heading(frame,C.HEROES[hero],Rect2(20,66,490,40),22)
	UI.label(frame,"Этот герой возглавит первый отряд." if starter else ("Стоимость · 3 очка выбора" if hero == C.Expansion.SERAPH else "Стоимость · 1 очко выбора"),Rect2(28,114,474,36),17,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	UI.button(frame,"Отмена",Rect2(50,175,205,40),close_detail_popup,17).grab_focus()
	UI.button(frame,"Начать поход" if starter else "Открыть",Rect2(275,175,205,40),func():
		if game.recruit_hero(hero):
			close_detail_popup()
			if starter:
				app.switch_page(0)
			app.commit(),17).name = "ConfirmRecruitHero"

func choose_slot_for_hero(hero: int) -> void:
	if not game.available(hero) or game.s.starterPending:
		return
	var current: int = game.party_position(hero)
	var frame := detail_frame("В отряд · "+C.SHORT[hero],322)
	frame.name = "HeroSlotPicker"
	UI.label(frame,"Выбери позицию героя",Rect2(22,55,486,33),16,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	for position in range(C.PARTY_LIMIT):
		var member: int = game.s.partySlots[position]
		var locked: bool = position >= game.party_capacity()
		var status: String = "Место закрыто" if locked else ("Пустое место" if member < 0 else C.SHORT[member])
		if position == current:
			status = "Текущая позиция"
		elif member >= 0 and not locked:
			status = ("Обмен с " if current >= 0 else "Заменить: ")+C.SHORT[member]
		var portrait: Texture2D = app.hero_portrait(member) if member >= 0 else null
		var button := UI.button(frame,"%s   ·   %s" % [POSITION_NAMES[position],status],
			Rect2(23,92+position*70,484,58),func(): assign_slot(position,hero),16,portrait)
		button.name = "ChooseHeroSlot%d" % position
		button.add_theme_constant_override("icon_max_width",38)
		button.disabled = locked or position == current

func select_party_slot(position: int) -> void:
	var frame := detail_frame(POSITION_NAMES[position],462)
	frame.name = "PartyPicker"
	UI.label(frame,"Назначить героя на место %d" % (position+1),Rect2(23,61,478,30),16,UI.DIM)
	var scroll := ScrollContainer.new()
	scroll.name = "PartyPickerRoster"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	UI.put(frame,scroll,Rect2(17,100,496,294))
	var list := Control.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var top := 0
	for group: Array in HERO_GROUPS:
		var members: Array = group[1].duplicate()
		members.sort_custom(func(a,b): return game.available(a) and not game.available(b))
		UI.banner(list,Rect2(0,top,474,26))
		UI.heading(list,group[0],Rect2(10,top,454,26),15,HORIZONTAL_ALIGNMENT_LEFT)
		top += 30
		for i in range(members.size()):
			var hero: int = members[i]
			var current: int = game.party_position(hero)
			var owned: bool = game.available(hero)
			var status := "Закрыт"
			if owned:
				status = "Место %d" % (current+1) if current >= 0 else "Резерв · 40% XP"
			var area := Rect2(i%2*239,top+floori(i/2.0)*62,235,57)
			var button := UI.button(list,"",area,assign_slot.bind(position,hero))
			button.name = "AssignHero%d" % hero
			button.disabled = not owned or current == position
			button.tooltip_text = C.HEROES[hero]
			UI.picture(button,app.hero_portrait(hero),Rect2(6,5,39,47),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
			UI.strong(UI.label(button,C.SHORT[hero],Rect2(53,5,175,23),16,UI.GOLD))
			if owned:
				status += "  ·  Ур. %d" % game.hero_level(hero)
			UI.label(button,status,Rect2(53,28,177,22),13,UI.DIM if current < 0 else Color("#92e1b4"))
			if not owned:
				button.modulate = Color("#948693")
		top += ceili(members.size()/2.0)*62+5
	list.custom_minimum_size = Vector2(0,top)
	var reserve := UI.button(frame,"Освободить место",Rect2(17,405,496,42),func(): assign_slot(position,-1),16)
	reserve.name = "EmptyPartySlot"
	reserve.disabled = game.s.partySlots[position] < 0 or game.s.partySlots.count(-1) >= C.PARTY_LIMIT-1

func assign_slot(position: int, hero: int) -> void:
	if game.assign_party(position,hero):
		close_detail_popup()
		app.commit()

func open_hero_info(hero: int) -> void:
	var frame := detail_frame(C.HEROES[hero],506)
	frame.name = "HeroInfo"
	var role_color: Color = C.HERO_COLORS[hero]
	UI.plate(frame,Rect2(13,66,182,214),UI.INK,role_color)
	var portrait := UI.picture(frame,framed_portrait(hero),Rect2(16,69,176,208),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	portrait.name = "HeroInfoPortrait"
	UI.trim(frame,Rect2(13,66,182,214),25)
	UI.plate(frame,Rect2(13,289,182,198),UI.SOFT_INK,UI.BORDER)
	UI.strong(UI.label(frame,C.HERO_CLASSES[hero],Rect2(23,300,162,28),15,role_color)).name = "HeroInfoRole"
	var lore := UI.safe(HERO_BIOS[hero] if hero < C.Expansion.FIRST else C.Expansion.BIOS[hero-C.Expansion.FIRST])
	if hero >= C.Expansion.FIRST:
		var passive: Array = C.Expansion.PASSIVES[hero-C.Expansion.FIRST]
		lore = "[b][color=#f0cb8c]"+passive[0]+"[/color][/b]\n"+passive[1]+"\n\n"+lore
	var biography := UI.text(frame,lore,Rect2(23,331,162,147),14)
	biography.scroll_active = true
	biography.mouse_filter = Control.MOUSE_FILTER_PASS
	UI.strong(UI.label(frame,"БОЕВЫЕ НАВЫКИ",Rect2(211,62,300,28),16,UI.GOLD))
	for slot in range(3):
		var index := hero*3+slot
		var ability: Array = C.ACTIVE[index]
		var y := 92+slot*132
		var card := UI.plate(frame,Rect2(207,y,310,125),UI.SOFT_INK,UI.BORDER)
		card.name = "HeroInfoSkill%d" % slot
		UI.picture(card,app.icon(ability[2]),Rect2(10,9,33,33))
		UI.strong(UI.label(card,ability[0],Rect2(53,8,184,34),16,UI.TEXT))
		UI.label(card,"Пассивный" if index in C.PASSIVE_SKILLS else "Откат %dс" % C.COOLDOWNS[index],Rect2(228,8,70,34),13,UI.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
		var description := UI.text(card,UI.description(ability[1],C.COLORS[ability[3]]),Rect2(11,43,287,77),14)
		description.add_theme_stylebox_override("normal",StyleBoxEmpty.new())
		description.scroll_active = true
		description.mouse_filter = Control.MOUSE_FILTER_PASS

func draw_legacy() -> void:
	head("НАСЛЕДИЕ")
	var tree := preload("res://scripts/legacy_tree.gd").new()
	tree.name = "LegacyTree"
	tree.pages = self
	tree.camera = legacy_camera
	tree.zoom = legacy_zoom
	tree.position = Vector2(11,42)
	tree.size = Vector2(598,483)
	content.add_child(tree)
	UI.trim(content,Rect2(10,41,600,485),29)

func legacy_icon(key: String) -> Texture2D:
	var index := C.LEGACY.keys().find(key)
	return legacy_jewel(index)

func legacy_jewel(index: int) -> Texture2D:
	if legacy_badges.has(index):
		return legacy_badges[index]
	var atlas := LEGACY_JEWELS.get_image()
	var cell := atlas.get_size()/Vector2i(4,2)
	var crop := atlas.get_region(Rect2i(Vector2i(index%4,floori(index/4.0))*cell,cell))
	crop.resize(128,128,Image.INTERPOLATE_LANCZOS)
	crop.convert(Image.FORMAT_RGBA8)
	var pentagon := PackedVector2Array(LEGACY_PENTAGON)
	for y in range(128):
		for x in range(128):
			if not Geometry2D.is_point_in_polygon(Vector2(x+.5,y+.5),pentagon):
				crop.set_pixel(x,y,Color.TRANSPARENT)
	var texture := ImageTexture.create_from_image(crop)
	legacy_badges[index] = texture
	return texture

func open_wardrobe(hero: int) -> void:
	var supported := Wardrobe.supports(hero)
	var frame := detail_frame("Гардероб · "+C.SHORT[hero],488 if supported else 252)
	frame.name = "WardrobeFrame"
	if not supported:
		UI.heading(frame,"Гардероб в разработке",Rect2(26,103,478,54),24)
		return
	var wardrobe := Wardrobe.new()
	wardrobe.name = "Wardrobe"
	wardrobe.pages = self
	wardrobe.hero = hero
	wardrobe.position = Vector2(9,61)
	wardrobe.size = Vector2(512,414)
	frame.add_child(wardrobe)

func confirm_legacy(key: String, tier: int, segment := 0) -> void:
	close_legacy_popup()
	var definition: Array = C.LEGACY[key]
	var rank: int = game.legacy_rank(key,tier)
	var limit := C.legacy_limit(key,tier)
	var price: int = game.legacy_price(key,tier)
	var next_price: int = game.legacy_next_price(key,tier)
	var title: String = C.SPECIAL[key][0] if tier == 4 else LEGACY_TIERS[tier]
	var recruitment := key == "slots" and tier == 0
	var start_rank := 0 if segment == 0 else 1+segment*3
	if recruitment:
		title = "Набор %d" % (segment+1)
		limit = mini(limit,start_rank+(4 if segment == 0 else 3))-start_rank
		if rank < start_rank:
			price = -1
		rank = clampi(rank-start_rank,0,limit)
		if rank == limit:
			price = -1
			next_price = -1
	legacy_popup = UI.plate(self,Rect2(0,0,620,GEAR_HEIGHT),Color("#100913a9"),Color.TRANSPARENT)
	legacy_popup.name = "LegacyPopup"
	legacy_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	legacy_popup.z_index = 4
	var frame := UI.plate(legacy_popup,Rect2(63,103,494,330),UI.PANEL,UI.GOLD)
	UI.reveal(frame)
	frame.add_theme_stylebox_override("panel",UI.ornate_box(UI.PANEL,UI.GOLD))
	UI.banner(frame,Rect2(9,9,476,40))
	UI.heading(frame,"%s · %s" % [definition[0],title],Rect2(15,9,464,40),21)
	UI.plate(frame,Rect2(17,65,68,68),UI.INK,Color(definition[7]))
	UI.picture(frame,legacy_icon(key),Rect2(23,71,56,56))
	UI.strong(UI.label(frame,"Ранг %d / %d" % [rank,limit],Rect2(99,60,363,26),15,Color(definition[7])))
	UI.text(frame,UI.description(C.legacy_effect(key,tier),Color(definition[7])),Rect2(99,90,371,96),16)
	var price_plate := UI.plate(frame,Rect2(17,190,460,55),Color("#352123"),UI.GOLD,2)
	var price_caption := "Следующий ранг" if next_price < 0 else "Стоимость улучшения"
	UI.strong(UI.label(price_plate,price_caption,Rect2(13,0,234,55),16,UI.GOLD))
	if next_price >= 0:
		UI.picture(price_plate,app.icon("legacy_gold"),Rect2(244,14,27,27))
	var amount: String = "Максимум" if next_price < 0 else ("Закрыто" if recruitment and price < 0 else app.grouped_gold(next_price)+" зол.")
	var amount_label := UI.strong(UI.label(price_plate,amount,Rect2(275,0,170,55),20,UI.GOLD,HORIZONTAL_ALIGNMENT_RIGHT))
	amount_label.name = "LegacyPrice"
	var note := ""
	if next_price >= 0 and price < 0:
		note = "Заверши предыдущий набор." if recruitment else "Требуется ранг %d на предыдущей ступени." % C.legacy_required(key,tier)
	elif price >= 0 and game.s.gold < price:
		note = "Не хватает %s золота." % app.grouped_gold(price-game.s.gold)
	UI.label(frame,note,Rect2(20,247,454,28),14,UI.DIM,HORIZONTAL_ALIGNMENT_CENTER).name = "LegacyPriceNote"
	var cancel := UI.button(frame,"‹ Назад",Rect2(17,277,224,40),close_legacy_popup,17)
	cancel.name = "LegacyCancel"
	var buy := UI.button(frame,"Улучшить",Rect2(253,277,224,40),func(): buy_legacy(key,tier),17,app.icon("legacy_gold"))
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

func debug_caption() -> String:
	return "Рыцарь · ур. %d   ·   %s зол.   ·   Печати %d   ·   Области %d" % [game.s.level,app.grouped_gold(game.s.gold),game.s.seals,game.s.frontier+1]

func debug_modifier_caption(value: float) -> String:
	return "×"+("%.2f" % value).rstrip("0").rstrip(".").replace(".",",")

func draw_debug() -> void:
	head("ДЕБАГ")
	UI.button(content,"‹ Настройки",Rect2(14,7,125,24),func(): app.switch_page(7),14)
	var status := UI.banner(content,Rect2(10,43,600,40),true)
	debug_summary = UI.strong(UI.label(status,debug_caption(),Rect2(10,0,580,40),17,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	var money := UI.plate(content,Rect2(10,91,600,105),UI.INK,UI.BORDER)
	UI.heading(money,"ЗОЛОТО",Rect2(10,3,179,26),16,HORIZONTAL_ALIGNMENT_LEFT)
	var amounts := [[1000,"+1 000"],[100000,"+100 000"],[1000000,"+1 000 000"]]
	for index in range(amounts.size()):
		var amount: Array = amounts[index]
		var button := UI.button(money,amount[1],Rect2(9+index*119,31,112,32),func():
			game.debug_gold(amount[0]); app.commit(),14)
		if index == 0:
			button.name = "Debug1"
	var field := LineEdit.new()
	field.name = "DebugGoldAmount"
	field.placeholder_text = "Сумма"
	field.max_length = 12
	UI.put(money,field,Rect2(10,69,301,28))
	for index in range(2):
		var sign := 1 if index == 0 else -1
		UI.button(money,"Начислить" if sign > 0 else "Списать",Rect2(319+index*135,69,128,28),func():
			if field.text.strip_edges().is_valid_int():
				game.debug_gold(sign*clampi(field.text.to_int(),0,1_000_000_000))
				app.commit(),14)
	var modifiers := UI.plate(content,Rect2(10,204,600,159),UI.INK,UI.BORDER)
	UI.heading(modifiers,"МОДИФИКАТОРЫ БОЯ",Rect2(10,3,348,27),16,HORIZONTAL_ALIGNMENT_LEFT)
	UI.button(modifiers,"Сбросить ×1",Rect2(458,5,131,25),func():
		for index in range(3):
			game.set_debug_multiplier(index,1.0)
		app.commit()
		refresh(true),13)
	for index in range(3):
		var y := 38+index*38
		UI.label(modifiers,["Входящий урон · доп.","Шанс выпадения вещей","Золото за бой"][index],Rect2(12,y,208,29),15,UI.TEXT)
		var value := UI.strong(UI.label(modifiers,debug_modifier_caption(game.s.debugModifiers[index]),Rect2(520,y,66,29),16,UI.GOLD,HORIZONTAL_ALIGNMENT_RIGHT))
		var slider := HSlider.new()
		slider.name = "DebugMultiplier%d" % index
		slider.min_value = 1.0 if index == 0 else 0.0
		slider.max_value = 10.0
		slider.step = .25
		slider.value = game.s.debugModifiers[index]
		slider.add_theme_stylebox_override("slider",UI.stone_box(UI.INK,UI.BORDER,2))
		slider.add_theme_stylebox_override("grabber_area",UI.stone_box(UI.WINE,UI.GOLD_EDGE,1))
		slider.add_theme_icon_override("grabber",preload("res://assets/gothic_slider.png"))
		slider.add_theme_icon_override("grabber_highlight",preload("res://assets/gothic_slider.png"))
		slider.value_changed.connect(func(amount: float):
			game.set_debug_multiplier(index,amount)
			value.text = debug_modifier_caption(amount)
			app.save_now())
		UI.put(modifiers,slider,Rect2(226,y,288,29))
	var actions := [["Ур. рыцаря +1","lv+"],["Ур. рыцаря −1","lv-"],["Талант +1","point"],
		["Предмет +1","item"],["Убрать предмет","item-"],["Печать +1","seal"],
		["Вылечить отряд","heal"],["Открыть область","zone"]]
	for index in range(actions.size()):
		var action: Array = actions[index]
		UI.button(content,action[0],Rect2(12+index%4*149,373+floori(index/4.0)*44,142,38),func(): debug_action(action[1]),14)
	var unlock_costumes := UI.button(content,"Открыть все костюмы",Rect2(12,461,190,27),func(): app.debug_costumes(true),13)
	unlock_costumes.name = "DebugUnlockCostumes"
	unlock_costumes.disabled = game.s.bondCostumesDebug
	var relock_costumes := UI.button(content,"Вернуть ограничения",Rect2(211,461,190,27),func(): app.debug_costumes(false),13)
	relock_costumes.name = "DebugRelockCostumes"
	relock_costumes.disabled = not game.s.bondCostumesDebug
	relock_costumes.tooltip_text = "Возвращает требования привязанности. Костюмы, открытые обычным путём, остаются."
	UI.button(content,"Сбросить весь прогресс",Rect2(410,461,200,27),show_progress_reset,13).name = "OpenProgressReset"
	var profile := UI.plate(content,Rect2(12,493,598,35),UI.INK,UI.BORDER)
	var level: int = game.profile_level()
	UI.heading(profile,"ПРОФИЛЬ · УР. %d" % level,Rect2(65,0,468,35),17)
	var lower := UI.button(profile,"−1",Rect2(6,3,51,29),func(): debug_profile_level(-1),17)
	lower.name = "DebugProfileDown"
	lower.disabled = level == 1
	UI.button(profile,"+1",Rect2(541,3,51,29),func(): debug_profile_level(1),17).name = "DebugProfileUp"

var effects_page := false

func monitor_caption(index: int) -> String:
	var dims := DisplayServer.screen_get_size(index)
	return "Экран %d   ·   %d × %d" % [index+1,dims.x,dims.y]

func monitor_options() -> void:
	var count := DisplayServer.get_screen_count()
	var height := mini(258,20+count*44)
	var frame := bag_menu_frame(Vector2(268,159),height)
	frame.name = "MonitorOptions"
	var list := popup_list(frame,10,height-20)
	for i in count:
		var check := CheckBox.new()
		check.name = "Screen%d" % i
		check.text = monitor_caption(i)
		style_setting_check(check)
		check.custom_minimum_size.y = 40
		check.button_pressed = i == get_window().current_screen
		check.pressed.connect(func():
			close_detail_popup()
			app.choose_monitor(i)
			refresh(true))
		list.add_child(check)

func settings_slider(title: String, id: String, y: int, low: int, high: int, value: int, action: Callable) -> void:
	UI.label(content,title,Rect2(32,y,194,36),16,UI.TEXT)
	var percent := UI.strong(UI.label(content,"%d%%" % value,Rect2(523,y,63,36),17,UI.GOLD,HORIZONTAL_ALIGNMENT_RIGHT))
	var slider := HSlider.new()
	slider.name = id
	slider.min_value = low
	slider.max_value = high
	slider.step = 5 if id == "DialogueScaleSlider" else 1
	slider.value = value
	style_settings_slider(slider)
	UI.put(content,slider,Rect2(230,y+4,286,28))
	slider.value_changed.connect(func(v: float):
		percent.text = "%d%%" % roundi(v)
		if id != "ZoomSlider" or (not slider.has_meta("drag_zoom") and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
			action.call(roundi(v)))
	slider.drag_started.connect(func(): slider.set_meta("drag_zoom",true))
	slider.drag_ended.connect(func(_changed):
		slider.remove_meta("drag_zoom")
		if id == "ZoomSlider":
			action.call(roundi(slider.value))
		app.save_window_preferences())

func draw_settings() -> void:
	head("НАСТРОЙКИ")
	for i in 2:
		var tab := UI.button(content,["Окно и экран","Эффекты и уведомления"][i],Rect2(10+i*304,44,296,39),func():
			effects_page = i == 1
			refresh(true),17)
		tab.name = ["WindowSettings","EffectsSettings"][i]
		tab.toggle_mode = true
		tab.set_pressed_no_signal(effects_page == (i == 1))
	UI.plate(content,Rect2(10,92,600,183),UI.INK)
	UI.plate(content,Rect2(10,284,600,181),UI.INK)
	if effects_page:
		UI.heading(content,"Эффекты боя",Rect2(28,101,555,32),19,HORIZONTAL_ALIGNMENT_LEFT)
		setting_check("Вспышки умений и магические ауры","CombatFX",142,app.combat_fx,func(on):
			app.combat_fx = on
			app.battle.combat_fx = on
			app.save_window_preferences())
		setting_check("Свечение синергии отряда","SynergyFX",182,app.synergy_fx,func(on):
			app.synergy_fx = on
			app.battle.synergy_fx = on
			app.save_window_preferences())
		setting_check("Реплики героев","SettingHeroDialogue",222,app.show_dialogue,app.set_hero_dialogue)
		UI.heading(content,"Уведомления",Rect2(28,294,555,32),19,HORIZONTAL_ALIGNMENT_LEFT)
		setting_check("На поле боя","SettingBattleNotices",334,app.show_notices,func(on):
			app.show_notices = on
			app.save_window_preferences()
			app.paint())
		setting_check("Метки на вкладках","SettingTabAlerts",373,app.show_tab_alerts,func(on):
			app.show_tab_alerts = on
			app.save_window_preferences()
			app.paint())
		settings_slider("Размер реплик","DialogueScaleSlider",415,app.DIALOGUE_SCALE_MIN,app.DIALOGUE_SCALE_MAX,app.dialogue_scale,app.set_dialogue_scale)
	else:
		UI.heading(content,"Экран",Rect2(28,116,200,34),19,HORIZONTAL_ALIGNMENT_LEFT)
		UI.button(content,monitor_caption(get_window().current_screen)+"   ▾",Rect2(272,116,318,40),monitor_options,16).name = "MonitorSelect"
		settings_slider("Масштаб панели" if app.taskbar_mode else "Масштаб игры","ZoomSlider",174,app.MIN_ZOOM,app.MAX_ZOOM,app.current_zoom(),app.set_zoom)
		settings_slider("Прозрачность","TransparencySlider",222,0,75,app.transparency,func(v):
			app.set_transparency(v)
			if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				app.save_window_preferences())
		UI.heading(content,"Поведение окна",Rect2(28,269,305,34),19,HORIZONTAL_ALIGNMENT_LEFT)
		UI.button(content,"Сбросить масштаб",Rect2(387,271,203,34),func(): content.get_node("ZoomSlider").value = app.DEFAULT_ZOOM,15).name = "ZoomReset"
		setting_check("Над панелью задач","TaskbarMode",306,app.taskbar_mode,app.set_taskbar_mode)
		setting_check("Поверх других окон","SettingPinned",346,app.pinned,func(_enabled): app.toggle_pin())
		var startup := setting_check("Запускать вместе с Windows","WindowsAutostart",386,app.autostart,func(_enabled): pass)
		setting_check("Пропускать клики мыши сквозь поле боя","BattlePassthrough",426,app.battle_passthrough,func(on):
			app.battle_passthrough = on
			app.save_window_preferences())
		startup.disabled = not app.supports_autostart()
		startup.toggled.connect(func(enabled: bool):
			if not app.set_autostart(enabled):
				startup.set_pressed_no_signal(app.autostart)
				game.log_entry("Не удалось изменить автозапуск Windows")
				app.paint())
	UI.button(content,"‹ Назад",Rect2(10,479,194,42),func(): app.switch_page(0),16)
	UI.button(content,"Discord",Rect2(213,479,194,42),open_discord_settings,16).name = "DiscordSettings"
	UI.button(content,"Дебаг",Rect2(416,479,194,42),func(): app.switch_page(6),16).name = "OpenDebug"

func style_settings_slider(slider: HSlider) -> void:
	slider.add_theme_stylebox_override("slider",UI.stone_box(Color("#241521"),UI.BORDER,2))
	var thumb := preload("res://assets/gothic_slider.png")
	for state in ["grabber","grabber_highlight","grabber_disabled"]:
		slider.add_theme_icon_override(state,thumb)
	slider.add_theme_stylebox_override("grabber_area",UI.stone_box(Color("#93603b"),UI.GOLD,1))
	slider.add_theme_stylebox_override("grabber_area_highlight",UI.stone_box(Color("#bd804c"),UI.GOLD,1))

func open_discord_settings() -> void:
	var presence: Node = app.discord_presence
	var frame := detail_frame("DISCORD",260,true)
	frame.name = "DiscordPresenceSettings"
	var copy := UI.text(frame,"[center]Discord показывает IRONBOUND, сложность, локацию и уровни профиля и отряда. В Бездне виден номер босса.[/center]",Rect2(36,68,458,64),16)
	copy.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var status := UI.strong(UI.label(frame,presence.status,Rect2(29,140,472,30),16,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	status.name = "DiscordPresenceStatus"
	presence.status_changed.connect(status.set_text)
	var share := UI.button(frame,"Выключить" if presence.enabled else "Включить",Rect2(56,190,204,44),func():
		if presence.set_enabled(not presence.enabled) == OK:
			open_discord_settings()
		else:
			status.text = "Настройки не удалось сохранить.",17)
	share.name = "DiscordPresenceToggle"
	share.disabled = not presence.supported()
	UI.button(frame,"Закрыть",Rect2(270,190,204,44),close_detail_popup,17)

func style_setting_check(check: CheckBox) -> void:
	if settings_ticks.is_empty():
		for selected in [false,true]:
			var image := Image.create_empty(18,18,false,Image.FORMAT_RGBA8)
			image.fill(Color("#bc9860"))
			image.fill_rect(Rect2i(2,2,14,14),Color("#462131") if selected else Color("#211722"))
			if selected:
				for point: Vector2i in [Vector2i(4,8),Vector2i(6,10),Vector2i(8,10),Vector2i(10,8),Vector2i(12,6)]:
					image.fill_rect(Rect2i(point,Vector2i(3,3)),UI.GOLD)
			settings_ticks.append(ImageTexture.create_from_image(image))
	check.add_theme_font_size_override("font_size",17)
	check.add_theme_color_override("font_color",UI.TEXT)
	check.add_theme_icon_override("unchecked",settings_ticks[0])
	check.add_theme_icon_override("checked",settings_ticks[1])
	check.add_theme_icon_override("unchecked_disabled",settings_ticks[0])
	check.add_theme_icon_override("checked_disabled",settings_ticks[1])

func setting_check(text: String, id: String, y: int, enabled: bool, action: Callable, width := 555) -> CheckBox:
	var check := CheckBox.new()
	check.name = id
	check.text = text
	style_setting_check(check)
	check.set_pressed_no_signal(enabled)
	check.toggled.connect(action)
	UI.put(content,check,Rect2(26,y,width,35))
	return check

func debug_action(action: String) -> void:
	game.debug_action(action)
	app.commit()

func debug_profile_level(change: int) -> void:
	if not game.debug_profile_level(change):
		return
	var level: int = game.profile_level()
	if change > 0 and game.PROFILE_UNLOCKS.has(level):
		app.show_profile_unlocks(level)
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
	if not app.social.trades.pending().is_empty():
		ask("Сначала заверши ожидающий обмен во вкладке «Друзья».",func(): pass)
		return
	var data: Dictionary = app.store.read_file(path)
	if data.is_empty():
		game.log_entry("Файл не распознан как сохранение IRONBOUND")
		app.paint()
		return
	ask("ИМПОРТ СОХРАНЕНИЯ\nЗаменить текущий прогресс данными из JSON?",func(): install_import(data))

func install_import(data: Dictionary) -> void:
	app.stop_auto_progress("Импортировано сохранение.")
	game.finish_fight_report("save_import")
	game.flush_fight_reports()
	if app.store.install(game,data):
		for key in game.effects:
			game.effects[key] = 0.0
		viewed = game.s.stage
		bag_tab = 0
		workshop_mode = -1
		salvage_selection.clear()
		salvage_page = 0
		game.log_entry("Сохранение импортировано")
		game.record_progress("save_imported",{},true)
		game.auto_equip()
		if game.s.starterPending:
			app.begin_starter_selection()
		app.commit()

func show_progress_reset() -> void:
	var frame := detail_frame("СБРОС ПРОГРЕССА",340,true)
	frame.name = "ProgressResetConfirmation"
	UI.heading(frame,"Начать игру заново?",Rect2(35,63,460,43),25)

	var warning := UI.plate(frame,Rect2(35,116,460,120),UI.INK,UI.BORDER,2)
	warning.add_theme_stylebox_override("panel",UI.stone_box(UI.SOFT_INK,UI.BORDER))
	UI.label(warning,"Игровой прогресс и журнал тестирования\nбудут удалены. Новый журнал начнётся с нуля.",Rect2(14,9,432,60),17,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	UI.plate(warning,Rect2(49,72,362,1),UI.BORDER,Color.TRANSPARENT,0)
	UI.strong(UI.label(warning,"Действие необратимо",Rect2(14,79,432,29),16,Color("#edb584"),HORIZONTAL_ALIGNMENT_CENTER))

	var cancel := UI.button(frame,"Отмена",Rect2(35,259,220,53),close_detail_popup,18)
	cancel.name = "CancelProgressReset"
	var accept := UI.button(frame,"Сбросить прогресс",Rect2(275,259,220,53),func():
		close_detail_popup()
		reset_game(),18)
	accept.name = "ConfirmProgressReset"
	accept.add_theme_stylebox_override("normal",UI.stone_box(Color("#631f33"),Color("#c98555")))
	accept.add_theme_stylebox_override("hover",UI.stone_box(Color("#863047"),UI.GOLD))
	accept.add_theme_stylebox_override("pressed",UI.stone_box(Color("#441622"),UI.GOLD))
	cancel.grab_focus()

func reset_game() -> void:
	if not app.social.trades.pending().is_empty():
		ask("Сначала заверши ожидающий обмен во вкладке «Друзья».",func(): pass)
		return
	var error: Error = game.reset_progress()
	if error != OK:
		ask("Не удалось очистить журнал статистики · %s" % error_string(error),func(): pass)
		return
	app.stop_auto_progress("Выполнен сброс прогресса.")
	viewed = 0
	app.begin_starter_selection()
	app.commit()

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

func workshop_refresh_fields() -> Array:
	var quote: Dictionary = game.salvage_quote(salvage_selection.keys())
	if salvage_selection.size() != quote.ids.size():
		salvage_selection.clear()
		for id in quote.ids:
			salvage_selection[id] = true
	var balances := [
		game.s.gold >= quote.gold,
		game.s.gold >= game.workshop_price("seal"),
		game.s.gold >= game.workshop_price("craft",workshop_quality),
		game.s.gold >= game.workshop_price("gear",workshop_quality)]
	for quality in range(4):
		balances.append(game.s.gold >= game.workshop_price("catalyst",quality))
	return [workshop_mode,workshop_quality,workshop_slot,workshop_hero,salvage_page,salvage_selection,sale_selection,
		game.s.bag if workshop_mode in [Workshop.SALVAGE,Workshop.SALE] else game.used(),game.capacity(),game.s.seals,game.s.meta.slots,
		game.s.hardcore,game.s.hell,game.premium_market_available(),game.workshop_zone(),game.s.fragments,game.s.catalysts,balances]

func workshop_profile_level(mode: int) -> int:
	return {Workshop.SALVAGE:4,Workshop.MARKET:5,Workshop.MARKET_GEAR:5,Workshop.CRAFT:6}.get(mode,1)

func select_workshop(mode: int) -> void:
	if mode >= 0:
		ack_bag_view()
	if game.profile_access_level() < workshop_profile_level(mode):
		return
	close_detail_popup()
	clear_workshop_effect()
	workshop_mode = mode
	if mode == Workshop.CRAFT:
		workshop_quality = mini(workshop_quality,C.LEGENDARY)
		workshop_slot = maxi(0,workshop_slot)
	refresh(true)

func unmarked_items(quality: int, sale: bool) -> Array:
	var selected := sale_selection if sale else salvage_selection
	return game.s.bag.filter(func(item): return item.q == quality and not game.item_pinned(item) and not selected.has(item.id))

func mark_quality(quality: int, sale: bool) -> void:
	var selected := sale_selection if sale else salvage_selection
	for item: Dictionary in unmarked_items(quality,sale):
		selected[item.id] = true
	refresh(true)

func mark_salvage(id: String) -> void:
	var item: Dictionary = game.bag_item_by_id(id)
	if item.is_empty() or game.item_pinned(item):
		return
	if salvage_selection.has(id):
		salvage_selection.erase(id)
	else:
		salvage_selection[id] = true
	refresh(true)

func confirm_workshop(kind: String, order: Dictionary) -> void:
	var title := ""
	var description := ""
	match kind:
		"salvage":
			title = "РАЗБОР СНАРЯЖЕНИЯ"
			var rewards := PackedStringArray()
			for quality in range(4):
				if order.fragments[quality] > 0:
					rewards.append(UI.colored("%s · +%d" % [C.RARITY[quality],order.fragments[quality]],C.RARITY_COLORS[quality]))
			description = "Предметов к разбору: %d\n%s" % [order.ids.size(), "  •  ".join(rewards)]
		"craft","gear":
			title = "СОЗДАТЬ ПРЕДМЕТ" if kind == "craft" else "КУПИТЬ СНАРЯЖЕНИЕ"
			var item_type: String = "Случайный тип" if order.slot < 0 else C.slot_name(order.hero,order.slot)
			description = item_type+" · "+UI.colored(C.RARITY[order.quality],C.RARITY_COLORS[order.quality])
			if order.slot in [0,1]:
				description += " · "+C.SHORT[order.hero]
			if kind == "craft":
				description += "\nОсколков: %d · Катализатор: 1" % game.FRAGMENTS_TO_CRAFT[order.quality]
		"catalyst","seal":
			title = "ПОКУПКА В МАГАЗИНЕ"
			description = "Печать призыва · 1 шт." if kind == "seal" else C.RARITY[order.quality]+" катализатор · 1 шт."
	var box := detail_frame(title,241,true)
	box.name = "WorkshopConfirmation"
	UI.text(box,"[center]"+description+"[/center]",Rect2(35,67,460,66),17)
	UI.heading(box,app.grouped_gold(order.gold)+" зол.",Rect2(44,131,442,41),24)
	var cancel := UI.button(box,"Отмена",Rect2(55,181,199,41),close_detail_popup,17)
	cancel.grab_focus()
	UI.button(box,"Подтвердить",Rect2(276,181,199,41),func(): complete_workshop(kind,order),17).name = "WorkshopConfirm"

func complete_workshop(kind: String, order: Dictionary) -> void:
	close_detail_popup()
	var result := ""
	var color := UI.GOLD
	match kind:
		"salvage":
			var items: Array = game.s.bag.filter(func(item): return item.id in order.ids)
			var effects := snapshot_trade_effects(items,true)
			if game.salvage_equipment(order,false):
				result = "Получено осколков: %d" % int(order.fragments.reduce(func(count,amount): return count+amount,0))
				salvage_selection.clear()
				finish_inventory_trade(order.ids,effects,true,result)
				return
		"craft","gear":
			var item: Dictionary = game.workshop_equipment(kind,order.hero,order.slot,order.quality,order.gold,order.zone)
			if not item.is_empty():
				result = "%s · +%d" % [item.name,item.power]
				color = C.RARITY_COLORS[item.q]
		"catalyst","seal":
			if game.market_buy_supply(kind,order.quality,order.gold):
				result = "Печать добавлена в сумку" if kind == "seal" else "Катализатор куплен"
				color = UI.GOLD if kind == "seal" else C.RARITY_COLORS[order.quality]
	if result.is_empty():
		game.log_entry("Условия изменились. Проверь выбор, золото или место в сумке.")
		refresh(true)
		return
	app.commit()
	show_workshop_effect(result,color,kind)

func inventory_positions() -> Dictionary:
	var cells := {}
	for cell in content.find_children("*","Control",true,false):
		if cell.has_meta("inventory_motion_key") and cell.is_visible_in_tree():
			cells[cell.get_meta("inventory_motion_key")] = cell.global_position
	return cells

func animate_inventory_sort(before: Dictionary) -> void:
	var stagger := 0
	for cell in content.find_children("*","Control",true,false):
		if not cell.has_meta("inventory_motion_key") or not cell.is_visible_in_tree():
			continue
		var destination: Vector2 = cell.global_position
		var key: String = cell.get_meta("inventory_motion_key")
		var tween := cell.create_tween().set_parallel()
		tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		var delay := (stagger%7)*.013
		stagger += 1
		cell.global_position = before.get(key,destination+Vector2(0,8))
		cell.modulate.a = .42 if not before.has(key) else .83
		cell.z_index = 3
		tween.tween_property(cell,"global_position",destination,.29).set_delay(delay)
		tween.tween_property(cell,"modulate:a",1.0,.24).set_delay(delay)
		tween.chain().tween_callback(func(): cell.z_index = 0)

func finish_inventory_trade(_ids: Array, effects: Array[Dictionary], salvage: bool, result := "") -> void:
	inventory_animation = true
	var before := inventory_positions()
	for i in range(effects.size()):
		var cell: Variant = effects[i].get("cell")
		if is_instance_valid(cell):
			get_tree().create_timer(.11+app.interface_fx.trade_delay(i,effects.size())).timeout.connect(func(): empty_trade_cell(cell))
	var blocker := Control.new()
	inventory_blocker = blocker
	blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	blocker.z_index = 5
	UI.put(self,blocker,Rect2(0,63,620,GEAR_HEIGHT-63))
	app.interface_fx.trade(effects,null if salvage else app.icon("coin"),salvage)
	app.commit()
	var duration: float = .72+app.interface_fx.trade_delay(maxi(0,effects.size()-1),effects.size())
	await get_tree().create_timer(duration).timeout
	if is_instance_valid(blocker):
		blocker.queue_free()
	inventory_animation = false
	if page == 2:
		workshop_mode = -1
		bag_log = false
		sale_selection.clear()
		salvage_selection.clear()
	game.apply_inventory_sort()
	app.commit()
	if page == 2 and is_visible_in_tree():
		animate_inventory_sort(before)
		if not result.is_empty():
			show_workshop_effect(result,UI.GOLD,"salvage")

func empty_trade_cell(cell: Control) -> void:
	if not is_instance_valid(cell) or cell.is_queued_for_deletion():
		return
	if cell is BaseButton:
		cell.disabled = true
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.tooltip_text = ""
	for child in cell.get_children():
		if child is CanvasItem:
			child.hide()

func snapshot_trade_effects(items: Array, salvage: bool) -> Array[Dictionary]:
	var centers := {}
	var prefix := "SalvageItem_" if salvage else "SaleItem_"
	for node in content.find_children("*","Control",true,false):
		if not node.is_visible_in_tree():
			continue
		var cell_name := String(node.name)
		if cell_name.begins_with(prefix):
			centers[cell_name.trim_prefix(prefix)] = node
		elif not salvage and node.has_meta("gear_fx_id"):
			centers[node.get_meta("gear_fx_id")] = node
	var entries: Array[Dictionary] = []
	for item: Dictionary in items:
		if centers.has(item.id):
			var cell: Control = centers[item.id]
			var effect := trade_effect_entry(item,cell.get_global_rect().get_center())
			effect.cell = cell
			entries.append(effect)
	var extra := mini(items.size()-entries.size(),5)
	var middle := get_global_rect().get_center()
	var added := 0
	for item: Dictionary in items:
		if added >= extra:
			break
		if not centers.has(item.id):
			entries.append(trade_effect_entry(item,middle+Vector2((added-(extra-1)*.5)*39,18)))
			added += 1
	return entries

func trade_effect_entry(item: Dictionary, center: Vector2) -> Dictionary:
	return {"art":app.gear_icon(item_hero(item,game.selected),item.slot,item),"center":center,"tint":C.RARITY_COLORS[item.q]}

func clear_workshop_effect() -> void:
	if is_instance_valid(workshop_effect):
		workshop_effect.hide()
		workshop_effect.queue_free()
	workshop_effect = null

func show_workshop_effect(result: String, tint: Color, kind: String) -> void:
	clear_workshop_effect()
	var effect := Control.new()
	workshop_effect = effect
	effect.name = "WorkshopEffect"
	effect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	effect.z_index = 6
	UI.put(self,effect,Rect2(0,0,620,GEAR_HEIGHT))
	var banner := UI.banner(effect,Rect2(83,247,454,46),true)
	UI.heading(banner,result,Rect2(13,0,428,46),20).add_theme_color_override("font_color",tint)
	banner.scale = Vector2(.92,.92)
	banner.pivot_offset = banner.size*.5
	var motion := effect.create_tween().set_parallel(true)
	motion.tween_property(banner,"scale",Vector2.ONE,.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if kind in ["salvage","craft"]:
		for index in range(12):
			var angle := TAU*index/12.
			var drift := Vector2.from_angle(angle)*Vector2(120+20*(index%3),54+7*(index%3))
			var origin := Vector2(310,270)
			var spark := UI.label(effect,"✦" if index%3 == 0 else "◆",Rect2(origin,Vector2(18,18)),14,tint,HORIZONTAL_ALIGNMENT_CENTER)
			motion.tween_property(spark,"position",origin+drift,.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			motion.tween_property(spark,"modulate:a",0.,.55)
	motion.chain().tween_property(effect,"modulate:a",0.,.28).set_delay(.85)
	motion.chain().tween_callback(effect.queue_free)
