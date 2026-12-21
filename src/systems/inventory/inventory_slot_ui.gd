extends PanelContainer

# ============================================================
# inventory_slot_ui.gd — Satu slot di grid inventory
#
# Scene tree (InventorySlot.tscn):
#   InventorySlot (PanelContainer)  ← script ini
#   └── TextureRect  ← menampilkan icon item
# ============================================================

class_name InventorySlotUI

@onready var texture_rect: TextureRect = $TextureRect
@onready var fallback_label: Label = get_node_or_null("FallbackLabel")

func _ready() -> void:
	if fallback_label == null:
		fallback_label = Label.new()
		fallback_label.name = "FallbackLabel"
		fallback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		fallback_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		fallback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		fallback_label.add_theme_font_size_override("font_size", 12)
		add_child(fallback_label)

func set_item(item: ItemData) -> void:
	if item == null:
		texture_rect.texture = null
		texture_rect.modulate.a = 0.0
		tooltip_text = ""
		if fallback_label:
			fallback_label.text = ""
			fallback_label.hide()
	else:
		tooltip_text = item.item_name if not item.item_name.is_empty() else item.id
		if item.icon != null:
			texture_rect.texture = item.icon
			texture_rect.modulate.a = 1.0
			if fallback_label:
				fallback_label.hide()
		else:
			texture_rect.texture = null
			texture_rect.modulate.a = 0.0
			if fallback_label:
				fallback_label.text = item.item_name if not item.item_name.is_empty() else item.id
				fallback_label.show()
