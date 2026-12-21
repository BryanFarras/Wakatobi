extends Control

const NEXT_SCENE := "res://src/world/school/class_2A.tscn"
const NEXT_SPAWN_POS := Vector2(415, 256)

const SFX_LUGGAGE := preload("res://assets/audio/sfx/intro/luggage_trunk.wav")
const SFX_CAR_START := preload("res://assets/audio/sfx/intro/car_door_engine.wav")
const BGS_CAR_ROAD := preload("res://assets/audio/sfx/intro/car_road_loop.wav")
const SFX_PHONE := preload("res://assets/audio/sfx/intro/phone_jingle.wav")
const SFX_BELL := preload("res://assets/audio/sfx/intro/school_bell.wav")
const PORTRAIT_PLAYER := preload("res://assets/textures/portraits/portrait_player.png")

@onready var skyline_layer: Control = %SkylineLayer
@onready var skyline_a: TextureRect = %SkylineA
@onready var skyline_b: TextureRect = %SkylineB
@onready var sfx_caption: Label = %SfxCaption
@onready var dialogue_panel: PanelContainer = %DialoguePanel
@onready var portrait_rect: TextureRect = %PortraitRect
@onready var speaker_label: Label = %SpeakerLabel
@onready var dialogue_text: RichTextLabel = %DialogueText
@onready var continue_hint: Label = %ContinueHint
@onready var choice_box: HBoxContainer = %ChoiceBox
@onready var btn_choice_yes: Button = %BtnChoiceYes
@onready var btn_choice_no: Button = %BtnChoiceNo

@onready var phone_overlay: Control = %PhoneOverlay
@onready var name_input: LineEdit = %NameInput
@onready var btn_login: Button = %BtnLogin
@onready var login_status: Label = %LoginStatus
@onready var btn_skip: Button = %BtnSkip

@onready var sfx_player: AudioStreamPlayer = %SfxPlayer
@onready var bgs_player: AudioStreamPlayer = %BgsPlayer

var _waiting_for_advance: bool = false
var _is_typing: bool = false
var _waiting_for_choice: bool = false
var _waiting_for_phone: bool = false
var _choice_index: int = -1
var _skipped: bool = false
var _scroll_active: bool = false
var _type_tween: Tween = null
var _bgs_stream: AudioStream = null
var _last_touch_ms: int = -1000


func _ready() -> void:
	add_to_group("no_player_spawn")
	PlayerManager.despawn_player()

	skyline_layer.modulate.a = 0.0
	dialogue_panel.visible = false
	choice_box.visible = false
	phone_overlay.visible = false
	sfx_caption.text = ""
	login_status.text = ""

	btn_choice_yes.pressed.connect(func(): _pick_choice(0))
	btn_choice_no.pressed.connect(func(): _pick_choice(1))
	btn_login.pressed.connect(func(): submit_phone_name(name_input.text))
	name_input.text_submitted.connect(func(txt: String): submit_phone_name(txt))
	btn_skip.pressed.connect(_on_skip_pressed)

	if BGS_CAR_ROAD is AudioStreamWAV:
		var duplicated := BGS_CAR_ROAD.duplicate() as AudioStreamWAV
		duplicated.loop_mode = AudioStreamWAV.LOOP_FORWARD
		duplicated.loop_end = int(duplicated.get_length() * duplicated.mix_rate)
		_bgs_stream = duplicated
	else:
		_bgs_stream = BGS_CAR_ROAD

	if DisplayServer.get_name() != "headless":
		call_deferred("_run_cutscene")


func _process(delta: float) -> void:
	if _scroll_active and skyline_a and skyline_b:
		var w := skyline_a.size.x
		if w <= 1.0:
			w = size.x
		skyline_a.position.x -= 90.0 * delta
		skyline_b.position.x = skyline_a.position.x + w
		if skyline_a.position.x <= -w:
			skyline_a.position.x = 0.0
			skyline_b.position.x = w


func _gui_input(event: InputEvent) -> void:
	var now_ms := Time.get_ticks_msec()
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		_last_touch_ms = now_ms
		_handle_advance_input()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if (now_ms - _last_touch_ms) >= 120:
			_handle_advance_input()


func _unhandled_input(event: InputEvent) -> void:
	if _waiting_for_phone:
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("interact"):
		_handle_advance_input()
		get_viewport().set_input_as_handled()


func _handle_advance_input() -> void:
	if _waiting_for_choice or _waiting_for_phone:
		return
	if _is_typing and _type_tween:
		_type_tween.kill()
		dialogue_text.visible_ratio = 1.0
		_is_typing = false
		continue_hint.visible = true
		return
	if _waiting_for_advance:
		_waiting_for_advance = false


func _pick_choice(idx: int) -> void:
	if not _waiting_for_choice:
		return
	_choice_index = idx
	_waiting_for_choice = false
	choice_box.visible = false


func submit_phone_name(raw_name: String) -> String:
	var cleaned := raw_name.strip_edges()
	if cleaned.is_empty():
		cleaned = "Player"
	StoryState.set_variable("player_name", cleaned)
	StoryState.save_game(NEXT_SCENE, NEXT_SPAWN_POS)
	if login_status:
		login_status.text = "Login User: %s\nSelamat datang!" % cleaned
	_waiting_for_phone = false
	return cleaned


func _play_sfx(stream: AudioStream, vol_db: float = -2.0) -> void:
	if sfx_player and stream:
		sfx_player.stream = stream
		sfx_player.volume_db = vol_db
		sfx_player.play()


func _wait_seconds(sec: float) -> void:
	if _skipped or not is_inside_tree():
		return
	await get_tree().create_timer(sec).timeout


func _show_caption(caption: String, hold: float = 1.1) -> void:
	if _skipped or not is_inside_tree():
		return
	sfx_caption.text = caption
	await _wait_seconds(hold)


func _say(speaker: String, line: String, portrait: Texture2D = null) -> void:
	if _skipped or not is_inside_tree():
		return
	dialogue_panel.visible = true
	choice_box.visible = false
	speaker_label.text = speaker
	if portrait:
		portrait_rect.texture = portrait
		portrait_rect.visible = true
	else:
		portrait_rect.visible = false

	dialogue_text.text = line
	dialogue_text.visible_ratio = 0.0
	continue_hint.visible = false
	_is_typing = true

	var duration := clampf(float(line.length()) * 0.022, 0.35, 2.2)
	_type_tween = create_tween()
	_type_tween.tween_property(dialogue_text, "visible_ratio", 1.0, duration)
	await _type_tween.finished
	_is_typing = false
	if _skipped or not is_inside_tree():
		return

	continue_hint.visible = true
	_waiting_for_advance = true
	while _waiting_for_advance and not _skipped and is_inside_tree():
		await get_tree().process_frame


func _ask_yes_no(prompt_line: String, yes_label: String, no_label: String) -> int:
	if _skipped or not is_inside_tree():
		return 0
	dialogue_panel.visible = true
	portrait_rect.visible = false
	speaker_label.text = "Ayah"
	dialogue_text.text = prompt_line
	dialogue_text.visible_ratio = 1.0
	continue_hint.visible = false

	btn_choice_yes.text = yes_label
	btn_choice_no.text = no_label
	choice_box.visible = true
	_choice_index = -1
	_waiting_for_choice = true
	while _waiting_for_choice and not _skipped and is_inside_tree():
		await get_tree().process_frame
	return _choice_index


func _run_cutscene() -> void:
	# Beat 1: Dark bedroom/driveway packing cue [INTRO Mimpi]
	await _show_caption("— INTRO [Mimpi] —", 0.9)
	_play_sfx(SFX_LUGGAGE, -1.0)
	await _show_caption("[Suara roda koper... koper dimasukkan ke bagasi & bagasi ditutup]", 2.0)

	# Beat 2: Dialogue in the dark before getting into the car
	await _say("Ayah", "Harusnya udah semuanya.")
	await _say("Ayah", "Bu, ayo pergi.")
	await _say("Ibu", "Ayo, Nak, kita harus berangkat.\nNanti kita ketinggalan pesawatnya.")
	if _skipped or not is_inside_tree():
		return

	# Beat 3: Entering car & ignition -> rolling road BGS + scrolling Jakarta night skyline
	dialogue_panel.visible = false
	_play_sfx(SFX_CAR_START, -1.0)
	await _show_caption("[Langkah kaki menuju mobil... pintu ditutup... mesin menyala]", 2.2)
	sfx_caption.text = ""

	if bgs_player:
		bgs_player.stream = _bgs_stream
		bgs_player.volume_db = -10.0
		bgs_player.play()

	_scroll_active = true
	var tw_in := create_tween()
	tw_in.tween_property(skyline_layer, "modulate:a", 1.0, 1.0)
	await tw_in.finished
	await _wait_seconds(1.0)
	if _skipped or not is_inside_tree():
		return

	# Beat 4: Choice prompt (PDF p. 30: "Nak, kamu masih sedih kah?" Yes/No)
	var sadness := await _ask_yes_no("Nak, kamu masih sedih kah?", "Iya, masih sedih...", "Tidak kok, Yah.")
	StoryState.set_flag("intro_still_sad", sadness == 0)

	await _say("Ibu", "Dia kan masih remaja, Yah, pindahan kayak gini pasti buat siapapun seumuran dia gak sih? Sudah lama juga kita di sini.")
	await _say("Ayah", "...Hmmm, bener juga.")
	dialogue_panel.visible = false
	await _wait_seconds(0.5)
	if _skipped or not is_inside_tree():
		return

	await _say("Ayah", "Gimana kalau gini, nak? Ambil ini.")

	# Beat 5: Father hands over Phone + Jingle SFX + Name Registration UI -> Login User
	_play_sfx(SFX_PHONE, 0.0)
	phone_overlay.modulate.a = 0.0
	phone_overlay.visible = true
	name_input.editable = false
	btn_login.disabled = true
	var tw_phone := create_tween()
	tw_phone.tween_property(phone_overlay, "modulate:a", 1.0, 0.45)
	await tw_phone.finished
	if _skipped or not is_inside_tree():
		return

	await _say("Ayah", "Hehehe, itu jadi hadiah untukmu. Gapapa kan?")

	dialogue_panel.visible = false
	name_input.editable = true
	btn_login.disabled = false
	name_input.grab_focus()
	_waiting_for_phone = true
	while _waiting_for_phone and not _skipped and is_inside_tree():
		await get_tree().process_frame
	if _skipped or not is_inside_tree():
		return

	name_input.editable = false
	btn_login.disabled = true
	await _wait_seconds(1.0)
	var tw_phone_out := create_tween()
	tw_phone_out.tween_property(phone_overlay, "modulate:a", 0.0, 0.4)
	await tw_phone_out.finished
	phone_overlay.visible = false

	var pname := str(StoryState.get_variable("player_name", "Player"))
	await _say("Ayah", "Maafin, Ayah, ya, %s.\nAyah tahu ini mendadak banget, tapi Tuhan pasti memberikan jalan terbaik bagi kita." % pname)
	await _say(pname, "...", PORTRAIT_PLAYER)
	if _skipped or not is_inside_tree():
		return

	# Beat 6: Fade out skyline & road hum -> School Bell SFX -> Class 2A transfer
	dialogue_panel.visible = false
	var tw_out := create_tween().set_parallel(true)
	tw_out.tween_property(skyline_layer, "modulate:a", 0.0, 0.9)
	if bgs_player and bgs_player.playing:
		tw_out.tween_property(bgs_player, "volume_db", -40.0, 0.9)
	await tw_out.finished
	_scroll_active = false
	if bgs_player:
		bgs_player.stop()

	await _wait_seconds(0.5)
	_play_sfx(SFX_BELL, 0.0)
	await _show_caption("[Bel Sekolah Berbunyi — Hari Pertama di SMA Wangi-Wangi, Wakatobi]", 2.0)

	_finish_to_class_2a()


func _on_skip_pressed() -> void:
	if _skipped:
		return
	_skipped = true
	_waiting_for_advance = false
	_waiting_for_choice = false
	_waiting_for_phone = false
	_scroll_active = false
	if sfx_player:
		sfx_player.stop()
	if bgs_player:
		bgs_player.stop()
	var current_name := str(StoryState.get_variable("player_name", ""))
	if current_name.strip_edges().is_empty():
		StoryState.set_variable("player_name", "Player")
	_finish_to_class_2a()


func _finish_to_class_2a() -> void:
	if not is_inside_tree() or SceneManager.is_transitioning:
		return
	StoryState.set_flag("INTRO_DREAM_DONE", true)
	StoryState.save_game(NEXT_SCENE, NEXT_SPAWN_POS)
	SceneManager.go_to_scene_position(NEXT_SCENE, NEXT_SPAWN_POS)
