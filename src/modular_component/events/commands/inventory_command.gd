@tool
class_name CommandInventory
extends EventCommand

enum InventoryAction { ADD, REMOVE }

@export var action: InventoryAction = InventoryAction.ADD
@export var item_id: String = "ikan_kakaktua"
@export var quantity: int = 1

func execute() -> Signal:
	if action == InventoryAction.ADD:
		GameplayManager.give_item(item_id, quantity)
	else:
		GameplayManager.remove_item(item_id, quantity)
	return Engine.get_main_loop().process_frame

func _to_string() -> String:
	return "Inventory: %s %dx %s" % ["Add" if action == InventoryAction.ADD else "Remove", quantity, item_id]
