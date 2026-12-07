extends Panel

const UI = preload("res://scripts/ui_style.gd")
const ItemCard = preload("res://scripts/item_card.gd")
signal context_pressed(position: Vector2)
var tip := ""
var card_data := {}

func _make_custom_tooltip(_placeholder: String) -> Object:
	return UI.tooltip(tip) if card_data.is_empty() else ItemCard.make_tooltip(card_data)

func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	if event.button_index == MOUSE_BUTTON_RIGHT and context_pressed.has_connections():
		accept_event()
		if event.pressed:
			context_pressed.emit(get_global_transform()*event.position)
		return
