extends Panel

const UI = preload("res://scripts/ui_style.gd")
const ItemCard = preload("res://scripts/item_card.gd")
signal sale_pressed
var tip := ""
var card_data := {}
var allow_sale := false
var sale_armed := false

func _make_custom_tooltip(_placeholder: String) -> Object:
	return UI.tooltip(tip) if card_data.is_empty() else ItemCard.make(card_data)

func _gui_input(event: InputEvent) -> void:
	if not allow_sale or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var select: bool = sale_armed and not event.pressed
	sale_armed = event.pressed
	accept_event()
	if select:
		sale_pressed.emit()

func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_BEGIN or what == NOTIFICATION_MOUSE_EXIT:
		sale_armed = false
