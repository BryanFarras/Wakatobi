extends Node2D

const TEX_DAPUR := preload("res://assets/textures/props/dapur_tungku.png")
const TEX_BASKET := preload("res://assets/textures/items/kaloli.png")
const TEX_KERANJANG := preload("res://assets/textures/props/keranjang_bumbu.png")
const TEX_FEAST := preload("res://assets/textures/props/meja_jamuan_karia.png")

var _meja_jamuan: Sprite2D = null
var _feast_running: bool = false


func _ready() -> void:
	if GameplayManager.get_quest1_stage() < 2:
		GameplayManager.advance_quest1_stage(2)

	_setup_kitchen_stations()
	_wire_family_npcs()

	if StoryState and StoryState.has_signal("state_changed"):
		if not StoryState.state_changed.is_connected(_on_story_state_changed):
			StoryState.state_changed.connect(_on_story_state_changed)

	if GameplayManager.cooking_completed.is_connected(_on_cooking_completed):
		GameplayManager.cooking_completed.disconnect(_on_cooking_completed)
	GameplayManager.cooking_completed.connect(_on_cooking_completed)


func _on_story_state_changed(key: StringName, _val: Variant) -> void:
	var ks := str(key)
	if ks.begins_with("quest1") or ks.begins_with("QUEST_"):
		call_deferred("_wire_family_npcs")


func _setup_kitchen_stations() -> void:
	var npc_root := get_node_or_null("NPC_Objects")
	var parent_node: Node = npc_root if npc_root else self

	# 1. Dapur Tungku (Masak Kasuami & Sup Parende) at top-right kitchen tiles
	if not parent_node.has_node("DapurTungku"):
		var stove_body := StaticBody2D.new()
		stove_body.name = "DapurTungku"
		stove_body.position = Vector2(672, 196)

		var sprite := Sprite2D.new()
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		sprite.texture = TEX_DAPUR
		sprite.scale = Vector2(0.75, 0.75)
		stove_body.add_child(sprite)

		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(56, 36)
		col.shape = rect
		stove_body.add_child(col)

		var interact := Interactable.new()
		interact.name = "Interactable"
		interact.collision_layer = 2
		interact.collision_mask = 1
		interact.interactable_name = "Dapur Tungku (Kasuami / Parende)"
		interact.interact = _on_interact_dapur

		var area_col := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 44.0
		area_col.shape = circle
		interact.add_child(area_col)

		stove_body.add_child(interact)
		parent_node.add_child(stove_body)

	# 2. Keranjang Bahan & Bumbu Dapur (singkong + bawang + serai + cabai + kunyit + asam_jawa)
	if not parent_node.has_node("KeranjangBumbu"):
		var basket_node := Node2D.new()
		basket_node.name = "KeranjangBumbu"
		basket_node.position = Vector2(746, 206)

		var b_sprite := Sprite2D.new()
		b_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		b_sprite.texture = TEX_KERANJANG
		basket_node.add_child(b_sprite)

		var interact := Interactable.new()
		interact.name = "Interactable"
		interact.collision_layer = 2
		interact.collision_mask = 1
		interact.interactable_name = "Ambil Singkong & Bumbu Parende"
		interact.interact = _on_interact_basket

		var area_col := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = 38.0
		area_col.shape = circle
		interact.add_child(area_col)

		basket_node.add_child(interact)
		parent_node.add_child(basket_node)

	# 3. Meja Jamuan Karia'a (hidden until Sup Parende is cooked / Feast starts)
	_meja_jamuan = parent_node.get_node_or_null("MejaJamuanKaria") as Sprite2D
	if _meja_jamuan == null:
		_meja_jamuan = Sprite2D.new()
		_meja_jamuan.name = "MejaJamuanKaria"
		_meja_jamuan.position = Vector2(716, 304)
		_meja_jamuan.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_meja_jamuan.texture = TEX_FEAST
		_meja_jamuan.scale = Vector2(0.85, 0.85)
		parent_node.add_child(_meja_jamuan)
	_meja_jamuan.visible = StoryState.get_flag("QUEST_1_FEAST_DONE", false) or (
		StoryState.get_flag("QUEST_1_KASUAMI_DONE", false) and StoryState.get_flag("QUEST_1_PARENDE_DONE", false)
	)


func _wire_family_npcs() -> void:
	# Upgrade Wa Ode's post-cutscene EventPage1/EventPage2 to run dynamic stage guidance
	var wa_ode := get_node_or_null("NPC_Objects/Wa Ode")
	if wa_ode:
		for page_name in ["EventPage1", "EventPage2"]:
			var page := wa_ode.get_node_or_null(page_name)
			if page and page is EventInteractable:
				page.event_sequence = _build_waode_stage_commands()

	var ibu := get_node_or_null("NPC_Objects/Ibu Wa Ode")
	if ibu:
		var ev_ibu := ibu.get_node_or_null("EventInteractable")
		if ev_ibu:
			ev_ibu.event_sequence = _build_ibu_stage_commands()


func _make_text_cmd(speaker: String, msg: String, left_p: int, right_p: int) -> CommandShowText:
	var cmd := CommandShowText.new()
	cmd.character_name = speaker
	cmd.text = msg
	cmd.left_portrait = left_p
	cmd.left_is_visible = (left_p != 0)
	cmd.right_portrait = right_p
	cmd.right_is_visible = (right_p != 0)
	return cmd


func _build_waode_stage_commands() -> Array[EventCommand]:
	var arr: Array[EventCommand] = []
	var stage := GameplayManager.get_quest1_stage()
	if not StoryState.get_flag("QUEST_KARIA_ACCEPTED", false):
		arr.append(_make_text_cmd("Wa Ode", "Kamu mau membantu kami mencari 3 Ikan Kakaktua di Pelabuhan untuk Festival Karia'a, {player_name}?", 1, 5))
		var sw1 := CommandSetSwitch.new()
		sw1.switch_name = "QUEST_KARIA_ACCEPTED"
		sw1.value = true
		arr.append(sw1)
		var sw2 := CommandSetSwitch.new()
		sw2.switch_name = "almanac_tradisi_karia_unlocked"
		sw2.value = true
		arr.append(sw2)
		arr.append(_make_text_cmd("Wa Ode", "Terima kasih! Kamu bisa keluar rumah ke Kota Wangi-Wangi lalu ikuti arah barat daya menuju Pelabuhan!", 1, 5))
	elif stage <= 3:
		arr.append(_make_text_cmd("Wa Ode", "Ayo ke Pelabuhan di barat daya kota dan pancing 3 ekor Ikan Kakaktua dulu ya, {player_name}!", 1, 5))
	elif stage == 4:
		arr.append(_make_text_cmd("Wa Ode", "Ikan Kakaktua sudah lengkap! Ambil singkong & bumbu di Keranjang Bumbu dapur, lalu cetak Kasuami di Dapur Tungku!", 1, 5))
	elif stage == 5:
		arr.append(_make_text_cmd("Wa Ode", "Kasuaminya wangi sekali! Sekarang masak Sup Parende di Dapur Tungku ya!", 1, 5))
	else:
		arr.append(_make_text_cmd("Wa Ode", "Festival Karia'a sudah ramai di luar rumah! Ayo keluar ke Kota Wangi-Wangi, {player_name}!", 1, 5))
	return arr


func _build_ibu_stage_commands() -> Array[EventCommand]:
	var arr: Array[EventCommand] = []
	var stage := GameplayManager.get_quest1_stage()
	if stage < 4:
		arr.append(_make_text_cmd("Ibu Nurhayati", "Untuk acara sakral Karia'a, Sup Parende terbaik harus memakai 3 Ikan Kakaktua segar dari Pelabuhan, Nak.", 1, 6))
	elif stage == 4:
		arr.append(_make_text_cmd("Ibu Nurhayati", "Singkong parut harus diperas air racunnya dulu dengan batu (Kapeo), dihancurkan (Hanga-Hanga), lalu dicetak kerucut ke Kaloli!", 1, 6))
	elif stage == 5:
		arr.append(_make_text_cmd("Ibu Nurhayati", "Bumbu Parende tradisional tidak ditumis minyak, langsung direbus agar kuah kuning segarnya meresap. Pakai Dapur Tungku ya!", 1, 6))
	else:
		arr.append(_make_text_cmd("Ibu Nurhayati", "Jamuan Kasuami dan Sup Parende sudah dinikmati keluarga. Selamat menikmati Festival Karia'a di luar!", 1, 6))
	return arr


func _ensure_kitchen_ingredients() -> void:
	for item_id in ["singkong", "bawang", "serai", "cabai", "kunyit", "asam_jawa"]:
		if not GameplayManager.has_item(item_id, 1):
			GameplayManager.give_item(item_id, 1)


func _on_interact_basket() -> void:
	_ensure_kitchen_ingredients()
	GameplayManager.show_notification("Mengambil Singkong & Bumbu Parende (Bawang, Serai, Cabai, Kunyit, Asam Jawa)!", 3.0)


func _on_interact_dapur() -> void:
	if EventManager.is_processing_event or GameplayManager.is_minigame_active:
		return

	if not StoryState.get_flag("QUEST_KARIA_ACCEPTED", false):
		StoryState.set_flag("QUEST_KARIA_ACCEPTED", true)
		StoryState.set_flag("almanac_tradisi_karia_unlocked", true)
		QuestData.accept_quest_by_id("quest_1_kasuami_parende")

	var fish_cnt := maxi(
		int(StoryState.get_variable("quest1_kakaktua_count", 0)),
		GameplayManager.count_inventory_item("ikan_kakaktua")
	)
	var stage := GameplayManager.get_quest1_stage()
	if stage < 3:
		GameplayManager.advance_quest1_stage(3)
		stage = 3

	if stage == 3 and fish_cnt < 3:
		var cmds: Array[EventCommand] = [
			_make_text_cmd("Ibu Nurhayati", "Kita masih butuh 3 ekor Ikan Kakaktua segar untuk Sup Parende (baru terkumpul %d/3). Pergilah ke Pelabuhan dulu, Nak!" % fish_cnt, 1, 6)
		]
		EventManager.run_event_sequence(cmds, self)
		return

	if stage == 3 and fish_cnt >= 3:
		GameplayManager.advance_quest1_stage(4)
		stage = 4

	_ensure_kitchen_ingredients()

	if stage == 4 and not StoryState.get_flag("QUEST_1_KASUAMI_DONE", false):
		var pre_kasuami: Array[EventCommand] = [
			_make_text_cmd("Ibu Nurhayati", "Singkong parut harus ditindih batu besar (Kapeo), digemburkan (Hanga-Hanga), lalu dicetak kerucut di Kaloli. Ayo kita mulai!", 1, 6)
		]
		await EventManager.run_event_sequence(pre_kasuami, self)
		GameplayManager.start_cooking("Kasuami", ["singkong"], true)
		return

	if stage == 5 or (StoryState.get_flag("QUEST_1_KASUAMI_DONE", false) and not StoryState.get_flag("QUEST_1_PARENDE_DONE", false)):
		GameplayManager.advance_quest1_stage(5)
		if not GameplayManager.has_item("ikan_kakaktua", 1):
			GameplayManager.give_item("ikan_kakaktua", 1)
		var pre_parende: Array[EventCommand] = [
			_make_text_cmd("Wa Ode", "Sekarang mari kita masak Sup Parende! Potong Ikan Kakaktua, racik serai-bawang-cabai, dan jaga api tungku dengan semprong!", 1, 5)
		]
		await EventManager.run_event_sequence(pre_parende, self)
		GameplayManager.start_cooking("Sup Parende", ["ikan_kakaktua", "bawang", "serai", "cabai"], true)
		return

	if not StoryState.get_flag("QUEST_1_FEAST_DONE", false):
		_run_family_feast_cutscene()
	else:
		GameplayManager.show_notification("Kasuami & Sup Parende sudah selesai! Ayo keluar rumah untuk Festival Karia'a.")


func _on_cooking_completed(success: bool, dish_name: String) -> void:
	if not success or not is_inside_tree():
		return
	var lower := dish_name.to_lower()
	if lower.contains("kasuami"):
		call_deferred("_wire_family_npcs")
	elif lower.contains("parende") and not StoryState.get_flag("QUEST_1_FEAST_DONE", false):
		call_deferred("_run_family_feast_cutscene")


func _run_family_feast_cutscene() -> void:
	if _feast_running or StoryState.get_flag("QUEST_1_FEAST_DONE", false):
		return
	_feast_running = true

	if _meja_jamuan:
		_meja_jamuan.visible = true

	while EventManager.is_processing_event:
		await get_tree().process_frame

	var feast_cmds: Array[EventCommand] = [
		_make_text_cmd("Ibu Nurhayati", "Tanganmu terampil sekali! Kasuami kerucut hangat dan Sup Parende Ikan Kakaktua sudah tersaji di meja.", 1, 6),
		_make_text_cmd("{player_name}", "Rasanya unik dan segar sekali! Kuah Parende berpadu pas dengan Kasuami singkong. Aku baru pertama kali makan hidangan seperti ini!", 1, 5),
		_make_text_cmd("Wa Ode", "Makanya jangan meremehkan masakan kampung dulu, {player_name}. Di Wangi-Wangi banyak makanan enak!", 1, 5),
		_make_text_cmd("Ibu Nurhayati", "Sekarang keluarga sudah siap! Ayo keluar ke Kota Wangi-Wangi — arak-arakan Festival Karia'a segera dimulai!", 1, 6),
	]
	var sw_feast := CommandSetSwitch.new()
	sw_feast.switch_name = "QUEST_1_FEAST_DONE"
	sw_feast.value = true
	feast_cmds.append(sw_feast)

	await EventManager.run_event_sequence(feast_cmds, self)
	GameplayManager.advance_quest1_stage(6)
	GameplayManager.unlock_almanac("tradisi_karia")
	StoryState.save_game("res://src/world/town/rumah waode/waodehouse.tscn", Vector2(479, 640))
	_wire_family_npcs()
	GameplayManager.show_notification("Jamuan selesai! Keluar ke Kota Wangi-Wangi untuk Festival Karia'a.", 3.5)
	_feast_running = false
