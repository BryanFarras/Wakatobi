extends Node2D

func _ready() -> void:
	if StoryState and StoryState.has_signal("state_changed"):
		StoryState.state_changed.connect(_on_story_state_changed)
	if StoryState and StoryState.get_flag("STORY_SCHOOL_TOUR_STARTED"):
		GameplayManager.advance_quest1_stage(1)


func _on_story_state_changed(key: StringName, value: Variant) -> void:
	if key == &"STORY_SCHOOL_TOUR_STARTED" and bool(value):
		StoryState.set_flag("QUEST_KARIA", true)
		GameplayManager.advance_quest1_stage(1)
		var player := PlayerManager.get_player()
		if player and is_instance_valid(player) and player.has_method("set_travel_state"):
			player.set_travel_state("BICYCLE")
		GameplayManager.show_notification("Naik sepeda menuju selatan -> Kota Wangi-Wangi & Rumah Wa Ode!", 3.5)
