extends Control

const UI = preload("res://scripts/ui_style.gd")
const C = preload("res://scripts/catalog.gd")
const SALVAGE_ICON = preload("res://assets/workshop_salvage.png")
const MARKET_ICON = preload("res://assets/workshop_market.png")
const CRAFT_ICON = preload("res://assets/workshop_craft.png")
const CATALYST_ICON = preload("res://assets/workshop_catalyst.png")
const TITLES := ["Разбор","Магазин","Крафт"]
const ICONS := [SALVAGE_ICON,MARKET_ICON,CRAFT_ICON]
const PAGE_SIZE := 60
enum { SALVAGE, MARKET, CRAFT, MARKET_GEAR, SALE }

var pages
var game
var app

func rail(parent: Control, mode: int) -> void:
	var frame := UI.side_rail(parent,"WorkshopRailFrame",297)
	for index in range(4):
		var destination: int = [SALE,SALVAGE,MARKET,CRAFT][index]
		var title: String = "Продажа" if index == 0 else TITLES[index-1]
		var icon: Texture2D = app.icon("coin") if index == 0 else ICONS[index-1]
		var button := UI.button(frame,"",Rect2(6,8+index*71,62,68),func(): pages.select_workshop(-1 if mode == destination else destination))
		button.name = "SaleRail" if index == 0 else "WorkshopRail%d" % (index-1)
		button.tooltip_text = title
		var level: int = pages.workshop_profile_level(destination)
		button.disabled = game.profile_access_level() < level
		if button.disabled:
			button.tooltip_text = UI.profile_lock_hint(title,level)
		button.accessibility_name = title
		button.toggle_mode = true
		button.set_pressed_no_signal(mode == destination or (mode == MARKET_GEAR and destination == MARKET))
		UI.picture(button,icon,Rect2(12,5,38,38))
		UI.strong(UI.label(button,title,Rect2(2,44,58,21),13,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	UI.trim(frame,Rect2(Vector2.ZERO,frame.size),21)

func draw(mode: int) -> void:
	match mode:
		SALVAGE, SALE: draw_item_selection(mode == SALE)
		MARKET: draw_market()
		CRAFT, MARKET_GEAR: draw_recipe(mode == CRAFT)

func price_text(value: int) -> String:
	return "%s зол." % app.grouped_gold(value)

func draw_item_selection(sale: bool) -> void:
	var selected: Dictionary = pages.sale_selection if sale else pages.salvage_selection
	var bag: Array = game.s.bag.duplicate()
	bag.sort_custom(func(a,b): return a.get("cell",0) < b.get("cell",0))
	var last := maxi(0,ceili(bag.size()/float(PAGE_SIZE))-1)
	pages.salvage_page = clampi(pages.salvage_page,0,last)
	var current: int = pages.salvage_page
	UI.label(self,"Выбери вещи вручную или по редкости. Закреплённые защищены.",Rect2(14,39,592,30),16,UI.TEXT)
	UI.button(self,"‹",Rect2(16,74,38,27),func(): pages.salvage_page -= 1; pages.refresh(true),18).disabled = current == 0
	UI.label(self,"%d / %d" % [current+1,last+1],Rect2(57,74,83,27),15,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	UI.button(self,"›",Rect2(143,74,38,27),func(): pages.salvage_page += 1; pages.refresh(true),18).disabled = current == last
	quick_select("Все обычные",0,188,sale)
	quick_select("Все редкие",1,320,sale)
	UI.button(self,"Снять выбор",Rect2(452,74,153,27),func(): selected.clear(); pages.refresh(true),14).disabled = selected.is_empty()
	for i in range(PAGE_SIZE):
		var area := Rect2(14+i%10*60,108+floori(i/10.0)*53,52,52)
		var offset := current*PAGE_SIZE+i
		if offset >= bag.size():
			UI.plate(self,area,UI.SOFT_INK,Color("#5c4039"),1)
		else:
			draw_selection_item(bag[offset],area,sale,selected)
	if sale:
		draw_sale_footer(selected)
		return
	var quote: Dictionary = game.salvage_quote(pages.salvage_selection.keys())
	UI.plate(self,Rect2(13,433,594,44),UI.INK,UI.BORDER)
	UI.label(self,"Осколки",Rect2(23,433,93,44),15,UI.TEXT)
	for quality in range(4):
		var area := Rect2(122+quality*116,440,107,30)
		var color: Color = C.RARITY_COLORS[quality]
		UI.plate(self,area,UI.SOFT_INK,color.darkened(.35),1)
		var yield_label := UI.strong(UI.label(self,"◆  +%d" % quote.fragments[quality],area,16,color,HORIZONTAL_ALIGNMENT_CENTER))
		yield_label.mouse_filter = Control.MOUSE_FILTER_PASS
		yield_label.tooltip_text = C.RARITY[quality]+" осколок"
	var count: int = quote.ids.size()
	UI.label(self,"Выбрано: %d" % count,Rect2(18,484,153,40),16,UI.TEXT)
	if game.s.bag.any(func(item): return item.id in quote.ids and item.q > C.LEGENDARY):
		UI.label(self,"Высшая добыча → легендарные осколки",Rect2(21,513,288,18),13,UI.GOLD)
	var action := UI.button(self,"Разобрать · "+price_text(quote.gold),Rect2(318,485,286,40),func():
		pages.confirm_workshop("salvage",quote),16,SALVAGE_ICON)
	action.name = "SalvageSubmit"
	action.disabled = count == 0 or game.s.gold < quote.gold
	action.tooltip_text = "Не хватает золота." if count > 0 and action.disabled else ""

func draw_sale_footer(selected: Dictionary) -> void:
	var value := 0
	for item: Dictionary in game.s.bag:
		if selected.has(item.id):
			value += game.sale_price(item)
	UI.plate(self,Rect2(13,433,594,44),UI.INK,UI.BORDER)
	UI.label(self,"Выбрано: %d" % selected.size(),Rect2(23,433,235,44),16,UI.TEXT)
	UI.strong(UI.label(self,"К получению · "+price_text(value),Rect2(255,433,337,44),16,UI.GOLD,HORIZONTAL_ALIGNMENT_RIGHT))
	var quick := UI.button(self,"Быстрая продажа",Rect2(14,485,227,40),pages.sell_bag,15,app.icon("coin"))
	quick.name = "QuickSell"
	quick.disabled = not game.s.bag.any(func(item): return not game.item_pinned(item))
	quick.tooltip_text = "Продать все незакреплённые вещи после подтверждения."
	var action := UI.button(self,"Продать выбранное",Rect2(317,485,287,40),pages.sell_marked,16,app.icon("coin"))
	action.name = "SellSelected"
	action.disabled = selected.is_empty()

func quick_select(title: String, quality: int, x: int, sale: bool) -> void:
	var button := UI.button(self,title,Rect2(x,74,126,27),func(): pages.mark_quality(quality,sale),14)
	button.name = ("SaleQuick%d" if sale else "SalvageQuick%d") % quality
	button.add_theme_color_override("font_color",C.RARITY_COLORS[quality])
	var count: int = pages.unmarked_items(quality,sale).size()
	button.disabled = count == 0
	button.tooltip_text = "Отметить %d со всех вкладок сумки. Закреплённые вещи пропускаются." % count

func draw_selection_item(item: Dictionary, area: Rect2, sale: bool, selected: Dictionary) -> void:
	var hero: int = pages.item_hero(item,game.selected)
	var color: Color = C.RARITY_COLORS[item.q]
	var locked: bool = game.item_pinned(item)
	var cell: Button = app.tip_button("",area,func():
		if sale:
			pages.toggle_sale_item(item.id)
		else:
			pages.mark_salvage(item.id),self,null,13)
	cell.name = ("SaleItem_" if sale else "SalvageItem_")+item.id
	cell.card_data = pages.item_card_data(item,hero)
	cell.tooltip_text = item.name
	cell.disabled = locked
	cell.add_theme_stylebox_override("normal",UI.gradient_box(color.darkened(.44),color.darkened(.85),color,2))
	cell.add_theme_stylebox_override("hover",UI.stone_box(UI.WINE,color,2))
	UI.gear_art(cell,app.gear_icon(hero,item.slot,item),Rect2(2,2,48,37),true)
	pages.draw_sockets(cell,item,Vector2(4,23),9)
	if selected.has(item.id):
		var overlay := UI.plate(cell,Rect2(0,0,52,52),Color("#8d291f9e") if sale else Color("#8d411e9e"),UI.GOLD,3)
		overlay.name = "SaleOverlay" if sale else "SalvageMarked"
	if locked:
		UI.strong(UI.label(cell,"★",Rect2(3,2,19,18),15,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER))
	UI.strong(UI.label(cell,"+%d" % item.power,Rect2(3,34,46,15),12,color,HORIZONTAL_ALIGNMENT_RIGHT))

func draw_market() -> void:
	UI.label(self,"Катализаторы для крафта и печати призыва.",Rect2(14,38,594,27),16,UI.TEXT)
	for quality in range(4):
		var y := 72+quality*67
		var price: int = game.workshop_price("catalyst",quality)
		var color: Color = C.RARITY_COLORS[quality]
		UI.plate(self,Rect2(13,y,594,61),UI.INK,color.darkened(.48))
		var icon := UI.picture(self,CATALYST_ICON,Rect2(20,y+6,47,47))
		icon.modulate = Color.WHITE.lerp(color,.48)
		UI.strong(UI.label(self,C.RARITY[quality]+" катализатор",Rect2(76,y+7,317,24),17,color))
		UI.label(self,"В наличии · %d" % game.s.catalysts[quality],Rect2(76,y+32,269,22),14,UI.DIM)
		supply_button("catalyst",quality,price,Rect2(414,y+11,180,38))
	var seal_price: int = game.workshop_price("seal")
	UI.plate(self,Rect2(13,345,594,64),UI.INK,UI.BORDER)
	UI.picture(self,app.icon("seal"),Rect2(22,353,44,47))
	UI.strong(UI.label(self,"Печать призыва босса",Rect2(76,353,318,24),17,UI.GOLD))
	UI.label(self,"В наличии · %d" % game.s.seals,Rect2(76,377,266,25),14,UI.DIM)
	supply_button("seal",0,seal_price,Rect2(414,357,180,38))
	UI.plate(self,Rect2(13,420,594,101),UI.INK,UI.BORDER)
	UI.picture(self,MARKET_ICON,Rect2(21,434,62,62))
	UI.heading(self,"Снаряжение",Rect2(93,430,258,33),20,HORIZONTAL_ALIGNMENT_LEFT)
	UI.label(self,"Выбери тип и редкость. Сила случайная.",Rect2(93,469,302,28),14,UI.DIM)
	UI.button(self,"Выбрать предмет ›",Rect2(410,450,184,38),func(): pages.select_workshop(MARKET_GEAR),15).name = "MarketGear"

func supply_button(kind: String, quality: int, price: int, area: Rect2) -> void:
	var button := UI.button(self,"Купить · "+price_text(price),area,func():
		pages.confirm_workshop(kind,{"quality":quality,"gold":price}),15,app.icon("coin"))
	button.name = "BuyCatalyst%d" % quality if kind == "catalyst" else "BuyBossSeal"
	var full: bool = not game.market_supply_fits(kind,quality)
	button.disabled = game.s.gold < price or full
	button.tooltip_text = "Сумка полна. Нужна ячейка для новой стопки." if full else ""

func draw_recipe(craft: bool) -> void:
	var kind := "craft" if craft else "gear"
	var max_quality: int = game.workshop_max_quality(kind)
	pages.workshop_quality = clampi(pages.workshop_quality,0,max_quality)
	var quality: int = pages.workshop_quality
	var slot: int = pages.workshop_slot
	var hero: int = pages.workshop_hero if game.available(pages.workshop_hero) else 0
	if not craft:
		UI.button(self,"‹ Назад",Rect2(14,38,132,34),func(): pages.select_workshop(MARKET),15)
	UI.label(self,"Выбери редкость, затем тип предмета.",Rect2(14 if craft else 155,40,435,30),16,UI.TEXT)
	var tab_width := 594.0/float(max_quality+1)
	for index in range(max_quality+1):
		var color: Color = C.RARITY_COLORS[index]
		var tab := UI.button(self,C.RARITY[index],Rect2(13+index*tab_width,78,tab_width-5,38),func():
			pages.workshop_quality = index; pages.refresh(true),12 if max_quality > C.LEGENDARY else 14)
		tab.name = "WorkshopQuality%d" % index
		tab.toggle_mode = true
		tab.set_pressed_no_signal(quality == index)
		for state in ["font_color","font_hover_color","font_pressed_color"]:
			tab.add_theme_color_override(state,color)
	UI.label(self,"Тип",Rect2(15,122,85,24),14,UI.DIM)
	var types := OptionButton.new()
	types.name = "WorkshopType"
	if not craft:
		types.add_item("Случайный тип",100)
	for index in range(C.EQUIPMENT_SLOTS):
		types.add_item(C.slot_name(hero,index),index)
	types.select(types.get_item_index(100 if slot < 0 else slot))
	types.item_selected.connect(func(index):
		var id := types.get_item_id(index)
		pages.workshop_slot = -1 if id == 100 else id
		pages.refresh(true))
	UI.put(self,types,Rect2(14,150,284 if slot in [0,1] else 590,37))
	if slot in [0,1]:
		UI.label(self,"Для кого",Rect2(317,122,233,24),14,UI.DIM)
		var owners := OptionButton.new()
		owners.name = "WorkshopOwner"
		for index in range(C.HERO_IDS.size()):
			if game.available(index):
				owners.add_item(C.HEROES[index],index)
		owners.select(owners.get_item_index(hero))
		owners.item_selected.connect(func(index):
			pages.workshop_hero = owners.get_item_id(index)
			pages.refresh(true))
		UI.put(self,owners,Rect2(316,150,288,37))
	var zone: int = game.workshop_zone()
	var bounds: Vector2i = game.item_power_bounds(zone,quality)
	var color: Color = C.RARITY_COLORS[quality]
	UI.plate(self,Rect2(13,201,594,100),UI.INK,color.darkened(.4),2)
	if slot < 0:
		UI.picture(self,MARKET_ICON,Rect2(25,217,64,64))
	else:
		UI.gear_art(self,app.gear_icon(hero,slot),Rect2(25,217,64,64),true)
	UI.heading(self,"Случайное снаряжение" if slot < 0 else C.item_name(hero,slot,quality),Rect2(102,213,487,33),21,HORIZONTAL_ALIGNMENT_LEFT).add_theme_color_override("font_color",color)
	UI.label(self,"Сила +%d–%d · Локация %d · %s" % [bounds.x,bounds.y,zone+1,"Ад" if game.s.hell else ("Хардкор" if game.s.hardcore else "Обычная")],Rect2(103,254,486,27),16,UI.TEXT)
	if craft:
		draw_ingredient(Rect2(13,317,287,100),SALVAGE_ICON,"Осколки",game.s.fragments[quality],game.FRAGMENTS_TO_CRAFT[quality],color)
		draw_ingredient(Rect2(314,317,293,100),CATALYST_ICON,"Катализатор",game.s.catalysts[quality],1,color)
	else:
		UI.label(self,"Предмет попадёт в сумку. Сила определяется при покупке.",Rect2(24,337,565,37),16,UI.DIM)
		UI.label(self,"Высшие редкости: доступны после победы над финальным боссом Ада." if not game.premium_market_available() else "Премиальная добыча · пустотные вещи только в бою.",Rect2(24,379,565,34),13,UI.GOLD)
	var price: int = game.workshop_price(kind,quality)
	var full: bool = not game.craft_fits(quality) if craft else game.used() >= game.capacity()
	var short: bool = craft and (game.s.fragments[quality] < game.FRAGMENTS_TO_CRAFT[quality] or game.s.catalysts[quality] == 0)
	var warning := "Сумка полна." if full else "Не хватает золота." if game.s.gold < price else "Не хватает материалов." if short else ""
	UI.label(self,warning,Rect2(18,465,255,47),15,UI.DIM)
	var action := UI.button(self,("Создать" if craft else "Купить")+" · "+price_text(price),Rect2(283,470,321,42),func():
		pages.confirm_workshop(kind,{"gold":price,"quality":quality,"slot":slot,"hero":hero,"zone":zone}),16,CRAFT_ICON if craft else MARKET_ICON)
	action.name = "CraftSubmit" if craft else "BuyWorkshopGear"
	action.disabled = not warning.is_empty()

func draw_ingredient(area: Rect2, icon: Texture2D, caption: String, owned: int, required: int, color: Color) -> void:
	var card := UI.plate(self,area,UI.INK,color.darkened(.45),2)
	var mark := UI.picture(card,icon,Rect2(13,19,62,62))
	mark.modulate = Color.WHITE.lerp(color,.4)
	UI.strong(UI.label(card,caption,Rect2(82,15,192,29),18,color))
	UI.heading(card,"%d / %d" % [owned,required],Rect2(82,47,182,32),23,HORIZONTAL_ALIGNMENT_LEFT).add_theme_color_override("font_color",color if owned >= required else UI.DIM)
