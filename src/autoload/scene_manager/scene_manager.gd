extends Node

# ============================================================
# SceneManager — Autoload singleton
# Daftarkan di: Project Settings → Autoload → Name: "SceneManager"
# ============================================================

@onready var animation_player: AnimationPlayer = %AnimationPlayer

var _scenes: Dictionary = {
	"main_menu":  "res://src/ui/main_menu/main_menu.tscn",
	"intro_cutscene": "res://src/world/intro/intro_cutscene.tscn",
	"world":      "res://src/world/world.tscn",
	"building_a": "res://src/world/interior.tscn",
	"wakatobi":   "res://src/world/town/wakatobi.tscn",
	"waodehouse": "res://src/world/town/rumah waode/waodehouse.tscn",
	"school_map": "res://src/world/school/school_map.tscn",
	"class_2A":   "res://src/world/school/class_2A.tscn",
	"bay":        "res://src/world/Bay/Bay.tscn",
	"teluk_sombu": "res://src/world/teluk_sombu/teluk_sombu.tscn",
	"pantai_wambuliga": "res://src/world/pantai_wambuliga/pantai_wambuliga.tscn",
	"hutan_molii": "res://src/world/hutan_molii/hutan_molii.tscn",
	"balai_sara": "res://src/world/balai_sara/balai_sara.tscn",
	"walillah_realm": "res://src/world/walillah_realm/walillah_realm.tscn",
	"world_map":  "res://src/world/Bay/world_map.tscn",
	"diving":     "res://src/minigames/diving/diving_game_level.tscn",
	"showcase":   "res://src/testing_scene/unified_gameplay_showcase.tscn",
}

var _target_door_id: String = ""
var _door_registry: Dictionary = {}

# Posisi spawn yang sudah di-resolve, menunggu scene baru siap
var _player_spawn_position: Vector2 = Vector2.INF

var is_transitioning: bool = false

# -------------------------------------------------------
# Public API
# -------------------------------------------------------

## Dipanggil oleh door.gd saat _ready()
func register_door(door_id: String, marker: Marker2D) -> void:
	if door_id.is_empty():
		return
	_door_registry[door_id] = marker
	_set_player_position()

## Mengembalikan path scene berdasarkan scene_key (untuk legacy support)
func get_scene_path(scene_key: String) -> String:
	if _scenes.has(scene_key):
		return _scenes[scene_key]
	return ""

## Dipanggil oleh Door saat player menyentuhnya. Menerima path lengkap scene (misal: "res://...")
func go_to_door(scene_path: String, door_id: String) -> void:
	if is_transitioning:
		return
	if scene_path.is_empty():
		push_error("SceneManager: target scene path kosong!")
		return

	is_transitioning = true
	_target_door_id = door_id
	_player_spawn_position = Vector2.INF
	_door_registry.clear()

	# call_deferred wajib: dipanggil dari physics callback
	call_deferred("_transition_to_scene", scene_path)

## Memindahkan player ke scene baru di koordinat tertentu (koordinat global)
func go_to_scene_position(scene_path: String, target_position: Vector2) -> void:
	if is_transitioning:
		return
	if scene_path.is_empty():
		push_error("SceneManager: target scene path kosong!")
		return

	is_transitioning = true
	_target_door_id = "" # Tidak menggunakan target pintu
	_player_spawn_position = target_position
	_door_registry.clear()

	# call_deferred wajib: dipanggil dari physics callback
	call_deferred("_transition_to_scene", scene_path)

## Berpindah scene tanpa memanggil _spawn_player() (untuk level dengan controller khusus seperti Diving)
func go_to_scene_raw(scene_path: String) -> void:
	if is_transitioning:
		return
	if scene_path.is_empty():
		push_error("SceneManager: target scene path kosong!")
		return

	is_transitioning = true
	_target_door_id = ""
	_player_spawn_position = Vector2.INF
	_door_registry.clear()

	call_deferred("_transition_to_scene", scene_path)

## Memainkan animasi fade dan mengembalikan sinyal untuk di-await oleh EventManager
func play_fade_animation(anim_name: String) -> Signal:
	animation_player.play(anim_name)
	return animation_player.animation_finished

# -----------------------------------------------
# Transition
# -----------------------------------------------
func _transition_to_scene(scene_path: String) -> void:
	animation_player.play("fade_out")
	await animation_player.animation_finished

	get_tree().change_scene_to_file(scene_path)
	await get_tree().process_frame

	# Jika spawn menggunakan koordinat kustom (bukan pintu)
	if _target_door_id.is_empty() and _player_spawn_position != Vector2.INF:
		_spawn_player()

	animation_player.play("fade_in")
	await animation_player.animation_finished
	is_transitioning = false

# -------------------------------------------------------
# Internal
# -------------------------------------------------------

func _set_player_position() -> void:
	if _target_door_id.is_empty():
		return
	if not _door_registry.has(_target_door_id):
		return

	# Capture posisi dari marker sekarang — marker masih valid di scene baru
	var marker := _door_registry[_target_door_id] as Marker2D
	_target_door_id = ""
	_player_spawn_position = marker.global_position

	# Defer spawn ke frame berikutnya:
	# - scene tree sudah tidak "blocked"
	# - current_scene sudah menunjuk scene baru
	call_deferred("_spawn_player")

func _spawn_player() -> void:
	if _player_spawn_position == Vector2.INF:
		return

	var scene_root := get_tree().current_scene
	PlayerManager.spawn(scene_root, _player_spawn_position)

	_player_spawn_position = Vector2.INF
