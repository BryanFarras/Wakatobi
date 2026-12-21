extends CanvasLayer

# ============================================================
# inventory_ui.gd — UI inventory utama
#
# Scene tree (InventoryUI.tscn):
#   InventoryUI (CanvasLayer)  ← script ini, layer: 10
#   └── Panel  ← background panel, anchor ke kanan layar
#       └── GridContainer  ← columns sesuai jumlah kolom grid
#           └── [InventorySlot x MAX_SLOTS]  ← instance InventorySlot.tscn
# ============================================================

const SLOT_SCENE := preload("res://src/systems/inventory/inventory_slot.tscn")

@onready var grid: GridContainer = $Panel/GridContainer

func _ready() -> void:
	_build_grid()
	Inventory.changed.connect(_refresh)
	_ensure_touch_close_button()
	hide()


func _ensure_touch_close_button() -> void:
	var panel := get_node_or_null("Panel")
	if panel and not panel.has_node("BtnCloseInventory"):
		var btn := Button.new()
		btn.name = "BtnCloseInventory"
		btn.text = "Tutup"
		btn.custom_minimum_size = Vector2(92, 44)
		btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		btn.offset_left = -102
		btn.offset_top = 8
		btn.offset_right = -10
		btn.offset_bottom = 52
		btn.focus_mode = Control.FOCUS_NONE
		btn.pressed.connect(func(): TouchInputManager.trigger_action(&"inventory"))
		panel.add_child(btn)

func _build_grid() -> void:
	for i in Inventory.MAX_SLOTS:
		var slot := SLOT_SCENE.instantiate() as PanelContainer
		grid.add_child(slot)
	_refresh()

func _refresh() -> void:
	var slot_nodes := grid.get_children()
	for i in slot_nodes.size():
		slot_nodes[i].set_item(Inventory.slots[i])
