@tool
class_name CommandCooking
extends EventCommand

@export var dish_name: String = "Sup Parende"
@export var ingredients: PackedStringArray = PackedStringArray(["ikan_kakaktua", "bawang", "serai", "cabai"])
@export var require_ingredients: bool = true
@export var wait_for_completion: bool = true

func execute() -> Signal:
	var ing_arr: Array = []
	for ing in ingredients:
		ing_arr.append(ing)
	GameplayManager.start_cooking(dish_name, ing_arr, require_ingredients)
	if wait_for_completion:
		return GameplayManager.cooking_completed
	return Engine.get_main_loop().process_frame

func _to_string() -> String:
	var label = dish_name if not dish_name.is_empty() else "Select Dish"
	return "Cooking: %s (Req: %s)" % [label, "Yes" if require_ingredients else "No"]
