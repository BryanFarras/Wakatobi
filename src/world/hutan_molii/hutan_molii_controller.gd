extends Node2D

const SFX_RELIC_CHIME := preload("res://assets/audio/sfx/quest3/relic_chime.wav")
const SFX_WHISPER := preload("res://assets/audio/sfx/quest3/walillah_whisper.wav")

@onready var forest_tint: CanvasModulate = %ForestTint
@onready var cahaya_wisp: Sprite2D = %CahayaWisp
@onready var relic_sprite: Sprite2D = %TempurungAirSprite
@onready var relic_interact: Interactable = %RelicInteractable
@onready var memory_group: Node2D = %MemoryGroup
@onready var sfx_player: AudioStreamPlayer = %SfxPlayer

var _anim_timer: float = 0.0
var _wisp_frame: int = 0
var _cutscene_active: bool = false


func _ready() -> void:
	if relic_interact:
		relic_interact.interact = _on_interact_relic
	_refresh_scene_state()


func _process(delta: float) -> void:
	_anim_timer += delta
	if cahaya_wisp and cahaya_wisp.visible:
		cahaya_wisp.position.y = 440.0 + sin(_anim_timer * 2.4) * 8.0
		if int(_anim_timer / 0.35) != _wisp_frame:
			_wisp_frame = int(_anim_timer / 0.35)
			cahaya_wisp.region_rect = Rect2(32 if (_wisp_frame % 2 == 1) else 0, 0, 32, 32)
	if relic_sprite and relic_sprite.visible:
		relic_sprite.position.y = sin(_anim_timer * 3.0) * 3.0


func _refresh_scene_state() -> void:
	var relic_found := StoryState != null and StoryState.get_flag("QUEST_3_RELIC_1_FOUND", false)
	var stage := GameplayManager.get_quest3_stage()
	if relic_sprite:
		relic_sprite.visible = not relic_found
	if cahaya_wisp:
		cahaya_wisp.visible = (stage >= 2 and not relic_found)
	if memory_group:
		memory_group.visible = false
	if forest_tint:
		forest_tint.color = Color(0.95, 0.98, 0.95, 1.0)


func _make_text(speaker: String, msg: String, left_p: int = 1, right_p: int = 0) -> CommandShowText:
	var cmd := CommandShowText.new()
	cmd.character_name = speaker
	cmd.text = msg
	cmd.left_portrait = left_p
	cmd.left_is_visible = (left_p != 0)
	cmd.right_portrait = right_p
	cmd.right_is_visible = (right_p != 0)
	return cmd


func _on_interact_relic() -> void:
	if _cutscene_active or EventManager.is_processing_event:
		return

	if StoryState and StoryState.get_flag("QUEST_3_RELIC_1_FOUND", false):
		EventManager.run_event_sequence([
			_make_text("Mata Air Moli'i", "Mata air Moli'i Pu'u-Pu'u terasa tenang. Kesaksian Sara Wanse tentang awal fitnah telah tersimpan.", 1, 0)
		], self)
		return

	if GameplayManager.get_quest3_stage() < 2:
		EventManager.run_event_sequence([
			_make_text("{player_name}", "Ada tempurung air tua berlumut di dekat Mata Air Moli'i Pu'u-Pu'u... Sebaiknya kutemui Tetua Adat di Pantai Wambuliga terlebih dahulu.", 1, 0)
		], self)
		return

	_cutscene_active = true
	if sfx_player:
		sfx_player.stream = SFX_RELIC_CHIME
		sfx_player.play()
	if forest_tint:
		var tw := create_tween()
		tw.tween_property(forest_tint, "color", Color(0.62, 0.78, 0.88, 1.0), 0.7)
	if memory_group:
		memory_group.visible = true
		memory_group.modulate.a = 0.0
		var tw_m := create_tween()
		tw_m.tween_property(memory_group, "modulate:a", 1.0, 0.8)

	if sfx_player and SFX_WHISPER:
		await get_tree().create_timer(0.6).timeout
		sfx_player.stream = SFX_WHISPER
		sfx_player.play()

	var cmds: Array[EventCommand] = [
		_make_text("{player_name}", "Cahaya dari laut berhenti di Mata Air Moli'i Pu'u-Pu'u... Tempurung air tua ini memancarkan bayangan masa lalu!", 1, 0),
		_make_text("Kilasan Memori — Warga", "(Berbisik) Lihat perempuan itu... katamu ia melanggar pantangan adat desa?", 1, 8),
		_make_text("Kilasan Memori — Wambuliga", "Semua hanya kabar bohong yang menyebar di sumber air ini... Mengapa tak ada yang mau mendengar?", 1, 8),
		_make_text("Kesaksian Sara Wanse", "Jejak Pertama ditemukan: Tempurung Air Moli'i (Awal Fitnah).", 1, 0),
		_make_text("Petunjuk Cahaya", "\"Mereka yang mendengar kabar itu berkumpul untuk memutuskan nasibnya.\"\nTemui jejak berikutnya di Balai Sara, Kota Wangi-Wangi.", 1, 0),
	]
	await EventManager.run_event_sequence(cmds, self)

	trigger_relic_for_test()
	GameplayManager.show_notification("Tempurung Air ditemukan! Lanjutkan ke Balai Sara di Kota Wangi-Wangi.", 4.0)
	_cutscene_active = false


func trigger_relic_for_test() -> void:
	if StoryState and not StoryState.get_flag("QUEST_3_RELIC_1_FOUND", false):
		GameplayManager.give_item("tempurung_air", 1)
		StoryState.set_flag("QUEST_3_RELIC_1_FOUND", true)
		GameplayManager.advance_quest3_stage(3)
		var pos := Vector2(640, 325)
		var player := PlayerManager.get_player()
		if player and is_instance_valid(player):
			pos = player.global_position
		StoryState.save_game("res://src/world/hutan_molii/hutan_molii.tscn", pos)
	_refresh_scene_state()
