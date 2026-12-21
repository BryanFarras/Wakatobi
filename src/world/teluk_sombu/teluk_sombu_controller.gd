extends Node2D

const SFX_WHIRLPOOL := preload("res://assets/audio/sfx/quest2/whirlpool_surge.wav")
const SFX_IMBU_CRASH := preload("res://assets/audio/sfx/quest2/imbu_wave_crash.wav")

@onready var dugong_sprite: Sprite2D = %DugongSprite
@onready var penyu_sprite: Sprite2D = %PenyuSprite
@onready var perahu_pemburu: Sprite2D = %PerahuPemburu
@onready var poacher_npc: Sprite2D = %PemburuSprite
@onready var poacher_net: Sprite2D = %PoacherNet
@onready var whirlpool_sprite: Sprite2D = %WhirlpoolSprite
@onready var imbu_sprite: Sprite2D = %ImbuSprite
@onready var kayak_sprite: Sprite2D = %KayakSprite
@onready var sfx_player: AudioStreamPlayer = %SfxPlayer

@onready var seagrass_interact: Interactable = %SeagrassInteractable
@onready var overlook_interact: Interactable = %OverlookInteractable
@onready var overlook_touch_area: Area2D = %OverlookTouchArea
@onready var kayak_interact: Interactable = %KayakInteractable

var _anim_timer: float = 0.0
var _dugong_frame: int = 0
var _cutscene_active: bool = false


func _ready() -> void:
	if StoryState and StoryState.get_flag("QUEST_1_COMPLETED", false):
		if GameplayManager.get_quest2_stage() < 1:
			GameplayManager.advance_quest2_stage(1)
	if QuestData and QuestData.get_quest_status("quest_2_dugong_imbu") == "not_started":
		QuestData.accept_quest_by_id("quest_2_dugong_imbu")

	if seagrass_interact:
		seagrass_interact.interact = _on_interact_seagrass
	if overlook_interact:
		overlook_interact.interact = _on_interact_overlook
	if kayak_interact:
		kayak_interact.interact = _on_interact_kayak
	if overlook_touch_area:
		overlook_touch_area.body_entered.connect(_on_overlook_body_entered)

	if GameplayManager.kayak_chase_completed.is_connected(_on_kayak_chase_completed):
		GameplayManager.kayak_chase_completed.disconnect(_on_kayak_chase_completed)
	GameplayManager.kayak_chase_completed.connect(_on_kayak_chase_completed)

	_refresh_scene_state()


func _process(delta: float) -> void:
	_anim_timer += delta
	if dugong_sprite and is_instance_valid(dugong_sprite):
		dugong_sprite.position.y = 472.0 + sin(_anim_timer * 2.2) * 4.0
		if int(_anim_timer / 0.45) != _dugong_frame:
			_dugong_frame = int(_anim_timer / 0.45)
			dugong_sprite.region_rect = Rect2(48 if (_dugong_frame % 2 == 1) else 0, 0, 48, 48)
	if penyu_sprite and is_instance_valid(penyu_sprite):
		penyu_sprite.position.y = 508.0 + cos(_anim_timer * 1.8) * 3.0
	if whirlpool_sprite and whirlpool_sprite.visible:
		whirlpool_sprite.rotation += 2.6 * delta


func _refresh_scene_state() -> void:
	var stage := GameplayManager.get_quest2_stage()
	var imbu_seen := StoryState.get_flag("QUEST_2_IMBU_SEEN", false)

	perahu_pemburu.visible = (stage == 2 and not imbu_seen)
	perahu_pemburu.position = Vector2(890, 485)
	if poacher_net:
		poacher_net.visible = (stage == 2 and not imbu_seen)
	whirlpool_sprite.visible = false
	imbu_sprite.visible = false
	kayak_sprite.visible = not imbu_seen or stage >= 2


func _make_text(speaker: String, msg: String, left_p: int = 1, right_p: int = 0) -> CommandShowText:
	var cmd := CommandShowText.new()
	cmd.character_name = speaker
	cmd.text = msg
	cmd.left_portrait = left_p
	cmd.left_is_visible = (left_p != 0)
	cmd.right_portrait = right_p
	cmd.right_is_visible = (right_p != 0)
	return cmd


func _on_overlook_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") or body.name == "Player":
		if GameplayManager.get_quest2_stage() <= 1 and not StoryState.get_flag("QUEST_2_DUGONG_FOUND", false):
			_on_interact_overlook()


func _on_interact_seagrass() -> void:
	if _cutscene_active or EventManager.is_processing_event:
		return
	GameplayManager.unlock_almanac("padang_lamun")
	var cmds: Array[EventCommand] = [
		_make_text("Catatan Ekologi", "Padang Lamun Teluk Sombu adalah sumber makanan utama Dugong dan tempat berlindung penyu serta ikan muda. Menjaga lamun berarti menjaga keseimbangan laut Wakatobi!", 1, 0),
	]
	EventManager.run_event_sequence(cmds, self)


func _on_interact_overlook() -> void:
	if _cutscene_active or EventManager.is_processing_event:
		return
	var stage := GameplayManager.get_quest2_stage()
	if StoryState.get_flag("QUEST_2_IMBU_SEEN", false):
		EventManager.run_event_sequence([
			_make_text("{player_name}", "Padang lamun Teluk Sombu kembali tenang. Dugong sudah berenang bebas tanpa ancaman pemburu.", 1, 0)
		], self)
		return

	if stage >= 2:
		EventManager.run_event_sequence([
			_make_text("{player_name}", "Perahu pemburu ilegal masih mendekati dugong! Aku harus segera menaiki kayak di pesisir pantai!", 1, 0)
		], self)
		return

	_cutscene_active = true
	GameplayManager.unlock_almanac("dugong")
	GameplayManager.unlock_almanac("padang_lamun")
	StoryState.set_flag("QUEST_2_DUGONG_FOUND", true)

	# Tween poacher boat sliding in toward dugong
	perahu_pemburu.visible = true
	perahu_pemburu.position = Vector2(1240, 505)
	var tw := create_tween()
	tw.tween_property(perahu_pemburu, "position", Vector2(890, 485), 1.4).set_trans(Tween.TRANS_SINE)

	var cmds: Array[EventCommand] = [
		_make_text("{player_name}", "Lihat di balik hamparan padang lamun itu! Seekor Dugong benar-benar masih hidup di Teluk Sombu!", 1, 0),
		_make_text("{player_name}", "Jadi cerita Kakek Asing saat Festival Karia'a tadi memang benar...", 1, 0),
		_make_text("{player_name}", "Tunggu—ada perahu asing melaju ke arah dugong! Mereka membawa jaring besar untuk penangkapan ilegal!", 1, 0),
		_make_text("{player_name}", "Warga masih sibuk di festival desa... Aku harus menaiki kayak di pesisir itu untuk menghentikan mereka!", 1, 0),
	]
	await EventManager.run_event_sequence(cmds, self)
	if poacher_net:
		poacher_net.visible = true
	GameplayManager.advance_quest2_stage(2)
	GameplayManager.show_notification("Dekati Kayak di pantai untuk mengejar perahu pemburu!", 3.5)
	_cutscene_active = false


func _on_interact_kayak() -> void:
	if _cutscene_active or EventManager.is_processing_event or GameplayManager.is_minigame_active:
		return
	var stage := GameplayManager.get_quest2_stage()
	if StoryState.get_flag("QUEST_2_IMBU_SEEN", false):
		EventManager.run_event_sequence([
			_make_text("{player_name}", "Kayaknya sudah kugunakan tadi untuk menyelamatkan dugong. Saatnya kembali menemui Wa Ode di kota!", 1, 0)
		], self)
		return

	if stage < 2:
		await _on_interact_overlook()
		return

	GameplayManager.start_kayak_chase()


func _on_kayak_chase_completed(success: bool) -> void:
	if not is_inside_tree():
		return
	if not success:
		GameplayManager.show_notification("Pengejaran dibatalkan. Sentuh Kayak lagi saat siap!", 3.0)
		return
	if not StoryState.get_flag("QUEST_2_IMBU_SEEN", false):
		call_deferred("_run_imbu_emergence_cutscene")


func _run_imbu_emergence_cutscene() -> void:
	if _cutscene_active:
		return
	_cutscene_active = true
	GameplayManager.advance_quest2_stage(3)

	# 1. Whirlpool forms between dugong and poachers
	whirlpool_sprite.visible = true
	whirlpool_sprite.position = Vector2(820, 485)
	whirlpool_sprite.scale = Vector2(0.2, 0.2)
	if sfx_player:
		sfx_player.stream = SFX_WHIRLPOOL
		sfx_player.play()
	var tw_whirl := create_tween()
	tw_whirl.tween_property(whirlpool_sprite, "scale", Vector2(1.4, 1.4), 1.1).set_trans(Tween.TRANS_QUAD)
	await tw_whirl.finished

	# 2. Imbu rises out of the ocean whirlpool
	imbu_sprite.visible = true
	imbu_sprite.position = Vector2(820, 510)
	imbu_sprite.scale = Vector2(0.25, 0.25)
	imbu_sprite.modulate.a = 0.0
	if sfx_player:
		sfx_player.stream = SFX_IMBU_CRASH
		sfx_player.play()
	var tw_imbu := create_tween().set_parallel(true)
	tw_imbu.tween_property(imbu_sprite, "position", Vector2(820, 435), 0.9).set_trans(Tween.TRANS_BACK)
	tw_imbu.tween_property(imbu_sprite, "scale", Vector2(1.0, 1.0), 0.9).set_trans(Tween.TRANS_BACK)
	tw_imbu.tween_property(imbu_sprite, "modulate:a", 1.0, 0.7)
	await tw_imbu.finished

	var panic_cmds: Array[EventCommand] = [
		_make_text("Pemburu", "A-apa itu?! Makhluk gurita raksasa dengan sembilan lengan muncul dari pusaran laut!!", 1, 0),
		_make_text("Pemburu", "Ombaknya terlalu besar! Jaring kita terlepas! Cepat putar haluan, lari!", 1, 0),
	]
	await EventManager.run_event_sequence(panic_cmds, self)

	# 3. Poachers pushed offscreen, net cleared, Dugong swims safely
	if poacher_net:
		poacher_net.visible = false
	var tw_flee := create_tween().set_parallel(true)
	tw_flee.tween_property(perahu_pemburu, "position", Vector2(1380, 450), 1.1).set_trans(Tween.TRANS_QUAD)
	tw_flee.tween_property(dugong_sprite, "position", Vector2(700, 465), 1.0).set_trans(Tween.TRANS_SINE)
	await tw_flee.finished
	perahu_pemburu.visible = false

	# 4. Mysterious gaze between Imbu (portrait 9) and Player before descending
	var gaze_cmds: Array[EventCommand] = [
		_make_text("Sosok Misterius", "...", 1, 9),
		_make_text("{player_name}", "Makhluk itu... menatap ke arahku, lalu membantu mengusir para pemburu tanpa melukai siapa pun?", 1, 9),
		_make_text("{player_name}", "Siapa sebenarnya sosok itu? Sebaiknya aku kembali ke Kota Wangi-Wangi dan menceritakannya pada Wa Ode!", 1, 0),
	]
	await EventManager.run_event_sequence(gaze_cmds, self)

	var tw_subside := create_tween().set_parallel(true)
	tw_subside.tween_property(imbu_sprite, "modulate:a", 0.0, 0.8)
	tw_subside.tween_property(whirlpool_sprite, "scale", Vector2(0.1, 0.1), 0.8)
	await tw_subside.finished
	imbu_sprite.visible = false
	whirlpool_sprite.visible = false

	StoryState.set_flag("QUEST_2_IMBU_SEEN", true)
	GameplayManager.unlock_almanac("dugong")
	GameplayManager.unlock_almanac("padang_lamun")
	GameplayManager.unlock_almanac("legenda_imbu")
	GameplayManager.advance_quest2_stage(4)
	StoryState.save_game("res://src/world/teluk_sombu/teluk_sombu.tscn", Vector2(520, 290))
	GameplayManager.show_notification("Kembali ke Kota Wangi-Wangi untuk menceritakan kejadian ini pada Wa Ode!", 4.0)
	_cutscene_active = false
