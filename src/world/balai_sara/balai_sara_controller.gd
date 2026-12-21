extends Node2D

const SFX_RELIC_CHIME := preload("res://assets/audio/sfx/quest3/relic_chime.wav")
const SFX_WHISPER := preload("res://assets/audio/sfx/quest3/walillah_whisper.wav")

@onready var hall_tint: CanvasModulate = %HallTint
@onready var cahaya_wisp: Sprite2D = %CahayaWisp
@onready var cap_sprite: Sprite2D = %CapMusyawarahSprite
@onready var cap_interact: Interactable = %CapInteractable
@onready var council_group: Node2D = %CouncilMemoryGroup
@onready var sfx_player: AudioStreamPlayer = %SfxPlayer

var _anim_timer: float = 0.0
var _wisp_frame: int = 0
var _cutscene_active: bool = false


func _ready() -> void:
	if cap_interact:
		cap_interact.interact = _on_interact_cap
	_refresh_scene_state()


func _process(delta: float) -> void:
	_anim_timer += delta
	if cahaya_wisp and cahaya_wisp.visible:
		cahaya_wisp.position.y = 224.0 + sin(_anim_timer * 2.5) * 6.0
		if int(_anim_timer / 0.35) != _wisp_frame:
			_wisp_frame = int(_anim_timer / 0.35)
			cahaya_wisp.region_rect = Rect2(32 if (_wisp_frame % 2 == 1) else 0, 0, 32, 32)
	if cap_sprite and cap_sprite.visible:
		cap_sprite.position.y = sin(_anim_timer * 2.8) * 2.5


func _refresh_scene_state() -> void:
	var relic2_found := StoryState != null and StoryState.get_flag("QUEST_3_RELIC_2_FOUND", false)
	var relic1_found := StoryState != null and StoryState.get_flag("QUEST_3_RELIC_1_FOUND", false)
	if cap_sprite:
		cap_sprite.visible = not relic2_found
	if cahaya_wisp:
		cahaya_wisp.visible = (relic1_found and not relic2_found)
	if council_group:
		council_group.visible = false
	if hall_tint:
		hall_tint.color = Color(0.96, 0.94, 0.90, 1.0)


func _make_text(speaker: String, msg: String, left_p: int = 1, right_p: int = 0) -> CommandShowText:
	var cmd := CommandShowText.new()
	cmd.character_name = speaker
	cmd.text = msg
	cmd.left_portrait = left_p
	cmd.left_is_visible = (left_p != 0)
	cmd.right_portrait = right_p
	cmd.right_is_visible = (right_p != 0)
	return cmd


func _on_interact_cap() -> void:
	if _cutscene_active or EventManager.is_processing_event:
		return

	if StoryState and StoryState.get_flag("QUEST_3_RELIC_2_FOUND", false):
		EventManager.run_event_sequence([
			_make_text("Balai Sara", "Meja musyawarah Empat Sara kembali hening. Kesaksian Sara Mandati telah kamu catat.", 1, 0)
		], self)
		return

	if not (StoryState and StoryState.get_flag("QUEST_3_RELIC_1_FOUND", false)):
		EventManager.run_event_sequence([
			_make_text("{player_name}", "Ini Balai Sara — tempat musyawarah adat Empat Sara. Temukan dulu jejak pertama cahaya di Hutan Bungi (Mata Air Moli'i).", 1, 0)
		], self)
		return

	_cutscene_active = true
	if sfx_player:
		sfx_player.stream = SFX_RELIC_CHIME
		sfx_player.play()
	if hall_tint:
		var tw := create_tween()
		tw.tween_property(hall_tint, "color", Color(0.68, 0.72, 0.88, 1.0), 0.7)
	if council_group:
		council_group.visible = true
		council_group.modulate.a = 0.0
		var tw_c := create_tween()
		tw_c.tween_property(council_group, "modulate:a", 1.0, 0.8)

	if sfx_player and SFX_WHISPER:
		await get_tree().create_timer(0.6).timeout
		sfx_player.stream = SFX_WHISPER
		sfx_player.play()

	var cmds: Array[EventCommand] = [
		_make_text("{player_name}", "Sebuah Cap Musyawarah tua tergeletak di meja sidang Balai Sara... Suasana ruangan mendadak berubah menegangkan.", 1, 0),
		_make_text("Kilasan Memori — Sidang Empat Sara", "\"Empat Sara telah hadir lengkap: La Ode Bagea (Sara Wanse), La Ode Mone (Sara Mandati), La Ode Jasi (Sara Liya), dan La Ode Parinda (Sara Kapota).\"", 1, 4),
		_make_text("Kilasan Memori — Sara Mandati", "Suara sidang berdebat mencari kebenaran atas Wambuliga menurut hukum adat pulau, di antara keraguan dan desakan fitnah...", 1, 4),
		_make_text("Kesaksian Sara Mandati", "Jejak Kedua ditemukan: Cap Musyawarah (Sidang Adat Empat Sara).", 1, 0),
		_make_text("Cahaya dari Tepi Laut", "\"Sebelum laut menjawab, sumpah harus diucapkan.\"\nKembalilah ke Pantai Wambuliga dan temukan Batu Sumpah!", 1, 0),
	]
	await EventManager.run_event_sequence(cmds, self)

	trigger_relic_for_test()
	GameplayManager.show_notification("Cap Musyawarah ditemukan! Kembali ke Pantai Wambuliga untuk mencari Batu Sumpah.", 4.0)
	_cutscene_active = false


func trigger_relic_for_test() -> void:
	if StoryState and not StoryState.get_flag("QUEST_3_RELIC_2_FOUND", false):
		GameplayManager.give_item("cap_musyawarah", 1)
		GameplayManager.unlock_almanac("empat_sara")
		StoryState.set_flag("QUEST_3_RELIC_2_FOUND", true)
		GameplayManager.advance_quest3_stage(4)
		var pos := Vector2(480, 320)
		var player := PlayerManager.get_player()
		if player and is_instance_valid(player):
			pos = player.global_position
		StoryState.save_game("res://src/world/balai_sara/balai_sara.tscn", pos)
	_refresh_scene_state()
