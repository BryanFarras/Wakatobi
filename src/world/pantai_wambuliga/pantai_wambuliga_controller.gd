extends Node2D

const SFX_WHISPER := preload("res://assets/audio/sfx/quest3/walillah_whisper.wav")
const SFX_RELIC_CHIME := preload("res://assets/audio/sfx/quest3/relic_chime.wav")
const SFX_GERBANG_OPEN := preload("res://assets/audio/sfx/quest3/gerbang_open.wav")
const SFX_RESTORE := preload("res://assets/audio/sfx/quest3/walillah_restore.wav")

@onready var walillah_filter: CanvasModulate = %WalillahFilter
@onready var mist_overlay: ColorRect = %MistOverlay
@onready var imbu_sprite: Sprite2D = %ImbuSprite
@onready var hiu_sprite: Sprite2D = %HiuKuningSprite
@onready var wambuliga_sprite: Sprite2D = %WambuligaSprite
@onready var light_orbs: Array[Sprite2D] = [%LightOrb1, %LightOrb2, %LightOrb3, %LightOrb4]
@onready var gathering_npcs: Node2D = %GatheringNPCs

@onready var tetua_interact: Interactable = %TetuaInteractable
@onready var batu_spot: Node2D = %BatuSumpahSpot
@onready var batu_interact: Interactable = %BatuSumpahInteractable
@onready var kaca_spot: Node2D = %PecahanKacaSpot
@onready var kaca_interact: Interactable = %PecahanKacaInteractable
@onready var gerbang_node: Node2D = %GerbangWalillahNode
@onready var door_to_walillah: Area2D = %DoorToWalillah
@onready var oath_overlay: CanvasLayer = %OathOverlayLayer
@onready var sfx_player: AudioStreamPlayer = %SfxPlayer
@onready var normal_ambience: AudioStreamPlayer = %NormalAmbienceAudio

var _anim_timer: float = 0.0
var _hiu_frame: int = 0
var _cutscene_active: bool = false


func _ready() -> void:
	if StoryState and StoryState.get_flag("QUEST_2_COMPLETED", false):
		if GameplayManager.get_quest3_stage() < 1:
			GameplayManager.advance_quest3_stage(1)
	if QuestData and QuestData.get_quest_status("quest_3_gerbang_walillah") == "not_started":
		if StoryState and StoryState.get_flag("QUEST_2_COMPLETED", false):
			QuestData.accept_quest_by_id("quest_3_gerbang_walillah")

	if tetua_interact:
		tetua_interact.interact = _on_interact_tetua
	if batu_interact:
		batu_interact.interact = _on_interact_batu_sumpah
	if kaca_interact:
		kaca_interact.interact = _on_interact_pecahan_kaca

	_refresh_scene_state()

	if StoryState and StoryState.get_flag("QUEST_3_WALILLAH_RESTORED", false) and not StoryState.get_flag("QUEST_3_COMPLETED", false):
		call_deferred("_run_epilog_pemulihan_cutscene")


func _process(delta: float) -> void:
	_anim_timer += delta
	if hiu_sprite and hiu_sprite.visible:
		hiu_sprite.position.y = 465.0 + sin(_anim_timer * 2.5) * 4.0
		if int(_anim_timer / 0.4) != _hiu_frame:
			_hiu_frame = int(_anim_timer / 0.4)
			hiu_sprite.region_rect = Rect2(48 if (_hiu_frame % 2 == 1) else 0, 0, 48, 48)
	if imbu_sprite and imbu_sprite.visible:
		imbu_sprite.position.y = 445.0 + sin(_anim_timer * 1.6) * 5.0


func _refresh_scene_state() -> void:
	var stage := GameplayManager.get_quest3_stage()
	var relic2_done := StoryState != null and StoryState.get_flag("QUEST_3_RELIC_2_FOUND", false)
	var relic3_done := StoryState != null and StoryState.get_flag("QUEST_3_RELIC_3_FOUND", false)
	var relic4_done := StoryState != null and StoryState.get_flag("QUEST_3_RELIC_4_FOUND", false)
	var restored := StoryState != null and StoryState.get_flag("QUEST_3_WALILLAH_RESTORED", false)
	var q3_done := StoryState != null and StoryState.get_flag("QUEST_3_COMPLETED", false)

	if batu_spot:
		batu_spot.visible = (relic2_done and not relic3_done)
	if kaca_spot:
		kaca_spot.visible = (relic3_done and not relic4_done)
	if gerbang_node:
		gerbang_node.visible = relic4_done
	if door_to_walillah:
		door_to_walillah.set_deferred("monitoring", relic4_done)

	if gathering_npcs:
		gathering_npcs.visible = (stage == 1 or restored or q3_done)
	if wambuliga_sprite:
		wambuliga_sprite.visible = false
	if imbu_sprite and not _cutscene_active:
		imbu_sprite.visible = false
	if hiu_sprite and not _cutscene_active:
		hiu_sprite.visible = false

	if not _cutscene_active:
		if restored or q3_done:
			if walillah_filter:
				walillah_filter.color = Color.WHITE
			if mist_overlay:
				mist_overlay.color = Color(0.75, 0.82, 0.92, 0.0)
		elif stage >= 1:
			# Senja atmosphere before Walillah is restored
			if walillah_filter:
				walillah_filter.color = Color(0.84, 0.78, 0.86, 1.0)
			if mist_overlay:
				mist_overlay.color = Color(0.70, 0.78, 0.90, 0.14)


func _make_text(speaker: String, msg: String, left_p: int = 1, right_p: int = 0) -> CommandShowText:
	var cmd := CommandShowText.new()
	cmd.character_name = speaker
	cmd.text = msg
	cmd.left_portrait = left_p
	cmd.left_is_visible = (left_p != 0)
	cmd.right_portrait = right_p
	cmd.right_is_visible = (right_p != 0)
	return cmd


func _on_interact_tetua() -> void:
	if _cutscene_active or EventManager.is_processing_event:
		return

	if StoryState and StoryState.get_flag("QUEST_3_COMPLETED", false):
		EventManager.run_event_sequence([
			_make_text("Tetua Adat", "Terima kasih telah menjaga cerita Empat Sara dan Wambuliga, Penjaga Wakatobi. Selama kisah ini hidup, Wakatobi akan selalu hidup.", 1, 4)
		], self)
		return

	if not (StoryState and StoryState.get_flag("QUEST_2_COMPLETED", false)):
		EventManager.run_event_sequence([
			_make_text("Tetua Adat", "Angin senja Pantai Wambuliga masih tenang. Selesaikan dahulu urusanmu di Teluk Sombu bersama Wa Ode.", 1, 4)
		], self)
		return

	var stage := GameplayManager.get_quest3_stage()
	if stage >= 2:
		var hint := "Ikuti jejak cahaya ke Mata Air Moli'i di Hutan Bungi (utara pantai ini)."
		if stage == 3:
			hint = "Jejak berikutnya menunggumu di Balai Sara, Kota Wangi-Wangi."
		elif stage == 4:
			hint = "Cahaya kembali ke pantai ini. Carilah Batu Sumpah yang berkilau keemasan!"
		elif stage == 5:
			hint = "Perhatikan bibir pantai yang menghadap Kapota — Pecahan Kaca Rindi Walillah menunggumu."
		elif stage == 6:
			hint = "Gerbang Walillah telah terbuka di timur pantai! Masuki cahaya untuk menemukan kebenaran terakhir."
		EventManager.run_event_sequence([
			_make_text("Tetua Adat", hint, 1, 4)
		], self)
		return

	await _run_stage1_imbu_call_cutscene()


func _run_stage1_imbu_call_cutscene() -> void:
	_cutscene_active = true
	if mist_overlay:
		var tw_m := create_tween()
		tw_m.tween_property(mist_overlay, "color", Color(0.62, 0.72, 0.88, 0.34), 1.0)
	if walillah_filter:
		var tw_f := create_tween()
		tw_f.tween_property(walillah_filter, "color", Color(0.64, 0.66, 0.82, 1.0), 1.0)
	if sfx_player:
		sfx_player.stream = SFX_WHISPER
		sfx_player.play()

	var intro_cmds: Array[EventCommand] = [
		_make_text("Tetua Adat", "Ombak mendadak berhenti... angin senja pun terdiam. Sudah lama aku tidak melihat tanda seperti ini.", 1, 4),
		_make_text("Tetua Adat", "Walillah mulai membuka jalannya. Jangan menyerang — lihat saja ke arah laut...", 1, 4),
	]
	await EventManager.run_event_sequence(intro_cmds, self)

	# Tahap 2: Imbu rises silently out of deep mist
	imbu_sprite.visible = true
	imbu_sprite.position = Vector2(720, 480)
	imbu_sprite.modulate.a = 0.0
	var tw_imbu := create_tween().set_parallel(true)
	tw_imbu.tween_property(imbu_sprite, "position", Vector2(720, 445), 1.0).set_trans(Tween.TRANS_SINE)
	tw_imbu.tween_property(imbu_sprite, "modulate:a", 1.0, 0.9)
	await tw_imbu.finished

	# Four golden lights burst outward toward the 4 relic destinations
	var targets := [Vector2(1120, 90), Vector2(90, 210), Vector2(580, 310), Vector2(860, 332)]
	var tw_orbs := create_tween().set_parallel(true)
	for i in range(light_orbs.size()):
		var orb := light_orbs[i]
		orb.visible = true
		orb.position = Vector2(720, 430)
		orb.modulate.a = 1.0
		tw_orbs.tween_property(orb, "position", targets[i], 1.2).set_trans(Tween.TRANS_QUAD)
		tw_orbs.tween_property(orb, "modulate:a", 0.0, 1.2)
	await tw_orbs.finished
	for orb in light_orbs:
		orb.visible = false

	var after_cmds: Array[EventCommand] = [
		_make_text("{player_name}", "Dari mata Imbu muncul satu cahaya besar yang pecah menjadi empat sinar menuju empat tempat!", 1, 9),
		_make_text("Tetua Adat", "Ikuti cahaya itu, temukan keempat peninggalan Empat Sara. Sinar pertama mengarah ke Hutan Bungi — Mata Air Moli'i Pu'u-Pu'u di sebelah utara.", 1, 4),
	]
	await EventManager.run_event_sequence(after_cmds, self)

	var tw_hide := create_tween()
	tw_hide.tween_property(imbu_sprite, "modulate:a", 0.0, 0.6)
	await tw_hide.finished
	imbu_sprite.visible = false

	trigger_stage2_for_test()
	GameplayManager.show_notification("Ikuti cahaya pertama ke utara menuju Hutan Bungi (Mata Air Moli'i)!", 4.0)
	_cutscene_active = false


func _on_interact_batu_sumpah() -> void:
	if _cutscene_active or EventManager.is_processing_event:
		return
	if not (StoryState and StoryState.get_flag("QUEST_3_RELIC_2_FOUND", false)) or StoryState.get_flag("QUEST_3_RELIC_3_FOUND", false):
		return

	_cutscene_active = true
	if sfx_player:
		sfx_player.stream = SFX_RELIC_CHIME
		sfx_player.play()

	wambuliga_sprite.visible = true
	wambuliga_sprite.position = Vector2(580, 322)
	wambuliga_sprite.modulate = Color(0.82, 0.96, 1.0, 0.0)
	var tw_w := create_tween()
	tw_w.tween_property(wambuliga_sprite, "modulate:a", 0.95, 0.7)
	await tw_w.finished

	if oath_overlay:
		oath_overlay.visible = true

	var cmds: Array[EventCommand] = [
		_make_text("{player_name}", "Batu karang ini memancarkan cahaya keemasan samar... Sosok Wambuliga berdiri menghadap lautan!", 1, 8),
		_make_text("Kilasan Memori — Wambuliga", "\"Jika aku bersalah, biarlah laut mengambilku.\nJika aku tidak bersalah, biarlah laut mengembalikanku.\"", 1, 8),
		_make_text("Kesaksian Sara Liya", "Jejak Ketiga ditemukan: Batu Sumpah Wambuliga. Lihat pecahan cahaya berkilau di bibir pantai ke arah Kapota!", 1, 0),
	]
	await EventManager.run_event_sequence(cmds, self)

	if oath_overlay:
		oath_overlay.visible = false
	var tw_step := create_tween().set_parallel(true)
	tw_step.tween_property(wambuliga_sprite, "position", Vector2(580, 385), 1.0)
	tw_step.tween_property(wambuliga_sprite, "modulate:a", 0.0, 1.0)
	await tw_step.finished
	wambuliga_sprite.visible = false

	trigger_relic3_for_test()
	GameplayManager.show_notification("Batu Sumpah ditemukan! Periksa Pecahan Kaca Rindi Walillah di bibir pantai.", 4.0)
	_cutscene_active = false


func _on_interact_pecahan_kaca() -> void:
	if _cutscene_active or EventManager.is_processing_event:
		return
	if not (StoryState and StoryState.get_flag("QUEST_3_RELIC_3_FOUND", false)) or StoryState.get_flag("QUEST_3_RELIC_4_FOUND", false):
		return

	_cutscene_active = true
	if sfx_player:
		sfx_player.stream = SFX_GERBANG_OPEN
		sfx_player.play()
	GameplayManager.trigger_realm_shift(true)

	# Quick earth-tremor camera pulse via root offset
	var orig_pos := position
	var tw_shake := create_tween()
	for _i in range(6):
		tw_shake.tween_property(self, "position", orig_pos + Vector2(randf_range(-5.0, 5.0), randf_range(-3.0, 3.0)), 0.06)
	tw_shake.tween_property(self, "position", orig_pos, 0.06)
	await tw_shake.finished

	imbu_sprite.visible = true
	imbu_sprite.position = Vector2(900, 445)
	imbu_sprite.modulate.a = 0.0
	hiu_sprite.visible = true
	hiu_sprite.position = Vector2(1010, 465)
	hiu_sprite.modulate.a = 0.0
	var tw_appear := create_tween().set_parallel(true)
	tw_appear.tween_property(imbu_sprite, "modulate:a", 1.0, 0.8)
	tw_appear.tween_property(hiu_sprite, "modulate:a", 1.0, 0.8)
	await tw_appear.finished

	gerbang_node.visible = true
	gerbang_node.modulate.a = 0.0
	var tw_gate := create_tween()
	tw_gate.tween_property(gerbang_node, "modulate:a", 1.0, 0.9)
	await tw_gate.finished

	var cmds: Array[EventCommand] = [
		_make_text("{player_name}", "Pecahan Kaca Rindi Walillah! Laut berubah gelap... Imbu dan seekor Hiu Kuning muncul dari dalam air!", 1, 9),
		_make_text("Imbu", "\"Sekarang kau telah mengetahui apa yang diketahui Empat Sara.\nTetapi masih ada satu bagian cerita yang belum diketahui manusia. Cari tahu.\"", 1, 9),
	]
	await EventManager.run_event_sequence(cmds, self)

	trigger_relic4_for_test()
	_cutscene_active = false
	if SceneManager:
		SceneManager.go_to_door("res://src/world/walillah_realm/walillah_realm.tscn", "from_wambuliga")


func _run_epilog_pemulihan_cutscene() -> void:
	if _cutscene_active:
		return
	_cutscene_active = true
	if sfx_player:
		sfx_player.stream = SFX_RESTORE
		sfx_player.play()
	GameplayManager.trigger_realm_shift(false)
	if walillah_filter:
		walillah_filter.color = Color.WHITE
	if mist_overlay:
		mist_overlay.color = Color(0.75, 0.82, 0.92, 0.0)
	if gathering_npcs:
		gathering_npcs.visible = true

	wambuliga_sprite.visible = true
	wambuliga_sprite.position = Vector2(580, 338)
	wambuliga_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)

	var cmds: Array[EventCommand] = [
		_make_text("Wambuliga", "Terima kasih telah mengingat dan mengumpulkan kisah ini, {player_name}.", 1, 8),
		_make_text("Tetua Adat", "Cahaya kembali ke Pantai Wambuliga! Warga desa berkumpul menyambut kembalinya kisah warisan leluhur.", 1, 4),
		_make_text("Wa Ode", "Sekarang semua tahu kebenarannya — selama kita menghormati batas alam dan adat, Wakatobi akan selalu terjaga.", 1, 5),
	]
	await EventManager.run_event_sequence(cmds, self)

	var tw_farewell := create_tween()
	tw_farewell.tween_property(wambuliga_sprite, "modulate:a", 0.0, 1.0)
	await tw_farewell.finished
	wambuliga_sprite.visible = false

	_finalize_quest_3()
	_cutscene_active = false


func trigger_stage2_for_test() -> void:
	if StoryState:
		StoryState.set_flag("QUEST_3_IMBU_CALLED", true)
	GameplayManager.advance_quest3_stage(2)
	_refresh_scene_state()


func trigger_relic3_for_test() -> void:
	if StoryState and not StoryState.get_flag("QUEST_3_RELIC_3_FOUND", false):
		GameplayManager.give_item("batu_sumpah", 1)
		StoryState.set_flag("QUEST_3_RELIC_3_FOUND", true)
		GameplayManager.advance_quest3_stage(5)
		StoryState.save_game("res://src/world/pantai_wambuliga/pantai_wambuliga.tscn", Vector2(580, 290))
	_refresh_scene_state()


func trigger_relic4_for_test() -> void:
	if StoryState and not StoryState.get_flag("QUEST_3_RELIC_4_FOUND", false):
		GameplayManager.give_item("pecahan_kaca_rindi", 1)
		GameplayManager.unlock_almanac("hiu_kuning")
		GameplayManager.unlock_almanac("walillah_rindi")
		StoryState.set_flag("QUEST_3_RELIC_4_FOUND", true)
		GameplayManager.advance_quest3_stage(6)
		StoryState.save_game("res://src/world/pantai_wambuliga/pantai_wambuliga.tscn", Vector2(880, 300))
	_refresh_scene_state()


func _finalize_quest_3() -> void:
	if StoryState == null:
		return
	StoryState.set_flag("QUEST_3_COMPLETED", true)
	StoryState.set_flag("ACHIEVEMENT_PENJAGA_WAKATOBI", true)
	GameplayManager.advance_quest3_stage(8)
	GameplayManager.add_reputation(35.0)
	GameplayManager.unlock_almanac("empat_sara")
	GameplayManager.unlock_almanac("legenda_wambuliga")
	GameplayManager.unlock_almanac("walillah_rindi")
	GameplayManager.unlock_almanac("hiu_kuning")
	GameplayManager.unlock_almanac("warisan_wakatobi")
	GameplayManager.log_diary("diary_day4")

	if QuestData and QuestData.get_quest_status("quest_3_gerbang_walillah") == "not_started":
		QuestData.accept_quest_by_id("quest_3_gerbang_walillah")
	QuestData.try_complete_quest("quest_3_gerbang_walillah")

	var player := PlayerManager.get_player()
	var pos := player.global_position if (player and is_instance_valid(player)) else Vector2(460, 260)
	StoryState.save_game("res://src/world/pantai_wambuliga/pantai_wambuliga.tscn", pos)

	GameplayManager.show_manuscript_modal(
		"ENSIKLOPEDIA TERAKHIR: WARISAN WAKATOBI",
		"\"Warisan tidak hanya berupa tempat, benda, atau bangunan.\nWarisan juga berupa cerita yang terus diingat dan diwariskan.\nSelama cerita itu hidup, Wakatobi akan selalu hidup.\"\n\nTerima kasih telah menyatukan kesaksian Empat Sara, memulihkan Negeri Walillah, dan menjaga seluruh kisah Wakatobi!",
		true,
		true
	)
	_refresh_scene_state()
