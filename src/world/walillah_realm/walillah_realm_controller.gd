extends Node2D

const SFX_WHISPER := preload("res://assets/audio/sfx/quest3/walillah_whisper.wav")
const SFX_RELIC_CHIME := preload("res://assets/audio/sfx/quest3/relic_chime.wav")
const SFX_RESTORE := preload("res://assets/audio/sfx/quest3/walillah_restore.wav")

@onready var walillah_filter: CanvasModulate = %WalillahFilter
@onready var peti_sprite: Sprite2D = %PetiWalillah
@onready var peti_interact: Interactable = %PetiInteractable
@onready var imbu_sprite: Sprite2D = %ImbuSprite
@onready var hiu_sprite: Sprite2D = %HiuKuningSprite
@onready var wambuliga_sprite: Sprite2D = %WambuligaSprite
@onready var door_to_wambuliga: Area2D = %DoorToWambuliga
@onready var echo_zone_1: Area2D = %MemoryEchoZone1
@onready var echo_zone_2: Area2D = %MemoryEchoZone2
@onready var echo_zone_3: Area2D = %MemoryEchoZone3
@onready var sfx_player: AudioStreamPlayer = %SfxPlayer
@onready var beacons_root: Node2D = $Beacons

var _anim_timer: float = 0.0
var _beacon_frame: int = 0
var _echo_triggered: Dictionary = {}
var _cutscene_active: bool = false


func _ready() -> void:
	if peti_interact:
		peti_interact.interact = _on_interact_peti
	if echo_zone_1:
		echo_zone_1.body_entered.connect(func(body): _on_echo_zone(body, 1, "Gema Laut: Suara nelayan & ombak berbisik di antara cahaya biru..."))
	if echo_zone_2:
		echo_zone_2.body_entered.connect(func(body): _on_echo_zone(body, 2, "Gema Kenangan: Tawa anak Karia'a & pesan Wa Ode berpadu dengan suara laut..."))
	if echo_zone_3:
		echo_zone_3.body_entered.connect(func(body): _on_echo_zone(body, 3, "Suara Lembut Wambuliga: \"Jangan takut... kebenaran selalu menunggu untuk diingat.\""))

	_refresh_scene_state()

	if StoryState and not StoryState.get_flag("QUEST_3_WALILLAH_ENTERED", false) and not StoryState.get_flag("QUEST_3_WALILLAH_RESTORED", false):
		StoryState.set_flag("QUEST_3_WALILLAH_ENTERED", true)
		call_deferred("_play_opening_whisper")


func _process(delta: float) -> void:
	_anim_timer += delta
	if int(_anim_timer / 0.35) != _beacon_frame:
		_beacon_frame = int(_anim_timer / 0.35)
		if beacons_root:
			for child in beacons_root.get_children():
				if child is Sprite2D:
					child.region_rect = Rect2(32 if (_beacon_frame % 2 == 1) else 0, 0, 32, 32)


func _refresh_scene_state() -> void:
	var restored := StoryState != null and StoryState.get_flag("QUEST_3_WALILLAH_RESTORED", false)
	if peti_sprite:
		peti_sprite.region_rect = Rect2(64 if restored else 0, 0, 64, 48)
	if door_to_wambuliga:
		door_to_wambuliga.set_deferred("monitoring", restored)
	if walillah_filter and not _cutscene_active:
		if restored:
			walillah_filter.color = Color(1.0, 0.96, 0.86, 1.0)
			var qwm = get_node_or_null("%QuestWorldManager")
			if qwm and "is_realm_shifted" in qwm:
				qwm.is_realm_shifted = false
		else:
			walillah_filter.color = Color(0.08, 0.12, 0.28, 1.0)
			var qwm = get_node_or_null("%QuestWorldManager")
			if qwm and "is_realm_shifted" in qwm:
				qwm.is_realm_shifted = true


func _make_text(speaker: String, msg: String, left_p: int = 1, right_p: int = 0) -> CommandShowText:
	var cmd := CommandShowText.new()
	cmd.character_name = speaker
	cmd.text = msg
	cmd.left_portrait = left_p
	cmd.left_is_visible = (left_p != 0)
	cmd.right_portrait = right_p
	cmd.right_is_visible = (right_p != 0)
	return cmd


func _play_opening_whisper() -> void:
	if _cutscene_active or EventManager.is_processing_event:
		return
	if sfx_player:
		sfx_player.stream = SFX_WHISPER
		sfx_player.play()
	GameplayManager.show_notification("Ikuti cahaya hologram menuju ujung timur Negeri Walillah...", 4.0)


func _on_echo_zone(body: Node2D, zone_id: int, caption: String) -> void:
	if not (body.is_in_group("player") or body.name == "Player"):
		return
	if _echo_triggered.get(zone_id, false):
		return
	_echo_triggered[zone_id] = true
	if sfx_player:
		sfx_player.stream = SFX_WHISPER
		sfx_player.play()
	GameplayManager.show_notification(caption, 3.6)


func _on_interact_peti() -> void:
	if _cutscene_active or EventManager.is_processing_event:
		return

	if StoryState and StoryState.get_flag("QUEST_3_WALILLAH_RESTORED", false):
		EventManager.run_event_sequence([
			_make_text("Peti Walillah", "Peti cahaya telah terbuka dan Halaman Warisan Wakatobi sudah tersimpan dalam ingatanmu. Gunakan gerbang barat untuk kembali ke Pantai Wambuliga.", 1, 0)
		], self)
		return

	_cutscene_active = true
	if peti_sprite:
		peti_sprite.region_rect = Rect2(64, 0, 64, 48)
	if sfx_player:
		sfx_player.stream = SFX_RELIC_CHIME
		sfx_player.play()

	# Cutscene Kebenaran Terakhir: Wambuliga descends, Imbu & Hiu Kuning guide her safely
	wambuliga_sprite.visible = true
	wambuliga_sprite.position = Vector2(1310, 290)
	wambuliga_sprite.modulate.a = 0.0
	imbu_sprite.visible = true
	imbu_sprite.position = Vector2(1245, 290)
	imbu_sprite.modulate.a = 0.0
	hiu_sprite.visible = true
	hiu_sprite.position = Vector2(1265, 425)
	hiu_sprite.modulate.a = 0.0

	var tw_appear := create_tween().set_parallel(true)
	tw_appear.tween_property(wambuliga_sprite, "position", Vector2(1310, 360), 0.9)
	tw_appear.tween_property(wambuliga_sprite, "modulate:a", 1.0, 0.8)
	tw_appear.tween_property(imbu_sprite, "modulate:a", 1.0, 0.8)
	tw_appear.tween_property(hiu_sprite, "modulate:a", 1.0, 0.8)
	await tw_appear.finished

	var truth_cmds: Array[EventCommand] = [
		_make_text("{player_name}", "Di dalam Peti Kebenaran ini ada Halaman Ensiklopedia yang Hilang!", 1, 0),
		_make_text("Kilasan Kebenaran", "Saat melangkah ke laut, laut tidak menghukum Wambuliga. Imbu dan Hiu Kuning menyambut serta menuntunnya menuju Negeri Walillah.", 1, 9),
		_make_text("Suara Laut", "\"Kebenaran tidak pernah hilang — hanya menunggu untuk diingat kembali.\"", 1, 8),
	]
	await EventManager.run_event_sequence(truth_cmds, self)

	# Tahap 10: Pemulihan Walillah — dark world brightens cleanly
	if sfx_player:
		sfx_player.stream = SFX_RESTORE
		sfx_player.play()
	GameplayManager.trigger_realm_shift(false)
	if walillah_filter:
		var tw_light := create_tween()
		tw_light.tween_property(walillah_filter, "color", Color(1.0, 0.96, 0.86, 1.0), 1.3).set_trans(Tween.TRANS_SINE)
		await tw_light.finished

	var reunion_cmds: Array[EventCommand] = [
		_make_text("Wambuliga", "Manusia sering lupa... Tetapi selama ada yang masih mau mendengar, cerita akan tetap hidup.", 1, 8),
		_make_text("Wambuliga", "Terimalah Halaman Terakhir ini, dan bawalah kembali cahaya ke Pantai Wambuliga.", 1, 8),
	]
	await EventManager.run_event_sequence(reunion_cmds, self)

	restore_walillah_for_test()
	_cutscene_active = false

	GameplayManager.show_manuscript_modal(
		"HALAMAN ENSIKLOPEDIA YANG HILANG",
		"Terungkapnya Kebenaran Terakhir:\n\nWambuliga tidak pernah dihukum oleh samudra. Imbu dan Hiu Kuning melindunginya menuju Negeri Walillah — penjaga keseimbangan antara manusia dan alam Wakatobi.",
		false,
		false,
		func():
			if SceneManager:
				SceneManager.go_to_door("res://src/world/pantai_wambuliga/pantai_wambuliga.tscn", "from_walillah")
	)


func restore_walillah_for_test() -> void:
	if StoryState == null:
		return
	StoryState.set_flag("QUEST_3_WALILLAH_RESTORED", true)
	GameplayManager.unlock_almanac("warisan_wakatobi")
	GameplayManager.unlock_almanac("legenda_wambuliga")
	GameplayManager.log_diary("diary_day4")
	GameplayManager.advance_quest3_stage(7)
	StoryState.save_game("res://src/world/walillah_realm/walillah_realm.tscn", Vector2(1290, 360))
	_refresh_scene_state()
