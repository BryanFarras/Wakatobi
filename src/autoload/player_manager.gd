extends Node

# ============================================================
# PlayerManager — Autoload singleton
# Daftarkan di: Project Settings → Autoload → Name: "PlayerManager"
# ============================================================

const PLAYER_SCENE_PATH := "res://src/entities/player/player.tscn"

var _player: CharacterBody2D = null
var pending_direction: Vector2 = Vector2.ZERO

func _ready() -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	if scene.is_in_group("no_player_spawn"):
		return
	# Pastikan Player tidak ada di scene awal (bisa dihapus dari main scene)
	if scene.has_node("Player"):
		push_warning("PlayerManager: Player ditemukan di scene awal! Pastikan Player dihapus dari scene dan hanya di-instance lewat PlayerManager.")
		_player = scene.get_node("Player") as CharacterBody2D
	
	if scene.has_node("SpawnPoint"):
		var spawn_point := scene.get_node("SpawnPoint") as Node2D
		spawn(scene, spawn_point.global_position)
	else:
		push_warning("PlayerManager: SpawnPoint tidak ditemukan di scene '%s'!" % scene.name)


func despawn_player() -> void:
	if is_instance_valid(_player):
		_player.queue_free()
	_player = null
# -------------------------------------------------------
# Public API
# -------------------------------------------------------

func spawn(parent: Node, position: Vector2) -> void:
	var target_parent = parent
	if parent == get_tree().current_scene:
		if parent.has_node("NPC_Objects"):
			target_parent = parent.get_node("NPC_Objects")
		elif parent.has_node("YSort"):
			target_parent = parent.get_node("YSort")
			
	if _player == null or not is_instance_valid(_player):
		_instantiate(target_parent, position)
	else:
		_reparent(_player, target_parent, position)
	
	if pending_direction != Vector2.ZERO:
		if _player.has_method("set_direction"):
			_player.set_direction(pending_direction)
		else:
			_player.last_direction = pending_direction
			if _player.has_method("_handle_animation"):
				_player._handle_animation()
		pending_direction = Vector2.ZERO

func get_player() -> CharacterBody2D:
	return _player

func get_position() -> Vector2:
	if is_instance_valid(_player):
		return _player.global_position
	return Vector2.ZERO

# -------------------------------------------------------
# Internal
# -------------------------------------------------------

func _instantiate(parent: Node, position: Vector2) -> void:
	var packed := load(PLAYER_SCENE_PATH) as PackedScene
	if packed == null:
		push_error("PlayerManager: PLAYER_SCENE_PATH tidak valid → '%s'" % PLAYER_SCENE_PATH)
		return

	_player = packed.instantiate() as CharacterBody2D
	parent.add_child(_player)
	_player.global_position = position

func _reparent(player: CharacterBody2D, new_parent: Node, position: Vector2) -> void:
	var old_parent := player.get_parent()
	if old_parent != null:
		old_parent.remove_child(player)

	new_parent.add_child(player)
	# global_position diset setelah add_child agar node sudah masuk scene tree
	player.global_position = position
