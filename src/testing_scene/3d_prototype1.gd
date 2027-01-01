extends Node3D

## Optional path to the imported .blend town node (if empty, automatically scans the whole scene).
@export var town_root_path: NodePath = ^"Wakatobi_Bay_Town_Test"
## Reference to the 3D prototype player controller.
@export var player_path: NodePath = ^"ProtoController"

@export_group("Collision Setup")
## When false, only the ground, pier, dock, and stair floor meshes listed below get collision.
## Toggle true later to generate trimesh collision on all solid town meshes.
@export var collide_all_meshes: bool = false
## Mesh names inside the .blend scene treated as walkable floors / ground.
@export var floor_mesh_names: PackedStringArray = PackedStringArray([
	"Wakatobi_Terrain",
	"Stone_Pier_Network",
	"West_Timber_Dock_System",
	"Stairs_West_Cliff",
	"Stairs_East_Cliff",
	"Stairs_NE_Beach",
	"Stairs_SE_Lower_Beach",
])

@export_group("Lighting")
## Enable directional shadows on Sun_Main from the imported .blend scene.
@export var enable_sun_shadows: bool = true

var _spawn_position: Vector3 = Vector3(7.5, 1.25, -16.5)
var _player: CharacterBody3D = null


func _ready() -> void:
	_player = get_node_or_null(player_path) as CharacterBody3D
	if not _player:
		_player = find_child("ProtoController", true, false) as CharacterBody3D

	var town_root: Node = null
	if not town_root_path.is_empty():
		town_root = get_node_or_null(town_root_path)
	if town_root == null:
		town_root = get_node_or_null("Wakatobi_Bay_Town_Test")
	if town_root == null:
		town_root = self

	_setup_scene_collisions(town_root)
	_configure_blend_nodes(town_root)

	if _player:
		_spawn_position = _player.global_position
		var cam := _player.get_node_or_null("Head/Camera3D") as Camera3D
		if cam:
			cam.make_current()


func _physics_process(_delta: float) -> void:
	# Respawn safety net if player walks off the outer edge of the 120x120 terrain
	if is_instance_valid(_player) and _player.global_position.y < -15.0:
		_player.velocity = Vector3.ZERO
		_player.global_position = _spawn_position


func _setup_scene_collisions(root_node: Node) -> void:
	var created_count := 0
	var existing_count := 0
	var meshes: Array[MeshInstance3D] = []
	_collect_mesh_instances(root_node, meshes)

	for mi in meshes:
		if mi.mesh == null:
			continue
		var node_name := String(mi.name)
		if node_name == "Ocean_Water":
			continue
		if not collide_all_meshes and not floor_mesh_names.has(node_name):
			continue
		if _has_static_body_child(mi):
			existing_count += 1
			continue
		mi.create_trimesh_collision()
		created_count += 1

	print("[3dPrototype1] Floor/ground colliders active: %d pre-baked + %d runtime generated" % [existing_count, created_count])


func _collect_mesh_instances(node: Node, out_list: Array[MeshInstance3D]) -> void:
	if node == _player:
		return
	if node is MeshInstance3D:
		out_list.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_mesh_instances(child, out_list)


func _has_static_body_child(node: Node) -> bool:
	for child in node.get_children():
		if child is StaticBody3D:
			return true
	return false


func _configure_blend_nodes(root_node: Node) -> void:
	var overview_cam := root_node.find_child("Main_Overview_Camera", true, false) as Camera3D
	if overview_cam:
		overview_cam.current = false

	if enable_sun_shadows:
		var sun := root_node.find_child("Sun_Main", true, false) as DirectionalLight3D
		if sun:
			sun.light_energy = 0.75
			sun.shadow_enabled = true
			sun.directional_shadow_max_distance = 80.0
			sun.shadow_bias = 0.03

	var fill_sun := root_node.find_child("Sun_Sky_Fill", true, false) as DirectionalLight3D
	if fill_sun:
		fill_sun.light_energy = 0.15
