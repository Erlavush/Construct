class_name ConstructBlockWorldRenderer
extends Node3D

const ModelLoaderScript = preload("res://scripts/rendering/minecraft_model_loader.gd")

const FACE_DIRECTIONS := [
	Vector3i(0, 1, 0),
	Vector3i(0, -1, 0),
	Vector3i(0, 0, -1),
	Vector3i(1, 0, 0),
	Vector3i(0, 0, 1),
	Vector3i(-1, 0, 0),
]

const FACE_NAME_TO_DIRECTION := {
	"up": Vector3i(0, 1, 0),
	"down": Vector3i(0, -1, 0),
	"north": Vector3i(0, 0, -1),
	"east": Vector3i(1, 0, 0),
	"south": Vector3i(0, 0, 1),
	"west": Vector3i(-1, 0, 0),
}

var _materials: Dictionary = {}
var _model_loader: RefCounted = ModelLoaderScript.new()
var _chunk_mesh_instances: Dictionary = {}
var _block_mesh_instances: Dictionary = {}

# Per-block-id caches (models don't change at runtime)
var _model_cache: Dictionary = {}
var _block_mesh_cache: Dictionary = {}
var _definition_cache: Dictionary = {}
var _is_full_cube_cache: Dictionary = {}


func render_world(world) -> void:
	_ensure_base_materials()
	_populate_caches(world)

	for chunk_pos in _chunk_mesh_instances.keys():
		_remove_chunk_mesh_instance(chunk_pos)

	var active_blocks: Dictionary = {}
	for chunk_pos in world._chunks.keys():
		var chunk = world._chunks[chunk_pos]
		var chunk_offset_x: int = chunk.chunk_pos.x * world.CHUNK_SIZE
		var chunk_offset_z: int = chunk.chunk_pos.y * world.CHUNK_SIZE
		for local_pos in chunk._blocks.keys():
			var world_pos := Vector3i(
				chunk_offset_x + local_pos.x,
				local_pos.y,
				chunk_offset_z + local_pos.z
			)
			active_blocks[world_pos] = true
			_render_block_at_position(world, world_pos)

	for world_pos in _block_mesh_instances.keys():
		if not active_blocks.has(world_pos):
			_remove_block_mesh_instance(world_pos)





func render_dirty_positions(world, dirty_positions: Array) -> void:
	if dirty_positions.is_empty():
		return

	_ensure_base_materials()
	_populate_caches(world)

	for raw_pos in dirty_positions:
		if raw_pos is Vector3i:
			_render_block_at_position(world, raw_pos)


func render_dirty_chunks(world, dirty_chunks: Array) -> void:
	if dirty_chunks.is_empty():
		return

	_ensure_base_materials()
	_populate_caches(world)

	for raw_chunk_pos in dirty_chunks:
		if raw_chunk_pos is Vector2i:
			_render_chunk(world, raw_chunk_pos)


func clear_caches() -> void:
	for chunk_pos in _chunk_mesh_instances.keys():
		_remove_chunk_mesh_instance(chunk_pos)
	for world_pos in _block_mesh_instances.keys():
		_remove_block_mesh_instance(world_pos)
	_materials.clear()
	_model_cache.clear()
	_block_mesh_cache.clear()
	_definition_cache.clear()
	_is_full_cube_cache.clear()
	_model_loader = null


func _render_block_at_position(world, world_pos: Vector3i) -> void:
	var state = world.get_block(world_pos)
	if state == null:
		_remove_block_mesh_instance(world_pos)
		return

	var definition = _definition_cache.get(state.block_id)
	if definition == null:
		_remove_block_mesh_instance(world_pos)
		return

	if definition.is_full_cube and _is_fully_occluded(world, world_pos):
		_remove_block_mesh_instance(world_pos)
		return

	var mesh: ArrayMesh = _get_cached_block_mesh(definition, state)
	if mesh == null:
		_remove_block_mesh_instance(world_pos)
		return

	var mesh_instance := _get_block_mesh_instance(world_pos)
	mesh_instance.position = Vector3(world_pos)
	mesh_instance.mesh = mesh


func _get_block_mesh_instance(world_pos: Vector3i) -> MeshInstance3D:
	if _block_mesh_instances.has(world_pos):
		return _block_mesh_instances[world_pos]

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "Block_%d_%d_%d" % [world_pos.x, world_pos.y, world_pos.z]
	add_child(mesh_instance)
	_block_mesh_instances[world_pos] = mesh_instance
	return mesh_instance


func _remove_block_mesh_instance(world_pos: Vector3i) -> void:
	var mesh_instance = _block_mesh_instances.get(world_pos)
	if mesh_instance != null:
		mesh_instance.queue_free()
	_block_mesh_instances.erase(world_pos)


func _get_cached_block_mesh(definition, state) -> ArrayMesh:
	var cache_key := _get_block_mesh_cache_key(state)
	if _block_mesh_cache.has(cache_key):
		return _block_mesh_cache[cache_key]

	var mesh := _build_block_mesh(definition, state)
	_block_mesh_cache[cache_key] = mesh
	return mesh


func _get_block_mesh_cache_key(state) -> String:
	if state.properties.is_empty():
		return state.block_id
	return state.block_id + "|" + str(state.properties)


func _build_block_mesh(definition, state) -> ArrayMesh:
	var builders := {}
	var model: Dictionary = _get_cached_model(state.block_id, state)
	if model.is_empty():
		_add_fallback_cube_unculled(builders, definition)
	else:
		_add_model_unculled(builders, model)

	var mesh := ArrayMesh.new()
	for material_key in builders.keys():
		_commit_surface(mesh, builders[material_key], _materials[material_key])
	return mesh


func _add_fallback_cube_unculled(builders: Dictionary, definition) -> void:
	for direction in FACE_DIRECTIONS:
		var material_key := _get_material_key(definition, direction)
		if not builders.has(material_key):
			builders[material_key] = _create_surface_builder()
		_add_face(builders[material_key], Vector3i.ZERO, direction)


func _add_model_unculled(builders: Dictionary, model: Dictionary) -> void:
	var elements: Array = model.get("elements", [])
	for element in elements:
		if not (element is Dictionary):
			continue
		var faces: Dictionary = element.get("faces", {})
		for face_name in faces.keys():
			var direction: Vector3i = FACE_NAME_TO_DIRECTION.get(str(face_name), Vector3i.ZERO)
			if direction == Vector3i.ZERO:
				continue

			var face: Dictionary = faces[face_name]
			var material_key: String = _get_model_material_key(model, str(face.get("texture", "")))
			if not builders.has(material_key):
				builders[material_key] = _create_surface_builder()
			_add_model_face(builders[material_key], Vector3i.ZERO, element, str(face_name), direction, face, model)


func _render_chunk(world, chunk_pos: Vector2i) -> void:
	var chunk = world.get_chunk(chunk_pos)
	if chunk == null or chunk._blocks.is_empty():
		_remove_chunk_mesh_instance(chunk_pos)
		return

	var builders := {}
	var chunk_offset_x: int = chunk.chunk_pos.x * world.CHUNK_SIZE
	var chunk_offset_z: int = chunk.chunk_pos.y * world.CHUNK_SIZE
	for local_pos in chunk._blocks.keys():
		var state = chunk._blocks[local_pos]
		if state == null:
			continue

		var block_id: String = state.block_id
		var definition = _definition_cache.get(block_id)
		if definition == null:
			continue

		var world_pos := Vector3i(
			chunk_offset_x + local_pos.x,
			local_pos.y,
			chunk_offset_z + local_pos.z
		)

		# Early-out: skip blocks completely surrounded by full cubes
		if definition.is_full_cube and _is_fully_occluded(world, world_pos):
			continue

		var model: Dictionary = _get_cached_model(block_id, state)
		if model.is_empty():
			_add_fallback_cube(world, builders, definition, world_pos)
		else:
			_add_model(world, builders, model, world_pos)

	var mesh := ArrayMesh.new()
	for material_key in builders.keys():
		_commit_surface(mesh, builders[material_key], _materials[material_key])

	var mesh_instance := _get_chunk_mesh_instance(chunk_pos)
	mesh_instance.mesh = mesh


func _get_chunk_mesh_instance(chunk_pos: Vector2i) -> MeshInstance3D:
	if _chunk_mesh_instances.has(chunk_pos):
		return _chunk_mesh_instances[chunk_pos]

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "ChunkMesh_%d_%d" % [chunk_pos.x, chunk_pos.y]
	add_child(mesh_instance)
	_chunk_mesh_instances[chunk_pos] = mesh_instance
	return mesh_instance


func _remove_chunk_mesh_instance(chunk_pos: Vector2i) -> void:
	var mesh_instance = _chunk_mesh_instances.get(chunk_pos)
	if mesh_instance != null:
		mesh_instance.queue_free()
	_chunk_mesh_instances.erase(chunk_pos)


func _populate_caches(world) -> void:
	for block_id in world.block_registry.get_registered_ids():
		if not _definition_cache.has(block_id):
			var def = world.block_registry.get_block(block_id)
			_definition_cache[block_id] = def
			_is_full_cube_cache[block_id] = def.is_full_cube


func _get_cached_model(block_id: String, state) -> Dictionary:
	# Cache key includes block_id + properties for stateful blocks
	var cache_key: String
	if state.properties.is_empty():
		cache_key = block_id
	else:
		cache_key = block_id + "|" + str(state.properties)

	if _model_cache.has(cache_key):
		return _model_cache[cache_key]

	var model: Dictionary = _model_loader.get_block_model(block_id, state)
	_model_cache[cache_key] = model
	return model


func _is_fully_occluded(world, world_pos: Vector3i) -> bool:
	for dir in FACE_DIRECTIONS:
		var neighbor_state = world.get_block(world_pos + dir)
		if neighbor_state == null:
			return false
		var is_full: bool = _is_full_cube_cache.get(neighbor_state.block_id, false)
		if not is_full:
			return false
	return true


func _ensure_base_materials() -> void:
	if not _materials.has("missing"):
		_materials["missing"] = _make_material(Color(0.95, 0.10, 0.95))


func _make_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.9
	return material


func _make_texture_material(texture_path: String) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()

	if ResourceLoader.exists(texture_path, "Texture2D"):
		var imported_texture := ResourceLoader.load(texture_path, "Texture2D", ResourceLoader.CACHE_MODE_REUSE)
		if imported_texture is Texture2D:
			material.albedo_texture = imported_texture
	else:
		var image := Image.new()
		var bytes := FileAccess.get_file_as_bytes(texture_path)
		var error := image.load_png_from_buffer(bytes)
		if error == OK:
			material.albedo_texture = ImageTexture.create_from_image(image)
		else:
			push_error("Failed to load block texture: %s" % texture_path)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.roughness = 0.9
	return material


func _get_material_key(definition, direction: Vector3i) -> String:
	var texture_path: String = str(definition.get_texture_for_face(direction))
	if texture_path.is_empty():
		return "missing"

	return _ensure_material(texture_path)


func _get_model_material_key(model: Dictionary, texture_ref: String) -> String:
	var texture_path: String = _model_loader.resolve_texture(model, texture_ref)
	if texture_path.is_empty():
		return "missing"
	return _ensure_material(texture_path)


func _ensure_material(texture_path: String) -> String:
	if not _materials.has(texture_path):
		_materials[texture_path] = _make_texture_material(texture_path)

	return texture_path


func _create_surface_builder() -> Dictionary:
	return {
		"vertices": PackedVector3Array(),
		"normals": PackedVector3Array(),
		"uvs": PackedVector2Array(),
		"indices": PackedInt32Array(),
	}


func _is_face_visible(world, world_pos: Vector3i, direction: Vector3i) -> bool:
	var neighbor_state = world.get_block(world_pos + direction)
	if neighbor_state == null:
		return true

	# Only cull faces when the neighbor is a full opaque cube (not partial blocks like shafts)
	return not _is_full_cube_cache.get(neighbor_state.block_id, false)


func _add_fallback_cube(world, builders: Dictionary, definition, world_pos: Vector3i) -> void:
	for direction in FACE_DIRECTIONS:
		if _is_face_visible(world, world_pos, direction):
			var material_key := _get_material_key(definition, direction)
			if not builders.has(material_key):
				builders[material_key] = _create_surface_builder()
			_add_face(builders[material_key], world_pos, direction)


func _add_model(world, builders: Dictionary, model: Dictionary, world_pos: Vector3i) -> void:
	var elements: Array = model.get("elements", [])
	for element in elements:
		if not (element is Dictionary):
			continue
		var faces: Dictionary = element.get("faces", {})
		for face_name in faces.keys():
			var direction: Vector3i = FACE_NAME_TO_DIRECTION.get(str(face_name), Vector3i.ZERO)
			if direction == Vector3i.ZERO:
				continue
			if not _should_render_model_face(world, world_pos, element, direction):
				continue

			var face: Dictionary = faces[face_name]
			var material_key: String = _get_model_material_key(model, str(face.get("texture", "")))
			if not builders.has(material_key):
				builders[material_key] = _create_surface_builder()
			_add_model_face(builders[material_key], world_pos, element, str(face_name), direction, face, model)


func _should_render_model_face(world, world_pos: Vector3i, element: Dictionary, direction: Vector3i) -> bool:
	if not _is_face_on_block_boundary(element, direction):
		return true
	return _is_face_visible(world, world_pos, direction)


func _is_face_on_block_boundary(element: Dictionary, direction: Vector3i) -> bool:
	var from_point: Vector3 = element.get("from", Vector3.ZERO)
	var to_point: Vector3 = element.get("to", Vector3.ONE)
	var epsilon := 0.0001
	match direction:
		Vector3i(0, 1, 0):
			return absf(to_point.y - 1.0) <= epsilon
		Vector3i(0, -1, 0):
			return absf(from_point.y) <= epsilon
		Vector3i(1, 0, 0):
			return absf(to_point.x - 1.0) <= epsilon
		Vector3i(-1, 0, 0):
			return absf(from_point.x) <= epsilon
		Vector3i(0, 0, 1):
			return absf(to_point.z - 1.0) <= epsilon
		Vector3i(0, 0, -1):
			return absf(from_point.z) <= epsilon
	return false


func _add_face(builder: Dictionary, block_pos: Vector3i, direction: Vector3i) -> void:
	var vertices: PackedVector3Array = _get_face_vertices(block_pos, direction)
	var normal: Vector3 = Vector3(direction)
	var start_index: int = builder["vertices"].size()

	for vertex in vertices:
		builder["vertices"].append(vertex)
		builder["normals"].append(normal)

	builder["uvs"].append_array(PackedVector2Array([
		Vector2(0.0, 1.0),
		Vector2(1.0, 1.0),
		Vector2(1.0, 0.0),
		Vector2(0.0, 0.0),
	]))

	builder["indices"].append_array(PackedInt32Array([
		start_index,
		start_index + 1,
		start_index + 2,
		start_index,
		start_index + 2,
		start_index + 3,
	]))


func _add_model_face(
	builder: Dictionary,
	block_pos: Vector3i,
	element: Dictionary,
	face_name: String,
	direction: Vector3i,
	face: Dictionary,
	model: Dictionary
) -> void:
	var vertices: PackedVector3Array = _get_model_face_vertices(block_pos, element, face_name, model)
	var normal: Vector3 = _rotate_normal(Vector3(direction), element, model)
	var start_index: int = builder["vertices"].size()

	for vertex in vertices:
		builder["vertices"].append(vertex)
		builder["normals"].append(normal)

	builder["uvs"].append_array(_get_uvs(face, model))
	builder["indices"].append_array(PackedInt32Array([
		start_index,
		start_index + 1,
		start_index + 2,
		start_index,
		start_index + 2,
		start_index + 3,
	]))


func _get_face_vertices(block_pos: Vector3i, direction: Vector3i) -> PackedVector3Array:
	var x := float(block_pos.x)
	var y := float(block_pos.y)
	var z := float(block_pos.z)
	var x1 := x + 1.0
	var y1 := y + 1.0
	var z1 := z + 1.0

	match direction:
		Vector3i(0, 1, 0):
			return PackedVector3Array([
				Vector3(x, y1, z),
				Vector3(x1, y1, z),
				Vector3(x1, y1, z1),
				Vector3(x, y1, z1),
			])
		Vector3i(0, -1, 0):
			return PackedVector3Array([
				Vector3(x, y, z1),
				Vector3(x1, y, z1),
				Vector3(x1, y, z),
				Vector3(x, y, z),
			])
		Vector3i(0, 0, -1):
			return PackedVector3Array([
				Vector3(x, y, z),
				Vector3(x1, y, z),
				Vector3(x1, y1, z),
				Vector3(x, y1, z),
			])
		Vector3i(1, 0, 0):
			return PackedVector3Array([
				Vector3(x1, y, z),
				Vector3(x1, y, z1),
				Vector3(x1, y1, z1),
				Vector3(x1, y1, z),
			])
		Vector3i(0, 0, 1):
			return PackedVector3Array([
				Vector3(x1, y, z1),
				Vector3(x, y, z1),
				Vector3(x, y1, z1),
				Vector3(x1, y1, z1),
			])
		Vector3i(-1, 0, 0):
			return PackedVector3Array([
				Vector3(x, y, z1),
				Vector3(x, y, z),
				Vector3(x, y1, z),
				Vector3(x, y1, z1),
			])

	return PackedVector3Array()


func _get_model_face_vertices(block_pos: Vector3i, element: Dictionary, face_name: String, model: Dictionary) -> PackedVector3Array:
	var from_point: Vector3 = element.get("from", Vector3.ZERO)
	var to_point: Vector3 = element.get("to", Vector3.ONE)
	var x := from_point.x
	var y := from_point.y
	var z := from_point.z
	var x1 := to_point.x
	var y1 := to_point.y
	var z1 := to_point.z

	var local_vertices := PackedVector3Array()
	match face_name:
		"up":
			local_vertices = PackedVector3Array([
				Vector3(x, y1, z),
				Vector3(x1, y1, z),
				Vector3(x1, y1, z1),
				Vector3(x, y1, z1),
			])
		"down":
			local_vertices = PackedVector3Array([
				Vector3(x, y, z1),
				Vector3(x1, y, z1),
				Vector3(x1, y, z),
				Vector3(x, y, z),
			])
		"north":
			local_vertices = PackedVector3Array([
				Vector3(x, y, z),
				Vector3(x1, y, z),
				Vector3(x1, y1, z),
				Vector3(x, y1, z),
			])
		"east":
			local_vertices = PackedVector3Array([
				Vector3(x1, y, z),
				Vector3(x1, y, z1),
				Vector3(x1, y1, z1),
				Vector3(x1, y1, z),
			])
		"south":
			local_vertices = PackedVector3Array([
				Vector3(x1, y, z1),
				Vector3(x, y, z1),
				Vector3(x, y1, z1),
				Vector3(x1, y1, z1),
			])
		"west":
			local_vertices = PackedVector3Array([
				Vector3(x, y, z1),
				Vector3(x, y, z),
				Vector3(x, y1, z),
				Vector3(x, y1, z1),
			])

	var world_vertices := PackedVector3Array()
	for local_vertex in local_vertices:
		var transformed: Vector3 = _apply_element_rotation(local_vertex, element)
		transformed = _apply_variant_rotation(transformed, model)
		world_vertices.append(Vector3(block_pos) + transformed)
	return world_vertices


func _get_uvs(face: Dictionary, model: Dictionary) -> PackedVector2Array:
	var raw_uv = face.get("uv", PackedFloat32Array([0.0, 0.0, 16.0, 16.0]))
	var uv := PackedFloat32Array([0.0, 0.0, 16.0, 16.0])
	if raw_uv is PackedFloat32Array and raw_uv.size() == 4:
		uv = raw_uv
	var texture_size: Vector2 = model.get("texture_size", Vector2(16.0, 16.0))
	if is_zero_approx(texture_size.x) or is_zero_approx(texture_size.y):
		texture_size = Vector2(16.0, 16.0)

	var uvs := PackedVector2Array([
		Vector2(uv[0] / texture_size.x, uv[3] / texture_size.y),
		Vector2(uv[2] / texture_size.x, uv[3] / texture_size.y),
		Vector2(uv[2] / texture_size.x, uv[1] / texture_size.y),
		Vector2(uv[0] / texture_size.x, uv[1] / texture_size.y),
	])
	var rotation_steps: int = posmod(int(face.get("rotation", 0)) / 90, 4)
	for _step in range(rotation_steps):
		uvs = PackedVector2Array([uvs[3], uvs[0], uvs[1], uvs[2]])
	return uvs


func _rotate_normal(normal: Vector3, element: Dictionary, model: Dictionary) -> Vector3:
	var rotated: Vector3 = _apply_element_rotation_to_direction(normal, element)
	rotated = _apply_variant_rotation_to_direction(rotated, model)
	return rotated.normalized()


func _apply_element_rotation(vertex: Vector3, element: Dictionary) -> Vector3:
	var rotation: Dictionary = element.get("rotation", {})
	if rotation.is_empty():
		return vertex
	return _rotate_around_axis(
		vertex,
		str(rotation.get("axis", "")),
		float(rotation.get("angle", 0.0)),
		rotation.get("origin", Vector3(0.5, 0.5, 0.5))
	)


func _apply_element_rotation_to_direction(direction: Vector3, element: Dictionary) -> Vector3:
	var rotation: Dictionary = element.get("rotation", {})
	if rotation.is_empty():
		return direction
	return _rotate_direction_around_axis(direction, str(rotation.get("axis", "")), float(rotation.get("angle", 0.0)))


func _apply_variant_rotation(vertex: Vector3, model: Dictionary) -> Vector3:
	var rotation: Vector3 = model.get("variant_rotation", Vector3.ZERO)
	var rotated: Vector3 = vertex
	rotated = _rotate_around_axis(rotated, "x", rotation.x, Vector3(0.5, 0.5, 0.5))
	rotated = _rotate_around_axis(rotated, "y", rotation.y, Vector3(0.5, 0.5, 0.5))
	rotated = _rotate_around_axis(rotated, "z", rotation.z, Vector3(0.5, 0.5, 0.5))
	return rotated


func _apply_variant_rotation_to_direction(direction: Vector3, model: Dictionary) -> Vector3:
	var rotation: Vector3 = model.get("variant_rotation", Vector3.ZERO)
	var rotated: Vector3 = direction
	rotated = _rotate_direction_around_axis(rotated, "x", rotation.x)
	rotated = _rotate_direction_around_axis(rotated, "y", rotation.y)
	rotated = _rotate_direction_around_axis(rotated, "z", rotation.z)
	return rotated


func _rotate_around_axis(vertex: Vector3, axis: String, angle_degrees: float, origin: Vector3) -> Vector3:
	if is_zero_approx(angle_degrees):
		return vertex
	return origin + _rotate_direction_around_axis(vertex - origin, axis, angle_degrees)


func _rotate_direction_around_axis(direction: Vector3, axis: String, angle_degrees: float) -> Vector3:
	if is_zero_approx(angle_degrees):
		return direction
	var basis := Basis()
	match axis:
		"x":
			basis = Basis(Vector3.RIGHT, deg_to_rad(angle_degrees))
		"y":
			basis = Basis(Vector3.UP, deg_to_rad(angle_degrees))
		"z":
			basis = Basis(Vector3.BACK, deg_to_rad(angle_degrees))
		_:
			return direction
	return basis * direction


func _commit_surface(mesh: ArrayMesh, builder: Dictionary, material: Material) -> void:
	if builder["vertices"].is_empty():
		return

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = builder["vertices"]
	arrays[Mesh.ARRAY_NORMAL] = builder["normals"]
	arrays[Mesh.ARRAY_TEX_UV] = builder["uvs"]
	arrays[Mesh.ARRAY_INDEX] = builder["indices"]

	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(mesh.get_surface_count() - 1, material)
