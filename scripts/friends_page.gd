extends Control

const UI = preload("res://scripts/ui_style.gd")
const C = preload("res://scripts/catalog.gd")
enum { PROFILE, FRIENDS, DIRECT, GROUPS, TRADE }
const CHAT_EMOJI := ["😀","😄","😂","😉","😍","🤔","😮","😢","😎","😡","👍","👎","👏","🙌","🤝","💪","🔥","❤️","⚔️","🛡️","💀","👑","🎉","💎"]
const RAIL_TITLES := ["Профиль","Друзья","Чаты"]
const RAIL_ICONS := [
	preload("res://assets/social_profile.svg"),preload("res://assets/social_friends.svg"),
	preload("res://assets/social_chat.svg")]
var app
var social
var panel: Control
var screen: Control
var mode := 0
var selected_peer := ""
var selected_group := ""
var tabs: Array[Button] = []
var records: RichTextLabel
var connection: Label
var feedback: Label
var avatar: TextureRect
var details: RichTextLabel
var history: RichTextLabel
var contacts: ItemList
var roster: ItemList
var rooms: ItemList
var remove_group: Button
var nickname: LineEdit
var motto: LineEdit
var avatar_picker: OptionButton
var address: LineEdit
var port: SpinBox
var toggle: Button
var invite: LineEdit
var copy: Button
var join: Button
var message: LineEdit
var emoji_picker: Panel
var emoji_button: Button
var send: Button
var mine: OptionButton
var theirs: OptionButton
var offer: Button
var accept: Button
var decline: Button
var load_bag: Button
var profile_refresh := 0.0
var read_refresh := 0.0
var write_friend: Button
var equipment_button: Button
var show_equipment := false
var rail_badges: Array[Label] = []
var sub_badges := {}

func _ready() -> void:
	name = "FriendsPage"
	social.changed.connect(refresh_data)
	social.unread_changed.connect(refresh_badges)
	var frame := UI.side_rail(self,"FriendsRailFrame")
	for index in range(RAIL_TITLES.size()):
		var destination: int = [PROFILE,FRIENDS,DIRECT][index]
		var button := UI.button(frame,"",Rect2(6,8+index*71,62,68),func(): open(destination))
		button.name = "SocialRail%d" % index
		button.tooltip_text = RAIL_TITLES[index]
		UI.picture(button,RAIL_ICONS[index],Rect2(13,6,36,36))
		UI.label(button,["Профиль","Друзья","Чаты"][index],Rect2(0,43,62,20),12,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
		button.toggle_mode = true
		tabs.append(button)
		rail_badges.append(make_badge(button,Rect2(40,4,20,20)))
	UI.trim(frame,Rect2(Vector2.ZERO,frame.size),21)
	open(PROFILE)

func rail_index() -> int:
	if mode == PROFILE:
		return 0
	return 1 if mode in [FRIENDS,TRADE] else 2

func open(index: int) -> void:
	mode = index
	for i in range(tabs.size()):
		tabs[i].set_pressed_no_signal(i == rail_index())
	if is_instance_valid(screen):
		remove_child(screen)
		screen.queue_free()
	screen = Control.new()
	sub_badges.clear()
	UI.put(self,screen,Rect2(0,39,620,494))
	if mode in [FRIENDS,TRADE]:
		add_subtabs("Список друзей",FRIENDS,"Обмен",TRADE)
	elif mode in [DIRECT,GROUPS]:
		add_subtabs("Личные",DIRECT,"Группы",GROUPS)
	UI.reveal(screen)
	panel = Control.new()
	UI.put(screen,panel,Rect2(0,0 if mode == PROFILE else 44,620,494 if mode == PROFILE else 450))
	feedback = UI.label(panel,"",Rect2(16,455 if mode == PROFILE else 410,588,34),13,UI.GOLD)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	match mode:
		PROFILE: profile_screen()
		FRIENDS: friends_screen()
		DIRECT: chat_screen(false)
		GROUPS: chat_screen(true)
		TRADE: trade_screen()
	refresh_data()

func add_subtabs(left: String, left_mode: int, right: String, right_mode: int) -> void:
	for index in range(2):
		var destination := left_mode if index == 0 else right_mode
		var button := UI.button(screen,left if index == 0 else right,Rect2(13+index*298,2,292,33),func(): open(destination),15)
		button.name = "SocialSub%d" % destination
		button.toggle_mode = true
		button.set_pressed_no_signal(mode == destination)
		sub_badges[destination] = make_badge(button,Rect2(266,7,20,20))

func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(details):
		return
	read_refresh += delta
	if read_refresh >= .35:
		read_refresh = 0.0
		if acknowledge_visible():
			refresh_data()
	if mode != PROFILE:
		return
	profile_refresh += delta
	if profile_refresh < 2:
		return
	profile_refresh = 0.0
	var updated := overview(social.profile_summary())
	if details.text != updated:
		details.text = updated

func edit(field_name: String, hint: String, area: Rect2, maximum: int) -> LineEdit:
	var field := LineEdit.new()
	field.name = field_name
	field.placeholder_text = hint
	field.max_length = maximum
	field.add_theme_stylebox_override("normal",UI.box(UI.INK,UI.BORDER,1))
	field.add_theme_stylebox_override("focus",UI.box(UI.INK,UI.GOLD,1))
	field.add_theme_color_override("font_color",UI.TEXT)
	field.add_theme_color_override("font_placeholder_color",UI.DIM)
	field.add_theme_font_size_override("font_size",14)
	UI.put(panel,field,area)
	return field

func text_box(box_name: String, area: Rect2) -> RichTextLabel:
	UI.plate(panel,area,UI.SOFT_INK,UI.BORDER).add_theme_stylebox_override("panel",UI.stone_box(UI.INK,UI.BORDER))
	var label := RichTextLabel.new()
	label.name = box_name
	label.add_theme_font_override("normal_font",UI.bold)
	label.add_theme_font_size_override("normal_font_size",15)
	label.add_theme_color_override("default_color",UI.TEXT)
	UI.put(panel,label,area.grow(-8))
	return label

func make_badge(parent: Control, area: Rect2) -> Label:
	var badge := UI.plate(parent,area,Color("#8b2a46"),UI.GOLD,1)
	var label := UI.strong(UI.label(badge,"",Rect2(Vector2.ZERO,area.size),11,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER))
	badge.hide()
	return label

func paint_badge(label: Label,count: int) -> void:
	label.get_parent().visible = count > 0
	label.text = badge_text(count)

func badge_text(count: int) -> String:
	return "9+" if count > 9 else str(count)

func refresh_badges() -> void:
	paint_badge(rail_badges[1],social.unread_count("friends")+social.unread_count("trades"))
	paint_badge(rail_badges[2],social.unread_count("direct")+social.unread_count("groups")+social.unread_count("invites"))
	for tab: int in sub_badges:
		var count: int
		match tab:
			FRIENDS: count = social.unread_count("friends")
			TRADE: count = social.unread_count("trades")
			DIRECT: count = social.unread_count("direct")
			GROUPS: count = social.unread_count("groups")+social.unread_count("invites")
		paint_badge(sub_badges[tab],count)

func acknowledge_visible() -> bool:
	if not is_visible_in_tree() or get_window().mode == Window.MODE_MINIMIZED:
		return false
	if DisplayServer.get_name() != "headless" and not get_window().has_focus():
		return false
	match mode:
		FRIENDS:
			return social.acknowledge("friends")
		DIRECT:
			if not selected_peer.is_empty():
				return social.acknowledge("direct",selected_peer)
		GROUPS:
			if not selected_group.is_empty():
				var read_messages: bool = social.acknowledge("groups",selected_group)
				var read_invite: bool = social.acknowledge("invites",selected_group)
				return read_messages or read_invite
	return false

func list_box(box_name: String, area: Rect2, multi := false) -> ItemList:
	var list := ItemList.new()
	list.name = box_name
	list.fixed_icon_size = Vector2i(30,30)
	list.add_theme_constant_override("v_separation",8)
	list.add_theme_stylebox_override("selected",UI.box(UI.WINE,UI.GOLD,1))
	list.add_theme_stylebox_override("selected_focus",UI.box(UI.WINE,UI.GOLD,1))
	list.add_theme_stylebox_override("hovered",UI.box(UI.PANEL,UI.BORDER,1))
	list.select_mode = ItemList.SELECT_MULTI if multi else ItemList.SELECT_SINGLE
	list.add_theme_font_size_override("font_size",14)
	list.add_theme_stylebox_override("panel",UI.stone_box(UI.SOFT_INK,UI.BORDER))
	UI.put(panel,list,area)
	return list

func choices(area: Rect2) -> OptionButton:
	var control := OptionButton.new()
	control.fit_to_longest_item = false
	control.add_theme_stylebox_override("normal",UI.stone_box(UI.PANEL,UI.BORDER))
	control.add_theme_stylebox_override("hover",UI.stone_box(UI.WINE,UI.GOLD))
	control.add_theme_color_override("font_color",UI.TEXT)
	control.add_theme_font_size_override("font_size",14)
	control.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	UI.put(panel,control,area)
	return control

func profile_screen() -> void:
	var profile: Dictionary = social.data.profile
	UI.plate(panel,Rect2(11,2,598,144),UI.PANEL,UI.BORDER).add_theme_stylebox_override("panel",UI.ornate_box(UI.WINE.darkened(.44)))
	UI.plate(panel,Rect2(21,12,124,124),UI.INK,UI.GOLD)
	avatar = UI.picture(panel,avatar_crop(profile.avatar),Rect2(24,15,118,118),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	UI.label(panel,"ИМЯ ИГРОКА",Rect2(160,8,212,21),13,UI.GOLD)
	UI.label(panel,"ПОРТРЕТ",Rect2(388,8,205,21),13,UI.GOLD)
	nickname = edit("ProfileNick","Ник",Rect2(158,31,216,30),24)
	nickname.text = profile.nick
	motto = edit("ProfileStatus","Статус для друзей",Rect2(158,67,438,30),72)
	motto.text = profile.status
	avatar_picker = choices(Rect2(386,31,210,30))
	for hero in range(C.HERO_IDS.size()):
		avatar_picker.add_item(C.SHORT[hero])
	avatar_picker.select(profile.avatar)
	avatar_picker.item_selected.connect(func(index): avatar.texture = avatar_crop(index))
	UI.button(panel,"Сохранить профиль",Rect2(158,103,438,32),func(): social.update_profile(nickname.text,motto.text,avatar_picker.selected),15)
	for i in 2:
		var area := Rect2(13+300*i,155,290,29)
		UI.banner(panel,area)
		UI.heading(panel,["МОЙ ПУТЬ","РЕКОРДЫ БОССОВ"][i],area,15)
	details = text_box("ProfileStats",Rect2(13,184,290,112))
	records = text_box("ProfileRecords",Rect2(313,184,290,112))
	for box in [details,records]:
		box.bbcode_enabled = true
		box.add_theme_constant_override("line_separation",5)
	UI.banner(panel,Rect2(13,306,590,31))
	connection = UI.heading(panel,"",Rect2(13,306,590,31),15)
	UI.label(panel,"Включи сеть и отправь свой код другу. Полученный код введи в разделе «Друзья».",Rect2(13,339,590,31),13,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	address = edit("InviteAddress","IPv4 для подключения",Rect2(13,376,178,34),45)
	var addresses: PackedStringArray = social.network.endpoints()
	address.text = addresses[0]
	var endpoints := choices(Rect2(199,376,139,34))
	for endpoint in addresses:
		endpoints.add_item(endpoint)
	endpoints.item_selected.connect(func(index): address.text = endpoints.get_item_text(index))
	port = SpinBox.new()
	port.min_value = 1024
	port.max_value = 65535
	port.value = social.data.port
	UI.put(panel,port,Rect2(346,376,88,34))
	toggle = UI.button(panel,"",Rect2(442,376,161,34),toggle_network,14)
	toggle.name = "FriendsNetwork"
	copy = UI.button(panel,"Копировать мой код",Rect2(13,418,590,32),copy_code,15)
	copy.name = "CopyFriendCode"

func toggle_network() -> void:
	if social.network.enabled:
		social.stop_network()
	else:
		social.start_network(int(port.value))

func copy_code() -> void:
	var code: String = social.network.invite(address.text.strip_edges())
	if code.is_empty():
		feedback.text = "Укажи IPv4, доступный другу."
		return
	DisplayServer.clipboard_set(code)
	feedback.text = "Код скопирован. Отправь его другу."

func friends_screen() -> void:
	invite = edit("FriendCode","Код приглашения от друга",Rect2(13,9,397,34),320)
	join = UI.button(panel,"Добавить друга",Rect2(420,9,183,34),func(): social.add_friend(invite.text),14)
	contacts = list_box("FriendContacts",Rect2(13,52,190,345))
	contacts.item_selected.connect(select_contact)
	UI.plate(panel,Rect2(213,52,74,74),UI.INK,UI.GOLD)
	UI.picture(panel,RAIL_ICONS[1],Rect2(225,64,50,50))
	UI.button(panel,"Мой код",Rect2(213,135,74,32),func(): open(PROFILE),13)
	avatar = UI.picture(panel,null,Rect2(217,56,66,66),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	details = text_box("FriendProfile",Rect2(292,52,311,295))
	details.bbcode_enabled = true
	details.add_theme_constant_override("line_separation",3)
	write_friend = UI.button(panel,"Написать",Rect2(213,359,183,38),func(): open(DIRECT),15)
	write_friend.name = "OpenDirectChat"
	equipment_button = UI.button(panel,"Экипировка",Rect2(404,359,199,38),func():
		show_equipment = not show_equipment
		refresh_data(),15)
	equipment_button.name = "FriendEquipment"

func select_contact(index: int) -> void:
	selected_peer = str(contacts.get_item_metadata(index))
	show_equipment = false
	refresh_data()

func chat_screen(grouped: bool) -> void:
	if grouped:
		var group_name := edit("GroupTitle","Название группы",Rect2(13,9,397,34),28)
		UI.button(panel,"Создать группу",Rect2(420,9,183,34),func(): make_group(group_name),14)
		rooms = list_box("FriendGroups",Rect2(13,52,190,81))
		rooms.item_selected.connect(func(index): selected_group = str(rooms.get_item_metadata(index)); refresh_data())
		remove_group = UI.button(panel,"Удалить группу",Rect2(13,138,190,28),confirm_delete_group,14)
		remove_group.name = "DeleteGroup"
		UI.label(panel,"Выбери друзей для группы",Rect2(15,174,187,23),13,UI.GOLD)
		roster = list_box("GroupInvites",Rect2(13,199,190,198),true)
		details = text_box("GroupMembers",Rect2(213,52,390,104))
		history = text_box("GroupChat",Rect2(213,165,390,190))
		history.scroll_following = true
	else:
		contacts = list_box("ChatContacts",Rect2(13,9,190,388))
		contacts.item_selected.connect(select_contact)
		avatar = UI.picture(panel,null,Rect2(219,9,53,53),TextureRect.STRETCH_KEEP_ASPECT_COVERED)
		details = text_box("DirectContact",Rect2(280,9,323,56))
		history = text_box("DirectChat",Rect2(213,74,390,281))
		history.scroll_following = true
	message = edit("ChatCompose","Сообщение",Rect2(213,365,239,33),360)
	message.text_submitted.connect(func(_value): submit_message())
	emoji_button = UI.button(panel,"",Rect2(458,365,49,33),func(): emoji_picker.visible = not emoji_picker.visible,14,preload("res://assets/chat_smile.png"))
	emoji_button.name = "ChatEmoji"
	emoji_button.accessibility_name = "Смайлики"
	emoji_button.tooltip_text = "Смайлики"
	emoji_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	emoji_button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	emoji_button.add_theme_constant_override("icon_max_width",25)
	send = UI.button(panel,"Отправить",Rect2(513,365,90,33),submit_message,13)
	send.name = "SendChat"
	emoji_picker = UI.plate(panel,Rect2(213,208,390,150),UI.PANEL,UI.GOLD,3)
	emoji_picker.name = "ChatEmojiPicker"
	emoji_picker.mouse_filter = Control.MOUSE_FILTER_STOP
	UI.banner(emoji_picker,Rect2(8,7,374,29))
	UI.heading(emoji_picker,"СМАЙЛИКИ",Rect2(8,7,374,29),15)
	for index in range(CHAT_EMOJI.size()):
		var symbol: String = CHAT_EMOJI[index]
		var button := UI.button(emoji_picker,symbol,Rect2(10+index%8*47,41+floori(index/8.0)*35,41,31),func(): insert_chat_emoji(symbol),20)
		button.name = "ChatEmoji%d" % index
		button.add_theme_font_override("font",UI.emoji)
	emoji_picker.hide()

func insert_chat_emoji(symbol: String) -> void:
	var start := message.get_selection_from_column() if message.has_selection() else message.caret_column
	var end := message.get_selection_to_column() if message.has_selection() else start
	var draft := message.text.left(start)+symbol+message.text.substr(end)
	if draft.length() <= message.max_length:
		message.text = draft
		message.deselect()
		message.caret_column = start+symbol.length()
	emoji_picker.hide()
	message.grab_focus()

func _unhandled_key_input(event: InputEvent) -> void:
	if is_instance_valid(emoji_picker) and emoji_picker.is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		emoji_picker.hide()
		message.grab_focus()
		get_viewport().set_input_as_handled()

func submit_message() -> void:
	emoji_picker.hide()
	if (mode == DIRECT and social.direct_message(selected_peer,message.text)) or (mode == GROUPS and social.post_group(selected_group,message.text)):
		message.clear()
	else:
		feedback.text = "Для отправки получатель или хозяин группы должен быть онлайн."

func confirm_delete_group() -> void:
	var id := selected_group
	var group: Dictionary = social.data.groups.get(id,{})
	if group.get("host") != social.data.id:
		return
	var frame: Panel = app.pages.detail_frame("УДАЛИТЬ ГРУППУ",240,true)
	UI.heading(frame,group.title,Rect2(20,64,490,40),21)
	UI.label(frame,"Чат и история будут удалены у участников.",Rect2(23,115,484,28),16,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	UI.button(frame,"Отмена",Rect2(56,177,197,40),app.pages.close_detail_popup,17).grab_focus()
	UI.button(frame,"Удалить",Rect2(277,177,197,40),func():
		app.pages.close_detail_popup()
		if social.delete_group(id):
			selected_group = ""
			refresh_data(),17).name = "ConfirmDeleteGroup"

func make_group(title: LineEdit) -> void:
	var members := []
	for index in roster.get_selected_items():
		members.append(roster.get_item_metadata(index))
	var id: String = social.create_group(title.text,members)
	if id.is_empty():
		feedback.text = "Введите название и выберите от одного до семи друзей."
		return
	title.clear()
	selected_group = id
	refresh_data()

func trade_screen() -> void:
	contacts = list_box("TradeContacts",Rect2(13,11,190,388))
	contacts.item_selected.connect(select_contact)
	details = text_box("TradeDetails",Rect2(213,11,390,109))
	load_bag = UI.button(panel,"Показать сумку друга",Rect2(213,129,390,34),request_bag,15)
	UI.label(panel,"Ты отдаёшь",Rect2(213,172,390,23),14,UI.GOLD)
	mine = choices(Rect2(213,196,390,33))
	UI.label(panel,"Ты получаешь",Rect2(213,237,390,23),14,UI.GOLD)
	theirs = choices(Rect2(213,261,390,33))
	offer = UI.button(panel,"Предложить обмен",Rect2(213,308,390,34),submit_trade,15)
	offer.name = "OfferTrade"
	accept = UI.button(panel,"Принять",Rect2(213,352,191,38),func(): decide(true),15)
	decline = UI.button(panel,"Отклонить",Rect2(412,352,191,38),func(): decide(false),15)
	accept.name = "AcceptTrade"
	decline.name = "DeclineTrade"

func request_bag() -> void:
	social.network.send(selected_peer,{"type":"trade_bag_request"})
	feedback.text = "Запрашиваю список вещей."

func submit_trade() -> void:
	if not social.trades.offer(selected_peer,selected_item(mine),selected_item(theirs)):
		social.trades.notice = "Выбери вещи с обеих сторон. Один друг может получить одно предложение за раз."
	refresh_data()

func decide(confirmed: bool) -> void:
	if social.trades.decide(selected_peer,confirmed):
		request_bag()
	refresh_data()

func selected_item(control: OptionButton) -> String:
	return str(control.get_item_metadata(control.selected)) if control.selected >= 0 else ""

func fill_items(control: OptionButton, items: Array) -> void:
	var old := selected_item(control)
	control.clear()
	control.add_item("Выбрать предмет…")
	control.set_item_metadata(0,"")
	for item: Dictionary in items:
		var index := control.item_count
		control.add_item(item_label(item).left(46))
		control.set_item_metadata(index,item.id)
		control.set_item_tooltip(index,item_label(item))
		if old == item.id:
			control.select(index)

func item_label(item: Dictionary) -> String:
	return "%s +%d · %s" % [item.name,item.power,C.RARITY[item.q]] if not item.is_empty() else "Вещь отсутствует"

func fill_contacts(list: ItemList, chosen: String) -> void:
	var keep := {}
	if list.select_mode == ItemList.SELECT_MULTI:
		for i in list.get_selected_items():
			keep[list.get_item_metadata(i)] = true
	list.clear()
	for peer: String in social.data.contacts:
		var online: bool = social.network.online(peer)
		var count := 0
		match mode:
			FRIENDS: count = social.unread_count("friends",peer)
			DIRECT: count = social.unread_count("direct",peer)
			TRADE: count = social.unread_count("trades",peer)
		var marker := "  ·  "+badge_text(count) if count > 0 else ""
		var person: Dictionary = social.data.contacts[peer].profile
		var index := list.add_item(marker+social.name_of(peer),avatar_crop(person.avatar,int(person.get("costume",0))))
		list.set_item_tooltip(index,social.name_of(peer)+" · "+social.status_of(peer))
		list.set_item_metadata(index,peer)
		list.set_item_custom_fg_color(index,UI.GOLD if count > 0 else (C.COLORS.health if online else UI.DIM))
		if chosen == peer or keep.has(peer):
			list.select(index,list.select_mode == ItemList.SELECT_SINGLE)

func show_history(room: String) -> void:
	var rows: Array = social.data.history.get(room,[])
	var lines := PackedStringArray()
	for item: Dictionary in rows:
		var stamp := Time.get_time_string_from_unix_time(item.time).left(5)
		lines.append("%s   %s\n%s" % [UI.colored(UI.safe(item.name),UI.GOLD),UI.colored(stamp,UI.DIM),UI.safe(item.body)])
	history.bbcode_enabled = true
	history.text = "\n\n".join(lines) if not lines.is_empty() else "Здесь появятся сообщения."

func section(title: String) -> String:
	return "[b]"+UI.colored(title,UI.GOLD)+"[/b]"

func value(info: Dictionary,key: String,tint: Color) -> String:
	var text := str(info.get(key,"—"))
	return UI.colored(UI.safe(text if not text.is_empty() else "—"),tint)

func overview(info: Dictionary) -> String:
	return "%s\n%s  ·  %s\nПрофиль · Ур. %s   ·   XP %s\nБоссов побеждено · %s\n%s\nОбычная · %s\nХардкор · %s\nБездна · %s" % [
		section("ПРОГРЕСС"),value(info,"location",UI.TEXT),value(info,"difficulty",C.COLORS.magic),
		value(info,"profile_level",UI.GOLD),value(info,"profile_xp",UI.DIM),
		value(info,"bosses",UI.GOLD),section("РЕКОРДЫ БОССОВ"),
		value(info,"normal",C.COLORS.health),value(info,"hardcore",C.COLORS.damage),value(info,"abyss",Color("#d0a0ff"))]

func friend_markup(friend: Dictionary) -> String:
	var profile: Dictionary = friend.profile
	var online: bool = social.network.online(selected_peer)
	var rows := PackedStringArray([section(UI.safe(profile.nick))+"   "+UI.colored(social.status_of(selected_peer),C.COLORS.health if online else UI.DIM)])
	if not String(profile.status).is_empty():
		rows.append(UI.safe(profile.status))
	if show_equipment:
		rows.append("\n"+section("ЭКИПИРОВКА ОТРЯДА"))
		for hero: Dictionary in friend.party:
			rows.append(section(UI.safe(hero.name))+"\n"+UI.safe(hero.items if not String(hero.items).is_empty() else "—"))
		if friend.party.is_empty():
			rows.append("Нет данных об экипировке.")
		return "\n".join(rows)
	if not online and (not friend.get("summary",{}).is_empty() or not String(friend.get("stats","")).is_empty()):
		rows.append(UI.colored("Последняя полученная сводка",UI.DIM))
	var info: Dictionary = friend.get("summary",{})
	if not info.is_empty():
		rows.append("\n"+overview(info))
	elif not String(friend.get("stats","")).is_empty():
		var legacy: PackedStringArray = String(friend.stats).split("\n")
		legacy[0] = legacy[0].get_slice("  ·  Уровень отряда:",0)
		rows.append("\n"+section("ПОСЛЕДНЯЯ СВОДКА")+"\n"+UI.safe("\n".join(legacy)))
	if not friend.party.is_empty():
		rows.append("\n"+section("ОТРЯД"))
		for hero: Dictionary in friend.party:
			rows.append("%s · Ур. %s\nHP %s   Урон %s   Броня %s" % [
				UI.safe(hero.name),value(hero,"level",UI.GOLD),value(hero,"hp",C.COLORS.health),
				value(hero,"damage",C.COLORS.damage),value(hero,"armor",C.COLORS.armor)])
	return "\n".join(rows)

func refresh_data() -> void:
	if not is_instance_valid(panel):
		return
	acknowledge_visible()
	refresh_badges()
	feedback.text = social.notice
	match mode:
		PROFILE:
			var info: Dictionary = social.profile_summary()
			connection.text = "ПРИГЛАШЕНИЕ   ·   СЕТЬ АКТИВНА" if social.network.enabled else "ПРИГЛАШЕНИЕ   ·   СЕТЬ ВЫКЛЮЧЕНА"
			connection.modulate = C.COLORS.health.lightened(.42) if social.network.enabled else Color.WHITE
			details.text = "%s  ·  %s\nУровень %s   ·   %s XP\nПобеждено боссов    %s" % [value(info,"location",UI.TEXT),value(info,"difficulty",C.COLORS.magic),value(info,"profile_level",UI.GOLD),value(info,"profile_xp",UI.DIM),value(info,"bosses",UI.GOLD)]
			records.text = "Обычная     %s\nХардкор      %s\nБездна         %s" % [value(info,"normal",C.COLORS.health),value(info,"hardcore",C.COLORS.damage),value(info,"abyss",Color("#d0a0ff"))]
			toggle.text = "Выключить сеть" if social.network.enabled else "Включить сеть"
			port.editable = not social.network.enabled
			copy.disabled = not social.network.enabled
		FRIENDS:
			fill_contacts(contacts,selected_peer)
			join.disabled = not social.network.enabled
			var friend: Dictionary = social.data.contacts.get(selected_peer,{})
			write_friend.disabled = friend.is_empty()
			equipment_button.disabled = friend.is_empty()
			equipment_button.text = "Сводка" if show_equipment else "Экипировка"
			if friend.is_empty():
				avatar.texture = null
				details.text = "[center][color=#efc785]Собери свою компанию[/color][/center]\n\n1. В профиле включи сеть.\n\n2. Вставь код друга в поле сверху и нажми «Добавить друга».\n\n3. Выбери портрет слева, чтобы начать диалог или обмен."
			else:
				var profile: Dictionary = friend.profile
				avatar.texture = avatar_crop(profile.avatar,int(profile.get("costume",0)))
				details.text = friend_markup(friend)
		DIRECT:
			fill_contacts(contacts,selected_peer)
			var friend: Dictionary = social.data.contacts.get(selected_peer,{})
			if friend.is_empty():
				avatar.texture = null
				details.text = "Выбери друга для личного чата."
			else:
				var profile: Dictionary = friend.profile
				avatar.texture = avatar_crop(profile.avatar,int(profile.get("costume",0)))
				details.text = profile.nick+" · "+social.status_of(selected_peer)
				if not String(profile.status).is_empty():
					details.text += "\n"+profile.status
			show_history(selected_peer)
			send.disabled = not social.network.online(selected_peer)
		GROUPS:
			rooms.clear()
			for id: String in social.data.groups:
				var entry: Dictionary = social.data.groups[id]
				var count: int = social.unread_count("groups",id)+social.unread_count("invites",id)
				var index := rooms.add_item(entry.title+("  ·  "+badge_text(count) if count > 0 else ""))
				rooms.set_item_metadata(index,id)
				if count > 0:
					rooms.set_item_custom_fg_color(index,UI.GOLD)
				if id == selected_group:
					rooms.select(index)
			fill_contacts(roster,"")
			var group: Dictionary = social.data.groups.get(selected_group,{})
			remove_group.disabled = group.get("host") != social.data.id
			remove_group.tooltip_text = "Удалить чат у всех участников" if not remove_group.disabled else "Группу удаляет её создатель"
			send.disabled = group.is_empty() or not social.group_available(group)
			if group.is_empty():
				details.text = "Создай группу или выбери чат из списка."
			else:
				var rows := PackedStringArray()
				for peer: String in group.members:
					var member: Dictionary = group.presence.get(peer,{})
					var online: bool = peer == social.data.id or (social.group_available(group) and member.get("online",false))
					rows.append(str(member.get("nick",social.name_of(peer)))+" · "+("Онлайн" if online else "Оффлайн"))
				details.text = "\n".join(rows)
			show_history(selected_group)
		TRADE:
			fill_contacts(contacts,selected_peer)
			var online: bool = social.network.online(selected_peer)
			load_bag.disabled = not online
			var pending: Dictionary = social.trades.pending(selected_peer) if not selected_peer.is_empty() else {}
			offer.disabled = not online or not pending.is_empty()
			fill_items(mine,app.game.s.bag)
			fill_items(theirs,social.trades.inventories.get(selected_peer,[]))
			var proposal: Dictionary = social.trades.incoming.get(selected_peer,{})
			var has_offer := not proposal.is_empty()
			var requested: Variant = social.trades.bag_item(proposal.get("want",""))
			accept.disabled = not online or not has_offer
			decline.disabled = not online or not has_offer
			details.text = "Выбери друга онлайн и запроси его сумку.\nДля обмена доступны предметы из сумки." if not has_offer else (
				"%s предлагает обмен.\nТы отдаёшь: %s\nТы получаешь: %s" % [
					social.name_of(selected_peer),item_label(requested if requested is Dictionary else {}),item_label(proposal.item)])
			if not pending.is_empty():
				details.text += "\nЖдём ответ друга. В резерве: "+item_label(pending.item)
			if not social.trades.notice.is_empty():
				feedback.text = social.trades.notice

func avatar_crop(hero: int, costume := -1) -> AtlasTexture:
	return app.hero_avatar(hero,costume)
