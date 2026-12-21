class_name DevGameplayPanel
extends CanvasLayer

const GameplayHelper = preload("res://src/helpers/gameplay_helper.gd")

# ==============================================================================
# DevGameplayPanel — Collapsible In-Game Developer Testing & Helper Overlay [F1]
# ==============================================================================

var _toggle_btn: Button
var _panel: PanelContainer
var _status_label: Label
var _bypass_ingredients_check: CheckButton
var _is_expanded: bool = false

func _init() -> void:
	layer = 105

func _ready() -> void:
	_build_ui()
	_refresh_status()

func _process(_delta: float) -> void:
	if _is_expanded and _panel and _panel.visible:
		_refresh_status()

func toggle_panel() -> void:
	_is_expanded = not _is_expanded
	if _panel:
		_panel.visible = _is_expanded
	if _toggle_btn:
		_toggle_btn.text = "Tutup Dev [F1]" if _is_expanded else "Dev [F1]"
	if _is_expanded:
		_refresh_status()

func _build_ui() -> void:
	_toggle_btn = Button.new()
	_toggle_btn.text = "Dev [F1]"
	_toggle_btn.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_toggle_btn.offset_left = 12
	_toggle_btn.offset_top = 12
	_toggle_btn.offset_right = 112
	_toggle_btn.offset_bottom = 42
	_toggle_btn.pressed.connect(toggle_panel)
	add_child(_toggle_btn)

	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_panel.offset_left = 12
	_panel.offset_top = 48
	_panel.offset_right = 372
	_panel.offset_bottom = 590
	_panel.visible = false

	var sb = StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.09, 0.14, 0.94)
	sb.border_color = Color(0.28, 0.65, 0.85, 0.85)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)

	var scroll = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_panel.add_child(scroll)

	var vbox = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(vbox)

	var header = Label.new()
	header.text = "WAKATOBI DEV HELPER"
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_theme_color_override("font_color", Color(0.45, 0.9, 0.95))
	vbox.add_child(header)

	_status_label = Label.new()
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_label.add_theme_font_size_override("font_size", 12)
	vbox.add_child(_status_label)

	vbox.add_child(HSeparator.new())
	_add_section_label(vbox, "Mobility & Wind")
	var row_mob = HBoxContainer.new()
	vbox.add_child(row_mob)
	_add_btn(row_mob, "Foot", func(): GameplayHelper.set_vehicle("ON_FOOT"))
	_add_btn(row_mob, "Bike [M]", func(): GameplayHelper.set_vehicle("BICYCLE"))
	_add_btn(row_mob, "Kayak", func(): GameplayHelper.set_vehicle("KAYAK"))

	var row_wind = HBoxContainer.new()
	vbox.add_child(row_wind)
	_add_btn(row_wind, "Wind +45°", func():
		var p = GameplayHelper.get_player()
		if p and "wind_vector" in p:
			GameplayHelper.set_wind(p.wind_vector.rotated(PI / 4.0), p.wind_strength)
	)
	_add_btn(row_wind, "Wind Cycle", func():
		var p = GameplayHelper.get_player()
		if p and "wind_strength" in p:
			var next_s = fmod(p.wind_strength + 30.0, 150.0)
			GameplayHelper.set_wind(p.wind_vector, next_s)
	)

	vbox.add_child(HSeparator.new())
	_add_section_label(vbox, "Minigames")
	var row_fish = HBoxContainer.new()
	vbox.add_child(row_fish)
	_add_btn(row_fish, "Pre-Fishing", func():
		toggle_panel()
		GameplayHelper.start_pre_fishing()
	)
	_add_btn(row_fish, "Reel Kakaktua", func():
		toggle_panel()
		GameplayHelper.start_fishing(1.2, "ikan_kakaktua")
	)

	_bypass_ingredients_check = CheckButton.new()
	_bypass_ingredients_check.text = "Bypass Cooking Ingredients"
	_bypass_ingredients_check.button_pressed = true
	vbox.add_child(_bypass_ingredients_check)

	var row_cook = HBoxContainer.new()
	vbox.add_child(row_cook)
	_add_btn(row_cook, "Cook Kasuami", func():
		toggle_panel()
		var req = not _bypass_ingredients_check.button_pressed
		GameplayHelper.start_cooking("Kasuami", ["singkong"], req)
	)
	_add_btn(row_cook, "Cook Parende", func():
		toggle_panel()
		var req = not _bypass_ingredients_check.button_pressed
		GameplayHelper.start_cooking("Sup Parende", ["ikan_kakaktua", "bawang", "serai", "cabai"], req)
	)

	var row_dive = HBoxContainer.new()
	vbox.add_child(row_dive)
	_add_btn(row_dive, "Start Diving", func():
		toggle_panel()
		GameplayHelper.start_diving()
	)
	_add_btn(row_dive, "Finish Diving", func():
		GameplayHelper.finish_diving(true, 100, [])
	)

	vbox.add_child(HSeparator.new())
	_add_section_label(vbox, "Systems, Items & Almanac")
	var row_sys = HBoxContainer.new()
	vbox.add_child(row_sys)
	_add_btn(row_sys, "Almanac [J]", func():
		toggle_panel()
		GameplayHelper.toggle_almanac()
	)
	_add_btn(row_sys, "Realm Shift", func():
		var active = false
		if GameplayManager.quest_world_manager:
			active = not GameplayManager.quest_world_manager.is_realm_shifted
		GameplayHelper.realm_shift(active)
	)

	var row_items = HBoxContainer.new()
	vbox.add_child(row_items)
	_add_btn(row_items, "+Cooking Kit", func():
		for id in ["ikan_kakaktua", "bawang", "serai", "cabai", "singkong"]:
			GameplayHelper.give_item(id)
		GameplayHelper.notify("Kit bahan masak ditambahkan!")
	)
	_add_btn(row_items, "+15 Rep", func():
		GameplayHelper.add_reputation(15.0)
		GameplayHelper.notify("+15 Reputasi Pesisir")
	)
	_add_btn(row_items, "Clear Inv", func():
		Inventory.clear_all()
		GameplayHelper.notify("Inventory dikosongkan")
	)

	var row_reset = HBoxContainer.new()
	vbox.add_child(row_reset)
	_add_btn(row_reset, "Unlock All Almanac", func():
		for id in ["ikan_kakaktua", "dugong", "penyu_hijau", "hiu_martil", "tradisi_karia", "legenda_imbu", "tari_lariangi"]:
			GameplayHelper.unlock_almanac(id)
		GameplayHelper.notify("Semua entri Almanak dibuka!")
	)
	_add_btn(row_reset, "Reset All State", func():
		StoryState.reset()
		QuestData.reset_all()
		Inventory.clear_all()
		GameplayHelper.notify("StoryState, Quest & Inventory direset")
	)

	vbox.add_child(HSeparator.new())
	_add_section_label(vbox, "Quick Scene Jump")
	var scenes_grid = GridContainer.new()
	scenes_grid.columns = 2
	vbox.add_child(scenes_grid)
	var quick_scenes = {
		"Showcase": "res://src/testing_scene/unified_gameplay_showcase.tscn",
		"Wakatobi Town": "res://src/world/town/wakatobi.tscn",
		"Wa Ode House": "res://src/world/town/rumah waode/waodehouse.tscn",
		"School": "res://src/world/school/school_map.tscn",
		"Class 2A": "res://src/world/school/class_2A.tscn",
		"Bay": "res://src/world/Bay/Bay.tscn",
		"Quest Flow": "res://src/testing_scene/quest_flow_testing.tscn"
	}
	for label_txt in quick_scenes.keys():
		var path = quick_scenes[label_txt]
		_add_btn(scenes_grid, label_txt, func():
			toggle_panel()
			SceneManager.go_to_scene_raw(path)
		)

func _add_section_label(parent: Control, text: String) -> void:
	var lbl = Label.new()
	lbl.text = text
	lbl.add_theme_color_override("font_color", Color(0.95, 0.82, 0.45))
	lbl.add_theme_font_size_override("font_size", 13)
	parent.add_child(lbl)

func _add_btn(parent: Control, text: String, cb: Callable) -> Button:
	var btn = Button.new()
	btn.text = text
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.pressed.connect(cb)
	parent.add_child(btn)
	return btn

func _refresh_status() -> void:
	if not _status_label:
		return
	var scene_name = get_tree().current_scene.name if get_tree().current_scene else "-"
	var mode_name = "N/A"
	var p = GameplayHelper.get_player()
	if p and p.has_method("get_travel_state_name"):
		mode_name = p.get_travel_state_name()
	var rep = int(StoryState.get_variable("reputation_points", 65.0))
	var rep_lv = int(StoryState.get_variable("reputation_level", 2))
	var coins = int(StoryState.get_variable("coins", 0))
	var items = Inventory.get_all_item_ids()
	var quests = QuestData.get_active_quest_ids()
	_status_label.text = "Scene: %s | Mode: %s\nRep: Lv.%d (%d%%) | Coins: %d\nQuests: %s\nInv (%d): %s" % [
		scene_name, mode_name, rep_lv, rep, coins, str(quests), items.size(), str(items)
	]
