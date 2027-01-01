@tool
extends EditorScenePostImport

const TERRAIN_ALBEDO_PATH := "res://3D/textures/Wakatobi_Terrain_Albedo.png"

const FLOOR_MESH_NAMES := [
	"Wakatobi_Terrain",
	"Stone_Pier_Network",
	"West_Timber_Dock_System",
	"Stairs_West_Cliff",
	"Stairs_East_Cliff",
	"Stairs_NE_Beach",
	"Stairs_SE_Lower_Beach",
]

const BUILDING_MESH_NAMES := [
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
]

# Fallback sRGB colors matching Blender procedural materials in case .blend is saved with procedural nodes
const MATERIAL_FALLBACK_COLORS := {
	"Mat_Boat_Hull": Color(0.7611, 0.6139, 0.4553, 1.0),
	"Mat_Boat_Trim": Color(0.6012, 0.4789, 0.3575, 1.0),
	"Mat_Foliage_Bright": Color(0.5517, 0.7797, 0.4845, 1.0),
	"Mat_Foliage_Dark": Color(0.3811, 0.6262, 0.4030, 1.0),
	"Mat_Foliage_Mid": Color(0.4614, 0.7152, 0.4492, 1.0),
	"Mat_Palm_Bark": Color(0.6836, 0.6180, 0.5271, 1.0),
	"Mat_Palm_Frond": Color(0.4789, 0.7516, 0.4430, 1.0),
	"Mat_Rock_Grey": Color(0.7220, 0.7354, 0.7516, 1.0),
	"Mat_Roof_Blue": Color(0.3959, 0.6180, 0.7611, 1.0),
	"Mat_Roof_Maroon": Color(0.7354, 0.4366, 0.4614, 1.0),
	"Mat_Roof_Pink": Color(0.9547, 0.7354, 0.7516, 1.0),
	"Mat_Roof_Tan": Color(0.8650, 0.7419, 0.5564, 1.0),
	"Mat_Stone_Curb": Color(0.7287, 0.7419, 0.7580, 1.0),
	"Mat_Stone_Pier": Color(0.7858, 0.7977, 0.8124, 1.0),
	"Mat_Timber_Dock": Color(0.6576, 0.5321, 0.4302, 1.0),
	"Mat_Timber_Stilt": Color(0.5657, 0.4553, 0.3575, 1.0),
	"Mat_Wall_Concrete": Color(0.8756, 0.8860, 0.8962, 1.0),
	"Mat_Wall_Cream": Color(0.9570, 0.9309, 0.8677, 1.0),
	"Mat_Wall_White": Color(0.9640, 0.9593, 0.9453, 1.0),
	"Mat_Wood_Dark": Color(0.5010, 0.3959, 0.3133, 1.0),
	"Mat_Wood_Warm": Color(0.8095, 0.6800, 0.5220, 1.0),
}


func _post_import(scene: Node) -> Object:
	if scene:
		_process_node(scene, scene)
	return scene


func _process_node(node: Node, root_owner: Node) -> void:
	if node is DirectionalLight3D:
		var dl := node as DirectionalLight3D
		if dl.name == "Sun_Main" and dl.light_energy > 1.25:
			dl.light_energy = 1.05

	elif node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh:
			if mi.name == "Wakatobi_Terrain" and mi.mesh is ArrayMesh:
				_ensure_terrain_uv_and_texture(mi)
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.mesh.surface_get_material(s)
				if mat is StandardMaterial3D:
					var sm := mat as StandardMaterial3D
					var mname := sm.resource_name
					if mname == "Mat_Terrain_Unified":
						if sm.albedo_texture == null and ResourceLoader.exists(TERRAIN_ALBEDO_PATH):
							sm.albedo_texture = load(TERRAIN_ALBEDO_PATH) as Texture2D
						sm.vertex_color_use_as_albedo = false
						sm.roughness = 0.95
						sm.metallic_specular = 0.15
					elif MATERIAL_FALLBACK_COLORS.has(mname) and sm.albedo_texture == null:
						if sm.albedo_color.is_equal_approx(Color.WHITE):
							sm.albedo_color = MATERIAL_FALLBACK_COLORS[mname]

			# Bake floor/ground and building wall trimesh StaticBody3D directly into the imported .blend scene
			var mesh_node_name := String(mi.name)
			if (FLOOR_MESH_NAMES.has(mesh_node_name) or BUILDING_MESH_NAMES.has(mesh_node_name)) and not _has_static_body_child(mi):
				mi.create_trimesh_collision()
				for child in mi.get_children():
					if child is StaticBody3D:
						_set_owner_recursive(child, root_owner)

	for child in node.get_children():
		if not (child is StaticBody3D):
			_process_node(child, root_owner)


func _has_static_body_child(node: Node) -> bool:
	for child in node.get_children():
		if child is StaticBody3D:
			return true
	return false


func _set_owner_recursive(node: Node, root_owner: Node) -> void:
	node.owner = root_owner
	for child in node.get_children():
		_set_owner_recursive(child, root_owner)


func _ensure_terrain_uv_and_texture(mi: MeshInstance3D) -> void:
	var arr_mesh := mi.mesh as ArrayMesh
	if arr_mesh.get_surface_count() == 0:
		return
	var arrays := arr_mesh.surface_get_arrays(0)
	var uvs = arrays[Mesh.ARRAY_TEX_UV]
	if uvs != null and uvs.size() > 0:
		return

	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if verts.is_empty():
		return

	var min_x := INF
	var max_x := -INF
	var min_z := INF
	var max_z := -INF
	for v in verts:
		min_x = minf(min_x, v.x)
		max_x = maxf(max_x, v.x)
		min_z = minf(min_z, v.z)
		max_z = maxf(max_z, v.z)

	var span_x := maxf(max_x - min_x, 0.0001)
	var span_z := maxf(max_z - min_z, 0.0001)
	var generated_uvs := PackedVector2Array()
	generated_uvs.resize(verts.size())
	for i in range(verts.size()):
		var v := verts[i]
		generated_uvs[i] = Vector2(
			0.002 + 0.996 * ((v.x - min_x) / span_x),
			0.002 + 0.996 * ((v.z - min_z) / span_z)
		)

	arrays[Mesh.ARRAY_TEX_UV] = generated_uvs
	var mat := arr_mesh.surface_get_material(0)
	var new_mesh := ArrayMesh.new()
	new_mesh.resource_name = arr_mesh.resource_name
	new_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if mat:
		new_mesh.surface_set_material(0, mat)
	mi.mesh = new_mesh
