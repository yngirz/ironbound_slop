extends Button

const UI = preload("res://scripts/ui_style.gd")
const ItemCard = preload("res://scripts/item_card.gd")
var tip := ""
var card_data := {}

func _make_custom_tooltip(_placeholder: String) -> Object:
	return UI.tooltip(tip) if card_data.is_empty() else ItemCard.make_tooltip(card_data)
