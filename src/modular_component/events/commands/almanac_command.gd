@tool
class_name CommandAlmanac
extends EventCommand

enum AlmanacAction { OPEN, UNLOCK_ENTRY, LOG_DIARY, ADD_REPUTATION }

@export var action: AlmanacAction = AlmanacAction.OPEN
@export var entry_id: String = "ikan_kakaktua"
@export var reputation_points: float = 10.0

func execute() -> Signal:
	match action:
		AlmanacAction.OPEN:
			GameplayManager.open_almanac()
		AlmanacAction.UNLOCK_ENTRY:
			GameplayManager.unlock_almanac(entry_id)
		AlmanacAction.LOG_DIARY:
			GameplayManager.log_diary(entry_id)
		AlmanacAction.ADD_REPUTATION:
			GameplayManager.add_reputation(reputation_points)
	return Engine.get_main_loop().process_frame

func _to_string() -> String:
	match action:
		AlmanacAction.OPEN: return "Almanac: Open Book"
		AlmanacAction.UNLOCK_ENTRY: return "Almanac: Unlock '%s'" % entry_id
		AlmanacAction.LOG_DIARY: return "Almanac: Log Diary '%s'" % entry_id
		AlmanacAction.ADD_REPUTATION: return "Almanac: +%.0f Reputation" % reputation_points
	return "Almanac"
