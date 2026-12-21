@tool
class_name CommandFishing
extends EventCommand

enum FishingMode { PRE_FISHING, DIRECT_REEL }

@export var mode: FishingMode = FishingMode.PRE_FISHING
@export var difficulty: float = 1.0
@export var reward_item_id: String = "ikan_kakaktua"
@export var wait_for_completion: bool = true

func execute() -> Signal:
	if mode == FishingMode.PRE_FISHING:
		GameplayManager.start_pre_fishing()
	else:
		GameplayManager.start_fishing(difficulty, reward_item_id)

	if wait_for_completion:
		return GameplayManager.fishing_completed
	return Engine.get_main_loop().process_frame

func _to_string() -> String:
	if mode == FishingMode.PRE_FISHING:
		return "Fishing: 2-Stage (Pre-Fishing)"
	return "Fishing: Direct Reel (%s, x%.1f)" % [reward_item_id, difficulty]
