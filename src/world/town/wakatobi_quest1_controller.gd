extends Node2D

const NPC_SCENE := preload("res://src/entities/npcs/base_npc/base_npc.tscn")

const TEX_WARGA_IBU := preload("res://assets/textures/characters/$npc_warga_ibu.png")
const TEX_WARGA_BAPAK := preload("res://assets/textures/characters/$npc_warga_bapak.png")
const TEX_ANJING := preload("res://assets/textures/characters/$npc_anjing_desa.png")
const TEX_MAS_MOTOR := preload("res://assets/textures/characters/$npc_mas_motor.png")
const TEX_ANAK_KARIA := preload("res://assets/textures/characters/$npc_anak_karia.png")
const TEX_ANAK_GANGSING := preload("res://assets/textures/characters/$npc_anak_gangsing.png")
const TEX_KAKEK_ASING := preload("res://assets/textures/characters/$npc_kakek_asing.png")
const TEX_WA_ODE := preload("res://assets/textures/characters/$npc_wa_ode.png")
const TEX_KETUA := preload("res://assets/textures/characters/$npc_ketua_lingkungan.png")

const FESTIVAL_FLAGS := [
	"FESTIVAL_TALK_A",
	"FESTIVAL_TALK_B",
	"FESTIVAL_TALK_C",
	"FESTIVAL_TALK_D",
	"FESTIVAL_TALK_E",
	"FESTIVAL_TALK_F",
]

var _kakek_node: Node = null
var _q2_waode_node: Node = null
var _q2_ketua_node: Node = null
var _tandu_node: Node2D = null
var _festival_banners_node: Node2D = null
var _finale_rewarded: bool = false
var _q2_finale_rewarded: bool = false


func _ready() -> void:
	_tandu_node = get_node_or_null("TanduKansodaa")
	_festival_banners_node = get_node_or_null("FestivalBanners")

	_spawn_festival_npcs()
	_refresh_festival_visibility()

	if StoryState and StoryState.has_signal("state_changed"):
		if not StoryState.state_changed.is_connected(_on_story_state_changed):
			StoryState.state_changed.connect(_on_story_state_changed)


func _make_text(speaker: String, msg: String, left_p: int = 0, right_p: int = 0) -> CommandShowText:
	var cmd := CommandShowText.new()
	cmd.character_name = speaker
	cmd.text = msg
	cmd.left_portrait = left_p
	cmd.left_is_visible = (left_p != 0)
	cmd.right_portrait = right_p
	cmd.right_is_visible = (right_p != 0)
	return cmd


func _make_switch(flag_name: String, val: bool = true) -> CommandSetSwitch:
	var cmd := CommandSetSwitch.new()
	cmd.switch_name = flag_name
	cmd.value = val
	return cmd


func _spawn_npc(
	npc_name: String,
	pos: Vector2,
	tex: Texture2D,
	dir: String,
	cmds: Array[EventCommand],
	static_npc: bool = true
) -> Node:
	var parent: Node = get_node_or_null("NPC_Objects")
	if parent == null:
		parent = self
	if parent.has_node(npc_name):
		return parent.get_node(npc_name)

	var npc := NPC_SCENE.instantiate()
	npc.name = npc_name
	npc.position = pos
	npc.spritesheet = tex
	npc.default_direction = dir
	npc.is_static = static_npc

	var col := npc.get_node_or_null("collision") as CollisionShape2D
	if col and col.shape == null:
		var cshape := CircleShape2D.new()
		cshape.radius = 12.0
		col.shape = cshape

	var ev := npc.get_node_or_null("EventInteractable") as EventInteractable
	if ev:
		ev.entity_name = npc_name
		ev.event_sequence = cmds

	parent.add_child(npc)

	var anim := npc.get_node_or_null("animation") as AnimatedSprite2D
	if anim:
		anim.visible = true
		anim.scale = Vector2.ONE
		anim.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	var lbl := npc.get_node_or_null("Label") as Label
	if lbl:
		lbl.text = "TAP" if (TouchInputManager and TouchInputManager.is_touch_enabled()) else "E"

	return npc


func _spawn_festival_npcs() -> void:
	# A. Ibu Warga — Kalambe & Karia'a ceremony explanation (PDF pp. 38-39)
	_spawn_npc(
		"Festival_IbuWarga",
		Vector2(500, 415),
		TEX_WARGA_IBU,
		"bawah",
		[
			_make_text("Ibu Warga", "Meriah sekali ya, Nak?", 1, 0),
			_make_text("{player_name}", "Iya, Bu. Setiap tahunnya seperti ini, ya?", 1, 0),
			_make_text("Ibu Warga", "Iya! Umumnya para kalambe — anak-anak perempuan yang dirayakan di pesta Karia'a — digotong oleh para warga menggunakan tandu bambu Kansoda'a!", 1, 0),
			_make_text("{player_name}", "Oh, begitu ya. Terima kasih ceritanya, Bu!", 1, 0),
			_make_switch("FESTIVAL_TALK_A", true),
		]
	)

	# B. Anjing Desa — Friendly barking village dog (PDF p. 39)
	_spawn_npc(
		"Festival_AnjingDesa",
		Vector2(620, 435),
		TEX_ANJING,
		"kanan",
		[
			_make_text("Anjing Desa", "Guk! Guk!", 1, 0),
			_make_text("{player_name}", "Kamu lucu sekali! Hati-hati di keramaian ya, aku pergi dulu!", 1, 0),
			_make_switch("FESTIVAL_TALK_B", true),
		],
		false
	)

	# C. Mas Motor Mogok — Next to stalled motorbike (PDF p. 39)
	_spawn_npc(
		"Festival_MasMotor",
		Vector2(735, 435),
		TEX_MAS_MOTOR,
		"bawah",
		[
			_make_text("Mas Pengendara", "Kakak bisa bantu hidupin motor saya yang mogok ini?", 1, 0),
			_make_text("{player_name}", "Waduh... saya belum mengerti mesin, lebih baik dibawa ke bengkel saja, Mas.", 1, 0),
			_make_text("Mas Pengendara", "Hahaha, saya kira Kakak mengerti. Selamat menikmati festivalnya ya!", 1, 0),
			_make_switch("FESTIVAL_TALK_C", true),
		]
	)

	# D. Bapak Warga — Explains 4-8 bearers carrying bamboo Kansoda'a (PDF p. 39)
	_spawn_npc(
		"Festival_BapakWarga",
		Vector2(920, 420),
		TEX_WARGA_BAPAK,
		"kiri",
		[
			_make_text("Pak Warga", "Kenapa lihatin tandu bambu itu, Nak?", 1, 0),
			_make_text("{player_name}", "Maaf, Pak. Saya penasaran, biasanya yang mengangkat arak-arakan bambu Kansoda'a itu berapa orang ya?", 1, 0),
			_make_text("Pak Warga", "Biasanya satu tandu bambu digotong ramai-ramai, sekitar empat sampai delapan orang tergantung ukuran dan beratnya. Warga kompak ikut membantu agar acara berjalan lancar!", 1, 0),
			_make_switch("FESTIVAL_TALK_D", true),
		]
	)

	# E. Anak Karia'a — Explains colorful tenun & crown attire (PDF pp. 39-40)
	_spawn_npc(
		"Festival_AnakKaria",
		Vector2(1045, 420),
		TEX_ANAK_KARIA,
		"bawah",
		[
			_make_text("Peserta Karia'a", "Kak, lihat bajuku bagus, kan? Aku pakai pakaian adat Tanda Pungo bersama mahkota bunga khas Wakatobi!", 1, 0),
			_make_text("{player_name}", "Wah, warna-warni sekali dengan kain tenun dan hiasannya! Keren sekali!", 1, 0),
			_make_text("Peserta Karia'a", "Ini momen penuh rasa syukur karena kami dirayakan menuju kedewasaan. Terima kasih sudah datang, Kak!", 1, 0),
			_make_switch("FESTIVAL_TALK_E", true),
		]
	)

	# F. Anak Gangsing — Spinning top challenge (PDF p. 40)
	_spawn_npc(
		"Festival_AnakGangsing",
		Vector2(1155, 440),
		TEX_ANAK_GANGSING,
		"kiri",
		[
			_make_text("Anak Gangsing", "Kakak mau main gangsing kayu gak?", 1, 0),
			_make_text("{player_name}", "Waaahh, aku ingin sekali, tetapi aku harus lanjut keliling festival dulu!", 1, 0),
			_make_text("Anak Gangsing", "Huh! Lain kali harus main sama aku ya!", 1, 0),
			_make_switch("FESTIVAL_TALK_F", true),
		]
	)

	# G. Kakek Asing — Final Quest 1 interaction -> Recommends Teluk Sombu (PDF p. 40)
	_kakek_node = _spawn_npc(
		"Festival_KakekAsing",
		Vector2(1275, 415),
		TEX_KAKEK_ASING,
		"kiri",
		_build_kakek_commands()
	)

	# Quest 2 Debrief NPCs (visible once QUEST_2_IMBU_SEEN == true)
	_q2_waode_node = _spawn_npc(
		"Quest2_WaOde",
		Vector2(1400, 425),
		TEX_WA_ODE,
		"kiri",
		_build_q2_waode_commands()
	)
	_q2_ketua_node = _spawn_npc(
		"Quest2_KetuaLingkungan",
		Vector2(1475, 425),
		TEX_KETUA,
		"bawah",
		_build_q2_ketua_commands()
	)


func _get_festival_talk_count() -> int:
	var count := 0
	for flag in FESTIVAL_FLAGS:
		if StoryState.get_flag(flag, false):
			count += 1
	return count


func _build_kakek_commands() -> Array[EventCommand]:
	var talks := _get_festival_talk_count()
	if StoryState.get_flag("QUEST_1_COMPLETED", false):
		return [
			_make_text("Kakek Asing", "Kalau kamu suka menjelajah dan mendengar kisah laut Wakatobi, jangan lupa kunjungi Teluk Sombu berikutnya, {player_name}.", 1, 7)
		]

	if talks < 3:
		return [
			_make_text("Kakek Asing", "Wah, nikmati dulu kemeriahan Festival Karia'a bersama warga di alun-alun kota (%d/3 warga disapa). Nanti kita mengobrol lagi, anak muda!" % talks, 1, 7)
		]

	var give_tenun := CommandInventory.new()
	give_tenun.action = CommandInventory.InventoryAction.ADD
	give_tenun.item_id = "kain_tenun_wakatobi"
	give_tenun.quantity = 1

	return [
		_make_text("{player_name}", "Maaf, Pak! Saya tidak sengaja menabrak Bapak di keramaian.", 1, 7),
		_make_text("Kakek Asing", "Tidak apa-apa. Hmm... kamu bukan anak sini, ya?", 1, 7),
		_make_text("{player_name}", "Baru pindah beberapa hari kemarin, Pak. Memangnya bisa ketahuan dari cara bicara?", 1, 7),
		_make_text("Kakek Asing", "Bagi orang yang lama tinggal di Wangi-Wangi, perbedaan kecil logatmu mudah dikenali.", 1, 7),
		_make_text("Kakek Asing", "Kamu tampak menyukai budaya dan kuliner daerah ini. Aku punya tempat yang cocok untuk dijelajahi — cobalah kunjungi Teluk Sombu!", 1, 7),
		_make_text("{player_name}", "Teluk Sombu? Memangnya ada apa di sana?", 1, 7),
		_make_text("Kakek Asing", "Di sana padang lamun menjaga nafas lautan... dan legenda lama Wakatobi mulai menampakkan diri. Terimalah Kain Tenun ini sebagai tanda persahabatan.", 1, 7),
		give_tenun,
		_make_switch("almanac_tradisi_karia_unlocked", true),
		_make_switch("QUEST_1_COMPLETED", true),
	]


func _build_q2_waode_commands() -> Array[EventCommand]:
	if StoryState.get_flag("QUEST_2_COMPLETED", false):
		return [
			_make_text("Wa Ode", "Untung saja dugong di Teluk Sombu selamat dan Imbu melindunginya. Ketua Lingkungan juga sudah menindaklanjuti laporan kita!", 1, 5)
		]
	return [
		_make_text("Wa Ode", "Kamu dari mana, {player_name}? Kok baru pulang dari pantai timur dengan wajah serius?", 1, 5),
		_make_text("{player_name}", "Aku habis dari Teluk Sombu... Aku melihat dugong di padang lamun, tapi ada pemburu ilegal yang mencoba menangkapnya.", 1, 5),
		_make_text("Wa Ode", "Dugong?! Astaga, itu berbahaya sekali. Mereka seharusnya menjaga laut, bukan memburunya!", 1, 5),
		_make_text("{player_name}", "Dan setelah itu... dari pusaran laut muncul sosok besar seperti gurita raksasa bersembilan kaki yang mengusir kapal mereka.", 1, 5),
		_make_text("Wa Ode", "Gurita raksasa dengan sembilan kaki?! Yang kamu lihat itu pasti Imbu — penjaga perairan dari legenda masyarakat Wangi-Wangi!", 1, 5),
		_make_text("Wa Ode", "Mari kita segera laporkan pemburu ilegal tadi kepada Pak Ketua Lingkungan tepat di sebelahku!", 1, 5),
		_make_switch("almanac_dugong_unlocked", true),
		_make_switch("almanac_padang_lamun_unlocked", true),
		_make_switch("almanac_legenda_imbu_unlocked", true),
		_make_switch("QUEST_2_WAODE_TOLD", true),
	]


func _build_q2_ketua_commands() -> Array[EventCommand]:
	if StoryState.get_flag("QUEST_2_COMPLETED", false):
		return [
			_make_text("Ketua Lingkungan", "Patroli warga kini rutin menjaga padang lamun Teluk Sombu. Terima kasih atas kepedulianmu terhadap laut Wakatobi!", 1, 4)
		]
	return [
		_make_text("{player_name}", "Permisi, Pak Ketua Lingkungan. Saya dan Wa Ode ingin melaporkan perahu pemburu ilegal yang mengincar dugong di Teluk Sombu!", 1, 4),
		_make_text("Ketua Lingkungan", "Terima kasih sudah berani melapor, {player_name}! Kami akan langsung mengerahkan pengawas laut ke Teluk Sombu agar dugong & padang lamun tetap terlindungi.", 1, 4),
		_make_text("Ketua Lingkungan", "Kisah kemunculan Imbu menjadi pengingat bagi kita semua untuk selalu menghormati batas laut Wakatobi.", 1, 4),
		_make_switch("QUEST_2_COMPLETED", true),
	]


func _refresh_festival_visibility() -> void:
	var feast_done := StoryState.get_flag("QUEST_1_FEAST_DONE", false)
	var talks := _get_festival_talk_count()
	StoryState.set_variable("quest1_festival_talk_count", talks)

	if _kakek_node:
		_kakek_node.visible = feast_done
		var ev := _kakek_node.get_node_or_null("EventInteractable") as EventInteractable
		if ev:
			ev.event_sequence = _build_kakek_commands()
			ev.set_active(feast_done)

	var imbu_seen := StoryState.get_flag("QUEST_2_IMBU_SEEN", false)
	if _q2_waode_node:
		_q2_waode_node.visible = imbu_seen
		var ev_w := _q2_waode_node.get_node_or_null("EventInteractable") as EventInteractable
		if ev_w:
			ev_w.event_sequence = _build_q2_waode_commands()
			ev_w.set_active(imbu_seen)
	if _q2_ketua_node:
		_q2_ketua_node.visible = imbu_seen
		var ev_k := _q2_ketua_node.get_node_or_null("EventInteractable") as EventInteractable
		if ev_k:
			ev_k.event_sequence = _build_q2_ketua_commands()
			ev_k.set_active(imbu_seen)

	if _tandu_node:
		_tandu_node.visible = feast_done
	if _festival_banners_node:
		_festival_banners_node.visible = StoryState.get_flag("QUEST_KARIA_ACCEPTED", false) or feast_done


func _on_story_state_changed(key: StringName, value: Variant) -> void:
	var ks := str(key)
	if ks.begins_with("FESTIVAL_TALK_"):
		var count := _get_festival_talk_count()
		StoryState.set_variable("quest1_festival_talk_count", count)
		_refresh_festival_visibility()
		if count == 3 and not StoryState.get_flag("QUEST_1_COMPLETED", false):
			GameplayManager.show_notification("3 warga disapa! Temui Kakek Asing di ujung timur alun-alun kota.", 3.5)
	elif ks == "QUEST_1_FEAST_DONE" or ks == "QUEST_2_IMBU_SEEN" or ks == "QUEST_2_WAODE_TOLD":
		_refresh_festival_visibility()
	elif ks == "QUEST_1_COMPLETED" and bool(value) and not _finale_rewarded:
		_finale_rewarded = true
		call_deferred("_finalize_quest_1")
	elif ks == "QUEST_2_COMPLETED" and bool(value) and not _q2_finale_rewarded:
		_q2_finale_rewarded = true
		call_deferred("_finalize_quest_2")


func _finalize_quest_2() -> void:
	GameplayManager.advance_quest2_stage(5)
	GameplayManager.add_reputation(25.0)
	GameplayManager.unlock_almanac("dugong")
	GameplayManager.unlock_almanac("padang_lamun")
	GameplayManager.unlock_almanac("legenda_imbu")
	GameplayManager.unlock_almanac("empat_sara")
	if QuestData and QuestData.get_quest_status("quest_2_dugong_imbu") == "not_started":
		QuestData.accept_quest_by_id("quest_2_dugong_imbu")
	QuestData.try_complete_quest("quest_2_dugong_imbu")
	var player := PlayerManager.get_player()
	var pos := player.global_position if (player and is_instance_valid(player)) else Vector2(1460, 460)
	StoryState.save_game("res://src/world/town/wakatobi.tscn", pos)
	GameplayManager.show_quest_complete_banner(
		"QUEST 2 SELESAI!",
		"Dugong terselamatkan dan Empat Sara terbuka di Jurnal! Cek slot ??? di Jurnal Budaya lalu temui Tetua Adat di Pantai Wambuliga (gerbang selatan kota) untuk Quest 3."
	)
	_refresh_festival_visibility()


func _finalize_quest_1() -> void:
	GameplayManager.advance_quest1_stage(7)
	QuestData.try_complete_quest("quest_1_kasuami_parende")
	var player := PlayerManager.get_player()
	var pos := player.global_position if (player and is_instance_valid(player)) else Vector2(1240, 415)
	StoryState.save_game("res://src/world/town/wakatobi.tscn", pos)
	GameplayManager.show_quest_complete_banner(
		"QUEST 1 SELESAI!",
		"Kasuami, Sup Parende & Festival Karia'a telah tuntas! Kain Tenun Wakatobi ditambahkan ke tasmu, dan kisah Teluk Sombu (Quest 2) menantimu."
	)
	_refresh_festival_visibility()
