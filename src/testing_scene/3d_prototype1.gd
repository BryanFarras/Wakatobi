extends Node3D

const WATER_BOUNDARY_NODE_NAME := "WaterBoundaryCollider"

## Optional path to the imported .blend town node (if empty, automatically scans the whole scene).
@export var town_root_path: NodePath = ^"Wakatobi_Bay_Town_Test"
## Reference to the 3D prototype player controller.
@export var player_path: NodePath = ^"ProtoController"

@export_group("Collision Setup")
## Toggle true to generate trimesh collision on every non-water mesh (including trees & small props).
@export var collide_all_meshes: bool = false
## Generate trimesh wall/structure collision on all buildings and fences.
@export var collide_buildings: bool = true
## Generate invisible barrier walls along pier/dock edges and shorelines so the player cannot fall into water.
@export var enable_water_boundary_collision: bool = true
## Elevation threshold (in meters) at or below which terrain/seabed counts as water (Ocean_Water is at y = 0.0).
@export_range(-0.5, 1.0, 0.02) var water_level_y: float = 0.20
## Height (in meters) of the invisible water barrier wall above the adjacent walkable edge.
@export_range(1.0, 6.0, 0.25) var water_barrier_height: float = 2.8

## Mesh names inside the .blend scene treated as walkable floors / ground (never fade).
@export var floor_mesh_names: PackedStringArray = PackedStringArray([
	"Wakatobi_Terrain",
	"Stone_Pier_Network",
	"West_Timber_Dock_System",
	"Stairs_West_Cliff",
	"Stairs_East_Cliff",
	"Stairs_NE_Beach",
	"Stairs_SE_Lower_Beach",
])

## Building and wall/fence mesh names that receive solid wall collision.
@export var building_mesh_names: PackedStringArray = PackedStringArray([
	"Beach_Cottage_Double",
	"Beach_House_Tan",
	"NW_Road_Timber_Fence",
	"Stilt_East_Grand_Blue",
	"Stilt_East_Longhouse",
	"Stilt_Market",
	"Stilt_NMidE_Back_Rose",
	"Stilt_NMidW_Back_Tan",
	"Stilt_NW_Back_Blue",
	"Stilt_SMidE_Front_Wood",
	"Stilt_SMidW_Front_Blue",
	"Stilt_SW_Front_Tan",
	"Stilt_Waterfront_Restaurant",
	"Upper_Blue_TownHall",
	"Upper_NW_Utility",
	"Upper_Pink_Villa",
	"Upper_Timber_Cabin",
])

@export_group("View Occluder Fading")
## Automatically lower opacity of walls, buildings, roofs, and trees blocking the player's view.
@export var fade_occluding_objects: bool = true
## Target opacity (0.0 = invisible, 1.0 = solid) for objects blocking the camera's view of the player.
@export_range(0.05, 0.9, 0.05) var occluder_opacity: float = 0.25
## How quickly obstructing objects fade out and back in.
@export_range(1.0, 30.0, 0.5) var occluder_fade_speed: float = 12.0
## Screen-space halo radius (in meters) around the player checked for view obstructions.
@export_range(0.1, 2.0, 0.05) var view_corridor_radius: float = 0.65

@export_group("Lighting")
## Enable directional shadows on Sun_Main from the imported .blend scene.
@export var enable_sun_shadows: bool = true

var _spawn_position: Vector3 = Vector3(7.5, 1.25, -16.5)
var _player: CharacterBody3D = null
var _camera: Camera3D = null

# Cached candidate occluders: Array of Dictionaries { mi, world_aabb, inv_xform, is_building, dependents }
var _occluder_entries: Array[Dictionary] = []
# Shared Mesh -> TriangleMesh BVH cache
var _triangle_mesh_cache: Dictionary = {}
# Currently fading MeshInstance3D -> { alpha: float, mats: Array[StandardMaterial3D], base_alphas: Array[float], orig_overrides: Array[Material] }
var _active_fades: Dictionary = {}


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
	if enable_water_boundary_collision:
		_setup_water_boundary_collision(town_root)
	_configure_blend_nodes(town_root)
	_register_occluder_meshes(town_root)

	if _player:
		_spawn_position = _player.global_position
		_camera = _player.get_node_or_null("Head/Camera3D") as Camera3D
		if _camera:
			_camera.make_current()


func _process(delta: float) -> void:
	_update_occluder_fading(delta)


func _physics_process(_delta: float) -> void:
	# Respawn safety net if player walks off the outer edge of the 120x120 terrain
	if is_instance_valid(_player) and _player.global_position.y < -15.0:
		_player.velocity = Vector3.ZERO
		_player.global_position = _spawn_position


func _is_building_mesh_name(node_name: String) -> bool:
	if node_name.ends_with("_Sign_Text") or node_name.contains("Sign_Text"):
		return false
	if building_mesh_names.has(node_name):
		return true
	for prefix in ["Stilt_", "Upper_", "Beach_House", "Beach_Cottage"]:
		if node_name.begins_with(prefix):
			return true
	for keyword in ["Fence", "Wall", "Building", "House", "Villa", "Cabin", "TownHall", "Market", "Restaurant"]:
		if node_name.contains(keyword):
			return true
	return false


func _setup_scene_collisions(root_node: Node) -> void:
	var floor_created := 0
	var floor_existing := 0
	var building_created := 0
	var building_existing := 0
	var other_created := 0

	var meshes: Array[MeshInstance3D] = []
	_collect_mesh_instances(root_node, meshes)

	for mi in meshes:
		if mi.mesh == null:
			continue
		var node_name := String(mi.name)
		if node_name == "Ocean_Water":
			continue

		var is_floor := floor_mesh_names.has(node_name)
		var is_bldg := collide_buildings and _is_building_mesh_name(node_name)

		if not is_floor and not is_bldg and not collide_all_meshes:
			continue

		if _has_static_body_child(mi):
			if is_floor:
				floor_existing += 1
			elif is_bldg:
				building_existing += 1
			continue

		mi.create_trimesh_collision()
		if is_floor:
			floor_created += 1
		elif is_bldg:
			building_created += 1
		else:
			other_created += 1

	print(
		"[3dPrototype1] Colliders active — Floors: %d (%d baked, %d runtime) | Buildings/Walls: %d (%d baked, %d runtime)%s"
		% [
			floor_existing + floor_created,
			floor_existing,
			floor_created,
			building_existing + building_created,
			building_existing,
			building_created,
			(" | Extra: %d" % other_created) if other_created > 0 else "",
		]
	)


func _setup_water_boundary_collision(root_node: Node) -> void:
	if root_node.find_child(WATER_BOUNDARY_NODE_NAME, true, false) != null or has_node(WATER_BOUNDARY_NODE_NAME):
		print("[3dPrototype1] Pre-baked WaterBoundaryCollider already present.")
		return

	var t0 := Time.get_ticks_msec()
	const MIN_C := -60.0
	const MAX_C := 60.0
	const CELL := 0.30
	const N := 401 # (-60.0 .. +60.0) at 0.30m spacing

	var total_pts := N * N
	var walkable := PackedByteArray()
	walkable.resize(total_pts)
	walkable.fill(0)

	var heights := PackedFloat32Array()
	heights.resize(total_pts)
	heights.fill(-10.0)

	var root_inv := global_transform.affine_inverse()
	var meshes: Array[MeshInstance3D] = []
	_collect_mesh_instances(root_node, meshes)

	for mi in meshes:
		if mi.mesh == null:
			continue
		var node_name := String(mi.name)
		var is_floor := floor_mesh_names.has(node_name)
		var is_stilt_deck := node_name.begins_with("Stilt_") and not node_name.contains("Sign")
		if not is_floor and not is_stilt_deck:
			continue

		var is_terrain := (node_name == "Wakatobi_Terrain")
		# Small padding on structural piers/docks so 5-8cm decorative plank cracks never miss grid nodes
		var pad := 0.0 if is_terrain else 0.14
		var to_local_root := root_inv * mi.global_transform
		var faces := mi.mesh.get_faces()
		var v_count := faces.size()
		var idx := 0

		while idx + 2 < v_count:
			var a := to_local_root * faces[idx]
			var b := to_local_root * faces[idx + 1]
			var c := to_local_root * faces[idx + 2]
			idx += 3

			var max_y := maxf(a.y, maxf(b.y, c.y))
			if max_y <= water_level_y:
				continue
			# On stilt buildings, only include walkable porch/deck triangles (exclude roofs above y = 2.4m)
			if is_stilt_deck and max_y > 2.4:
				continue

			var ab := b - a
			var ac := c - a
			var nx := ab.y * ac.z - ab.z * ac.y
			var ny := ab.z * ac.x - ab.x * ac.z
			var nz := ab.x * ac.y - ab.y * ac.x
			var len_sq := nx * nx + ny * ny + nz * nz
			if len_sq <= 1e-10 or (ny * ny) < 0.20 * len_sq:
				continue

			var min_x := minf(a.x, minf(b.x, c.x)) - pad
			var max_x := maxf(a.x, maxf(b.x, c.x)) + pad
			var min_z := minf(a.z, minf(b.z, c.z)) - pad
			var max_z := maxf(a.z, maxf(b.z, c.z)) + pad

			var ix0 := clampi(ceili((min_x - MIN_C) / CELL), 0, N - 1)
			var ix1 := clampi(floori((max_x - MIN_C) / CELL), 0, N - 1)
			var iz0 := clampi(ceili((min_z - MIN_C) / CELL), 0, N - 1)
			var iz1 := clampi(floori((max_z - MIN_C) / CELL), 0, N - 1)
			if ix0 > ix1 or iz0 > iz1:
				continue

			# 2D barycentric precomputation in XZ plane
			var v0x := c.x - a.x
			var v0z := c.z - a.z
			var v1x := b.x - a.x
			var v1z := b.z - a.z
			var dot00 := v0x * v0x + v0z * v0z
			var dot01 := v0x * v1x + v0z * v1z
			var dot11 := v1x * v1x + v1z * v1z
			var denom := dot00 * dot11 - dot01 * dot01
			if absf(denom) <= 1e-9:
				continue
			var inv_denom := 1.0 / denom
			# Barycentric tolerance matching `pad`
			var bary_tol := 0.001 if is_terrain else 0.18

			for iz in range(iz0, iz1 + 1):
				var pz := MIN_C + float(iz) * CELL
				var v2z := pz - a.z
				var row_off := iz * N
				for ix in range(ix0, ix1 + 1):
					var px := MIN_C + float(ix) * CELL
					var v2x := px - a.x
					var dot02 := v0x * v2x + v0z * v2z
					var dot12 := v1x * v2x + v1z * v2z
					var u := (dot11 * dot02 - dot01 * dot12) * inv_denom
					var v := (dot00 * dot12 - dot01 * dot02) * inv_denom
					if u >= -bary_tol and v >= -bary_tol and (u + v) <= (1.0 + bary_tol):
						var uc := clampf(u, 0.0, 1.0)
						var vc := clampf(v, 0.0, 1.0)
						if uc + vc > 1.0:
							var s := 1.0 / (uc + vc)
							uc *= s
							vc *= s
						var py := a.y + vc * (b.y - a.y) + uc * (c.y - a.y)
						if py > water_level_y:
							var g_idx := row_off + ix
							walkable[g_idx] = 1
							if py > heights[g_idx]:
								heights[g_idx] = py

	# 1-cell separable morphological closing (Dilate -> Erode) seals any remaining micro-seams
	# while preserving exact outer pier, dock, cliff, and shoreline positions.
	var dilated_h := PackedByteArray()
	dilated_h.resize(total_pts)
	dilated_h.fill(0)
	var dilated_heights := heights.duplicate()

	for iz in range(N):
		var ro := iz * N
		for ix in range(N):
			var gi := ro + ix
			if walkable[gi] == 1:
				var hy := heights[gi]
				dilated_h[gi] = 1
				if ix > 0:
					dilated_h[gi - 1] = 1
					if hy > dilated_heights[gi - 1]:
						dilated_heights[gi - 1] = hy
				if ix + 1 < N:
					dilated_h[gi + 1] = 1
					if hy > dilated_heights[gi + 1]:
						dilated_heights[gi + 1] = hy

	var dilated := PackedByteArray()
	dilated.resize(total_pts)
	dilated.fill(0)
	var closed_heights := dilated_heights.duplicate()

	for iz in range(N):
		var ro := iz * N
		for ix in range(N):
			var gi := ro + ix
			if dilated_h[gi] == 1:
				var hy := dilated_heights[gi]
				dilated[gi] = 1
				if iz > 0:
					dilated[gi - N] = 1
					if hy > closed_heights[gi - N]:
						closed_heights[gi - N] = hy
				if iz + 1 < N:
					dilated[gi + N] = 1
					if hy > closed_heights[gi + N]:
						closed_heights[gi + N] = hy

	var eroded_h := dilated.duplicate()
	for iz in range(N):
		var ro := iz * N
		for ix in range(1, N - 1):
			var gi := ro + ix
			if dilated[gi] == 1 and (dilated[gi - 1] == 0 or dilated[gi + 1] == 0):
				eroded_h[gi] = 0

	var closed := eroded_h.duplicate()
	for iz in range(1, N - 1):
		var ro := iz * N
		for ix in range(N):
			var gi := ro + ix
			if eroded_h[gi] == 1 and (eroded_h[gi - N] == 0 or eroded_h[gi + N] == 0):
				closed[gi] = 0

	# Marching Squares contour extraction between walkable (1) and water (0)
	var wall_faces := PackedVector3Array()
	var half_cell := CELL * 0.5

	for iz in range(N - 1):
		var ro := iz * N
		var ro_next := (iz + 1) * N
		var z0 := MIN_C + float(iz) * CELL
		var z1 := z0 + CELL
		var zm := z0 + half_cell

		for ix in range(N - 1):
			var b_tl := closed[ro + ix]
			var b_tr := closed[ro + ix + 1]
			var b_br := closed[ro_next + ix + 1]
			var b_bl := closed[ro_next + ix]

			var mask := int(b_tl) | (int(b_tr) << 1) | (int(b_br) << 2) | (int(b_bl) << 3)
			if mask == 0 or mask == 15:
				continue

			var x0 := MIN_C + float(ix) * CELL
			var x1 := x0 + CELL
			var xm := x0 + half_cell

			var p_top := Vector2(xm, z0)
			var p_right := Vector2(x1, zm)
			var p_bottom := Vector2(xm, z1)
			var p_left := Vector2(x0, zm)

			var local_y := water_level_y
			if b_tl == 1:
				local_y = maxf(local_y, closed_heights[ro + ix])
			if b_tr == 1:
				local_y = maxf(local_y, closed_heights[ro + ix + 1])
			if b_br == 1:
				local_y = maxf(local_y, closed_heights[ro_next + ix + 1])
			if b_bl == 1:
				local_y = maxf(local_y, closed_heights[ro_next + ix])

			var y_bot := -0.5
			var y_top := local_y + water_barrier_height

			match mask:
				1, 14:
					_append_wall_quad(wall_faces, p_left, p_top, y_bot, y_top)
				2, 13:
					_append_wall_quad(wall_faces, p_top, p_right, y_bot, y_top)
				3, 12:
					_append_wall_quad(wall_faces, p_left, p_right, y_bot, y_top)
				4, 11:
					_append_wall_quad(wall_faces, p_right, p_bottom, y_bot, y_top)
				5:
					_append_wall_quad(wall_faces, p_top, p_right, y_bot, y_top)
					_append_wall_quad(wall_faces, p_left, p_bottom, y_bot, y_top)
				6, 9:
					_append_wall_quad(wall_faces, p_top, p_bottom, y_bot, y_top)
				7, 8:
					_append_wall_quad(wall_faces, p_left, p_bottom, y_bot, y_top)
				10:
					_append_wall_quad(wall_faces, p_left, p_top, y_bot, y_top)
					_append_wall_quad(wall_faces, p_right, p_bottom, y_bot, y_top)

	if wall_faces.is_empty():
		return

	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(wall_faces)

	var body := StaticBody3D.new()
	body.name = WATER_BOUNDARY_NODE_NAME
	var col := CollisionShape3D.new()
	col.name = "WaterBoundaryShape"
	col.shape = shape
	body.add_child(col)
	add_child(body)

	@warning_ignore("integer_division")
	var quad_count := wall_faces.size() / 6
	print("[3dPrototype1] Generated WaterBoundaryCollider: %d smooth shoreline/pier segments in %d ms" % [quad_count, Time.get_ticks_msec() - t0])


func _append_wall_quad(out_faces: PackedVector3Array, p0: Vector2, p1: Vector2, y_bot: float, y_top: float) -> void:
	var v00 := Vector3(p0.x, y_bot, p0.y)
	var v10 := Vector3(p1.x, y_bot, p1.y)
	var v11 := Vector3(p1.x, y_top, p1.y)
	var v01 := Vector3(p0.x, y_top, p0.y)
	out_faces.append(v00)
	out_faces.append(v10)
	out_faces.append(v11)
	out_faces.append(v00)
	out_faces.append(v11)
	out_faces.append(v01)


func _register_occluder_meshes(root_node: Node) -> void:
	_occluder_entries.clear()
	var meshes: Array[MeshInstance3D] = []
	_collect_mesh_instances(root_node, meshes)

	var small_attachments: Array[Dictionary] = []

	for mi in meshes:
		if mi.mesh == null:
			continue
		var node_name := String(mi.name)
		# Never fade ground, water, piers, docks, or stairs
		if node_name == "Ocean_Water" or floor_mesh_names.has(node_name):
			continue
		if node_name.begins_with("Main_Overview"):
			continue

		var world_aabb := mi.global_transform * mi.get_aabb()
		var is_building := (
			world_aabb.size.x > 4.0
			and world_aabb.size.z > 4.0
			and not node_name.begins_with("Forest_Tree")
			and not node_name.begins_with("Palm_Tree")
		)
		var entry := {
			"mi": mi,
			"world_aabb": world_aabb,
			"inv_xform": mi.global_transform.affine_inverse(),
			"is_building": is_building,
			"dependents": [] as Array[MeshInstance3D],
		}
		_occluder_entries.append(entry)

		if node_name.contains("Sign") or (world_aabb.size.x * world_aabb.size.y * world_aabb.size.z) < 2.0:
			small_attachments.append(entry)

	# Link small wall signs/attachments (e.g. Stilt_Market_Sign_Text) so they fade together with their building
	for parent_entry in _occluder_entries:
		if not parent_entry["is_building"]:
			continue
		var expanded_building: AABB = (parent_entry["world_aabb"] as AABB).grow(0.4)
		var deps: Array[MeshInstance3D] = parent_entry["dependents"]
		for att in small_attachments:
			if att["mi"] == parent_entry["mi"]:
				continue
			var att_center: Vector3 = (att["world_aabb"] as AABB).get_center()
			if expanded_building.has_point(att_center):
				deps.append(att["mi"] as MeshInstance3D)


func _update_occluder_fading(delta: float) -> void:
	var occluded_now: Dictionary = {}

	if fade_occluding_objects and is_instance_valid(_player):
		var cam := _camera if is_instance_valid(_camera) else get_viewport().get_camera_3d()
		if is_instance_valid(cam):
			var cam_pos := cam.global_position
			var cam_forward := -cam.global_basis.z.normalized()
			var cam_right := cam.global_basis.x.normalized()
			var cam_up := cam.global_basis.y.normalized()

			var player_feet_y := _player.global_position.y
			var player_center := _player.global_position + Vector3(0.0, 0.95, 0.0)
			# Stop sightline slightly in front of player center so walls behind the player never fade
			var anchor := player_center - cam_forward * 0.15
			var r := view_corridor_radius

			var targets: Array[Vector3] = [
				anchor,
				anchor + Vector3(0.0, 0.70, 0.0),
				anchor - Vector3(0.0, 0.60, 0.0),
				anchor + cam_right * r,
				anchor - cam_right * r,
				anchor + cam_up * r,
				anchor - cam_up * (r * 0.8),
			]

			for entry in _occluder_entries:
				var mi := entry["mi"] as MeshInstance3D
				if not is_instance_valid(mi) or not mi.visible:
					continue

				var world_aabb: AABB = entry["world_aabb"]
				# Ignore low ground props below waist height
				if world_aabb.end.y < player_feet_y + 0.85:
					continue

				var blocks_view := false
				if entry["is_building"] and world_aabb.has_point(player_center):
					blocks_view = true
				else:
					var aabb_hit := false
					for pt in targets:
						if world_aabb.intersects_segment(cam_pos, pt):
							aabb_hit = true
							break

					if aabb_hit:
						var tri_mesh := _get_or_create_triangle_mesh(mi.mesh)
						if tri_mesh:
							var inv_xform: Transform3D = entry["inv_xform"]
							var local_from := inv_xform * cam_pos
							for pt in targets:
								if not tri_mesh.intersect_segment(local_from, inv_xform * pt).is_empty():
									blocks_view = true
									break
						else:
							blocks_view = true

				if blocks_view:
					occluded_now[mi] = true
					var deps: Array[MeshInstance3D] = entry["dependents"]
					for dep_mi in deps:
						if is_instance_valid(dep_mi):
							occluded_now[dep_mi] = true

	# Register newly occluded meshes
	for mi in occluded_now.keys():
		if not _active_fades.has(mi):
			_begin_mesh_fade(mi as MeshInstance3D)

	if _active_fades.is_empty():
		return

	var fade_weight := 1.0 - exp(-occluder_fade_speed * delta)
	var finished_meshes: Array[MeshInstance3D] = []

	for mi in _active_fades.keys():
		var mesh_inst := mi as MeshInstance3D
		if not is_instance_valid(mesh_inst):
			finished_meshes.append(mesh_inst)
			continue

		var state: Dictionary = _active_fades[mesh_inst]
		var is_occluded := occluded_now.has(mesh_inst)
		var target_alpha := occluder_opacity if is_occluded else 1.0
		var next_alpha := lerpf(float(state["alpha"]), target_alpha, fade_weight)
		state["alpha"] = next_alpha

		var mats: Array[StandardMaterial3D] = state["mats"]
		var base_alphas: Array[float] = state["base_alphas"]
		for s in range(mats.size()):
			var mat := mats[s]
			if mat:
				var col := mat.albedo_color
				col.a = base_alphas[s] * next_alpha
				mat.albedo_color = col

		if not is_occluded and next_alpha >= 0.99:
			_restore_mesh_materials(mesh_inst, state)
			finished_meshes.append(mesh_inst)

	for done_mi in finished_meshes:
		_active_fades.erase(done_mi)


func _get_or_create_triangle_mesh(mesh: Mesh) -> TriangleMesh:
	if mesh == null:
		return null
	if _triangle_mesh_cache.has(mesh):
		return _triangle_mesh_cache[mesh] as TriangleMesh
	var tri_mesh := mesh.generate_triangle_mesh()
	_triangle_mesh_cache[mesh] = tri_mesh
	return tri_mesh


func _begin_mesh_fade(mi: MeshInstance3D) -> void:
	if mi.mesh == null:
		return
	var surf_count := mi.mesh.get_surface_count()
	var mats: Array[StandardMaterial3D] = []
	var base_alphas: Array[float] = []
	var orig_overrides: Array[Material] = []

	for s in range(surf_count):
		var orig_override := mi.get_surface_override_material(s)
		orig_overrides.append(orig_override)

		var src_mat: Material = orig_override if orig_override != null else mi.mesh.surface_get_material(s)
		var dup: StandardMaterial3D
		if src_mat is StandardMaterial3D:
			dup = (src_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
		else:
			dup = StandardMaterial3D.new()

		base_alphas.append(dup.albedo_color.a)
		dup.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		dup.cull_mode = BaseMaterial3D.CULL_BACK
		mats.append(dup)
		mi.set_surface_override_material(s, dup)

	_active_fades[mi] = {
		"alpha": 1.0,
		"mats": mats,
		"base_alphas": base_alphas,
		"orig_overrides": orig_overrides,
	}


func _restore_mesh_materials(mi: MeshInstance3D, state: Dictionary) -> void:
	if not is_instance_valid(mi) or mi.mesh == null:
		return
	var orig_overrides: Array[Material] = state["orig_overrides"]
	var surf_count := mini(mi.mesh.get_surface_count(), orig_overrides.size())
	for s in range(surf_count):
		mi.set_surface_override_material(s, orig_overrides[s])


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
