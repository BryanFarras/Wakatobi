extends Node

var available_quest: Dictionary = {
	"Napoleon_1": "res://src/resources/quest/misi_napoleon_1.tres",
	"Napoleon_2": "res://src/resources/quest/misi_napoleon_2.tres",
	"Napoleon_3": "res://src/resources/quest/misi_napoleon_3.tres",
	"Papan!": "res://src/resources/quest/interaksi_papan.tres",
	"quest_1_kasuami_parende": "res://src/resources/quest/quest_1_kasuami_parende.tres",
	"quest_2_dugong_imbu": "res://src/resources/quest/quest_2_dugong_imbu.tres",
	"quest_3_gerbang_walillah": "res://src/resources/quest/quest_3_gerbang_walillah.tres",
}

var active_quests: Dictionary = {}

var completed_quest_ids: Array[String] = []

func accept_quest(quest: BaseQuest):
	if quest and not active_quests.has(quest.quest_id) and not completed_quest_ids.has(quest.quest_id):
		active_quests[quest.quest_id] = quest
		print("Quest Diterima: ", quest.quest_name)
		emit_signal("quest_list_changed")

func accept_quest_by_id(quest_id: String) -> bool:
	if not available_quest.has(quest_id):
		push_warning("QuestData: Unknown quest_id '%s'" % quest_id)
		return false
	var path: String = available_quest[quest_id]
	var quest := load(path) as BaseQuest
	if quest == null:
		push_warning("QuestData: Failed to load quest resource at '%s'" % path)
		return false
	accept_quest(quest)
	return active_quests.has(quest.quest_id) or completed_quest_ids.has(quest.quest_id)

func get_active_quest_ids() -> Array:
	return active_quests.keys()

func reset_all() -> void:
	active_quests.clear()
	completed_quest_ids.clear()
	emit_signal("quest_list_changed")

func try_complete_quest(quest_id: String) -> bool:
	if active_quests.has(quest_id):
		var quest = active_quests[quest_id]
		if quest.can_complete(Inventory.slots):
			_remove_quest_items(quest)
			completed_quest_ids.append(quest_id)
			active_quests.erase(quest_id)
			print("Quest Selesai: ", quest.quest_name)
			emit_signal("quest_list_changed")
			return true
	return false

func _remove_quest_items(quest: BaseQuest):
	for req in quest.items_needed:
		for n in range(req.quantity):
			Inventory.erase(req.item.id)

func get_quest_status(quest_id: String) -> String:
	if completed_quest_ids.has(quest_id):
		return "completed"
	if active_quests.has(quest_id):
		return "active"
	return "not_started"

signal quest_list_changed
