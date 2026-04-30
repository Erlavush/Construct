class_name ConstructHotbarUI
extends CanvasLayer

const SLOT_SIZE := 48
const ICON_MARGIN := 4
const SLOT_GAP := 3
const HOTBAR_SLOTS := 9
const ICON_RENDER_SIZE := 64
const SLOT_ROUNDING := 4

# Minecraft-style face brightness for depth shading
const FACE_BRIGHTNESS := {
	"up": 1.0,
	"down": 0.5,
	"east": 0.85,
	"west": 0.55,
	"south": 0.7,
	"north": 0.5,
}

var _world
var _model_loader: ConstructMinecraftModelLoader
var _slots: Array = []
var _icon_cache: Dictionary = {}
var _container: Control
var _viewport: SubViewport
var _viewport_camera: Camera3D
var _viewport_mesh: MeshInstance3D
var _generation_queue: Array = []
var _icons_ready := false
var _texture_cache: Dictionary = {}
var _disposed := false


func _ready() -> void:
	layer = 10
	_model_loader = ConstructMinecraftModelLoader.new()
	_setup_viewport()
	_setup_hotbar()


func bind(world) -> void:
	_world = world
	_disposed = false
	_queue_icon_generation()
	refresh()


func _exit_tree() -> void:
	_disposed = true
	_generation_queue.clear()
	_icon_cache.clear()
	_texture_cache.clear()
	_world = null
	_model_loader = null
	if _viewport_mesh != null:
		_viewport_mesh.mesh = null


func refresh() -> void:
	if _world == null:
		return
	for slot_index in range(mini(HOTBAR_SLOTS, _slots.size())):
		_update_slot(slot_index)


# ── SubViewport for isometric model rendering ────────────────


func _setup_viewport() -> void:
	_viewport = SubViewport.new()
	_viewport.size = Vector2i(ICON_RENDER_SIZE, ICON_RENDER_SIZE)
	_viewport.transparent_bg = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.own_world_3d = true
	add_child(_viewport)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 1.0, 1.0)
	env.ambient_light_energy = 0.35

	var world_env := WorldEnvironment.new()
	world_env.environment = env
	_viewport.add_child(world_env)

	# Orthographic camera — true isometric angle
	_viewport_camera = Camera3D.new()
	_viewport_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_viewport_camera.size = 1.75
	var cam_pos := Vector3(1.0, 1.0, 1.0).normalized() * 3.0
	var cam_transform := Transform3D()
	cam_transform.origin = cam_pos
	cam_transform = cam_transform.looking_at(Vector3(0.0, 0.0, 0.0), Vector3.UP)
	_viewport_camera.transform = cam_transform
	_viewport.add_child(_viewport_camera)

	# Directional light from above-left
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-55.0, -35.0, 0.0)
	light.light_energy = 1.0
	_viewport.add_child(light)

	_viewport_mesh = MeshInstance3D.new()
	_viewport.add_child(_viewport_mesh)


func _queue_icon_generation() -> void:
	if _disposed or _world == null:
		return
	_generation_queue.clear()
	for block_id in _world.block_registry.get_registered_ids():
		if not _icon_cache.has(block_id):
			_generation_queue.append(block_id)
	if not _generation_queue.is_empty():
		_generate_next_icon()


func _generate_next_icon() -> void:
	if _disposed or _world == null:
		return
	if _generation_queue.is_empty():
		_icons_ready = true
		_viewport_mesh.mesh = null
		refresh()
		return

	var block_id: String = _generation_queue.pop_front()
	var definition = _world.block_registry.get_block(block_id)
	if definition == null:
		_generate_next_icon()
		return

	_viewport_mesh.mesh = _build_model_mesh(block_id, definition)
	definition = null
	_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

	await RenderingServer.frame_post_draw
	if _disposed or _world == null:
		return
	var image := _viewport.get_texture().get_image()
	_icon_cache[block_id] = ImageTexture.create_from_image(image)

	refresh()
	_generate_next_icon()


func _build_model_mesh(block_id: String, definition) -> ArrayMesh:
	# Use the default block state for the icon preview
	var state = definition.get_default_state()
	var model_data: Dictionary = _model_loader.get_block_model(block_id, state)

	if model_data.is_empty() or not model_data.has("elements"):
		# Fallback: render a simple cube using face textures from block definition
		return _build_fallback_cube(definition)

	return _build_mesh_from_model(model_data)


func _build_mesh_from_model(model_data: Dictionary) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var elements: Array = model_data.get("elements", [])
	var variant_rotation: Vector3 = model_data.get("variant_rotation", Vector3.ZERO)
	var texture_size: Vector2 = model_data.get("texture_size", Vector2(16.0, 16.0))

	for element in elements:
		var from_pos: Vector3 = element.get("from", Vector3.ZERO)
		var to_pos: Vector3 = element.get("to", Vector3.ONE)
		var faces: Dictionary = element.get("faces", {})
		var elem_rotation: Dictionary = element.get("rotation", {})

		for face_name in faces.keys():
			var face_data: Dictionary = faces[face_name]
			var texture_ref: String = face_data.get("texture", "")
			var uv_raw: PackedFloat32Array = face_data.get("uv", PackedFloat32Array([0, 0, 16, 16]))
			var face_rotation: int = face_data.get("rotation", 0)

			# Resolve texture path
			var texture_path: String = _model_loader.resolve_texture(model_data, texture_ref)

			# Build material
			var material := StandardMaterial3D.new()
			material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

			# Load texture
			if not texture_path.is_empty():
				var tex = _load_cached_texture(texture_path)
				if tex != null:
					material.albedo_texture = tex

			# Apply face brightness
			var brightness: float = FACE_BRIGHTNESS.get(face_name, 0.7)
			material.albedo_color = Color(brightness, brightness, brightness, 1.0)

			# Build face quad
			var verts: PackedVector3Array = _get_element_face_verts(from_pos, to_pos, face_name)
			var normal: Vector3 = _face_name_to_normal(face_name)

			# Compute UVs from model data
			var uvs: PackedVector2Array = _compute_face_uvs(uv_raw, texture_size, face_rotation)

			# Apply element rotation
			if not elem_rotation.is_empty():
				verts = _apply_element_rotation(verts, elem_rotation)

			# Apply variant rotation (blockstate x/y rotation)
			if variant_rotation != Vector3.ZERO:
				verts = _apply_variant_rotation(verts, variant_rotation)
				normal = _rotate_normal(normal, variant_rotation)

			# Center the model at origin (model coords are 0..1, center at 0.5)
			for i in range(verts.size()):
				verts[i] -= Vector3(0.5, 0.5, 0.5)

			_add_quad_to_mesh(mesh, verts, uvs, normal, material)

	return mesh


func _load_cached_texture(path: String) -> Texture2D:
	if _texture_cache.has(path):
		return _texture_cache[path]
	if ResourceLoader.exists(path, "Texture2D"):
		var tex = load(path)
		_texture_cache[path] = tex
		return tex
	_texture_cache[path] = null
	return null


func _get_element_face_verts(from_pos: Vector3, to_pos: Vector3, face_name: String) -> PackedVector3Array:
	var x0 := from_pos.x; var y0 := from_pos.y; var z0 := from_pos.z
	var x1 := to_pos.x; var y1 := to_pos.y; var z1 := to_pos.z

	match face_name:
		"up":
			return PackedVector3Array([
				Vector3(x0, y1, z1), Vector3(x1, y1, z1),
				Vector3(x1, y1, z0), Vector3(x0, y1, z0)])
		"down":
			return PackedVector3Array([
				Vector3(x0, y0, z0), Vector3(x1, y0, z0),
				Vector3(x1, y0, z1), Vector3(x0, y0, z1)])
		"north":
			return PackedVector3Array([
				Vector3(x1, y1, z0), Vector3(x0, y1, z0),
				Vector3(x0, y0, z0), Vector3(x1, y0, z0)])
		"south":
			return PackedVector3Array([
				Vector3(x0, y1, z1), Vector3(x1, y1, z1),
				Vector3(x1, y0, z1), Vector3(x0, y0, z1)])
		"east":
			return PackedVector3Array([
				Vector3(x1, y1, z1), Vector3(x1, y1, z0),
				Vector3(x1, y0, z0), Vector3(x1, y0, z1)])
		"west":
			return PackedVector3Array([
				Vector3(x0, y1, z0), Vector3(x0, y1, z1),
				Vector3(x0, y0, z1), Vector3(x0, y0, z0)])
	return PackedVector3Array()


func _face_name_to_normal(face_name: String) -> Vector3:
	match face_name:
		"up": return Vector3(0, 1, 0)
		"down": return Vector3(0, -1, 0)
		"east": return Vector3(1, 0, 0)
		"west": return Vector3(-1, 0, 0)
		"south": return Vector3(0, 0, 1)
		"north": return Vector3(0, 0, -1)
	return Vector3.UP


func _compute_face_uvs(uv_raw: PackedFloat32Array, texture_size: Vector2, face_rotation: int) -> PackedVector2Array:
	var u0 := uv_raw[0] / texture_size.x
	var v0 := uv_raw[1] / texture_size.y
	var u1 := uv_raw[2] / texture_size.x
	var v1 := uv_raw[3] / texture_size.y

	var uvs: Array[Vector2] = [
		Vector2(u0, v0), Vector2(u1, v0),
		Vector2(u1, v1), Vector2(u0, v1)]

	# Apply UV rotation (90, 180, 270)
	var rotations := face_rotation / 90
	for _i in range(rotations):
		var last: Vector2 = uvs.pop_back()
		uvs.insert(0, last)

	return PackedVector2Array(uvs)


func _apply_element_rotation(verts: PackedVector3Array, rot_data: Dictionary) -> PackedVector3Array:
	var origin: Vector3 = rot_data.get("origin", Vector3(0.5, 0.5, 0.5))
	var axis_name: String = rot_data.get("axis", "")
	var angle: float = rot_data.get("angle", 0.0)
	if axis_name.is_empty() or angle == 0.0:
		return verts

	var axis := Vector3.UP
	match axis_name:
		"x": axis = Vector3.RIGHT
		"y": axis = Vector3.UP
		"z": axis = Vector3.FORWARD

	var result := PackedVector3Array()
	for v in verts:
		var relative := v - origin
		var rotated := relative.rotated(axis, deg_to_rad(angle))
		result.append(rotated + origin)
	return result


func _apply_variant_rotation(verts: PackedVector3Array, rotation: Vector3) -> PackedVector3Array:
	var center := Vector3(0.5, 0.5, 0.5)
	var result := PackedVector3Array()
	for v in verts:
		var relative := v - center
		if rotation.x != 0.0:
			relative = relative.rotated(Vector3.RIGHT, deg_to_rad(rotation.x))
		if rotation.y != 0.0:
			relative = relative.rotated(Vector3.UP, deg_to_rad(rotation.y))
		result.append(relative + center)
	return result


func _rotate_normal(normal: Vector3, rotation: Vector3) -> Vector3:
	var result := normal
	if rotation.x != 0.0:
		result = result.rotated(Vector3.RIGHT, deg_to_rad(rotation.x))
	if rotation.y != 0.0:
		result = result.rotated(Vector3.UP, deg_to_rad(rotation.y))
	return result.normalized()


func _add_quad_to_mesh(mesh: ArrayMesh, verts: PackedVector3Array, uvs: PackedVector2Array, normal: Vector3, material: Material) -> void:
	if verts.size() < 4 or uvs.size() < 4:
		return

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(material)

	# Triangle 1: 0, 1, 2
	st.set_normal(normal); st.set_uv(uvs[0]); st.add_vertex(verts[0])
	st.set_normal(normal); st.set_uv(uvs[1]); st.add_vertex(verts[1])
	st.set_normal(normal); st.set_uv(uvs[2]); st.add_vertex(verts[2])

	# Triangle 2: 0, 2, 3
	st.set_normal(normal); st.set_uv(uvs[0]); st.add_vertex(verts[0])
	st.set_normal(normal); st.set_uv(uvs[2]); st.add_vertex(verts[2])
	st.set_normal(normal); st.set_uv(uvs[3]); st.add_vertex(verts[3])

	st.commit(mesh)


# ── Fallback cube for blocks without JSON models ─────────────


func _build_fallback_cube(definition) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var face_dirs := {
		"up": Vector3i(0, 1, 0), "down": Vector3i(0, -1, 0),
		"east": Vector3i(1, 0, 0), "west": Vector3i(-1, 0, 0),
		"south": Vector3i(0, 0, 1), "north": Vector3i(0, 0, -1),
	}

	for face_name in face_dirs.keys():
		var dir: Vector3i = face_dirs[face_name]
		var brightness: float = FACE_BRIGHTNESS.get(face_name, 0.7)

		var material := StandardMaterial3D.new()
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

		var texture_path: String = definition.get_texture_for_face(dir)
		if not texture_path.is_empty():
			var tex = _load_cached_texture(texture_path)
			if tex != null:
				material.albedo_texture = tex

		material.albedo_color = Color(brightness, brightness, brightness, 1.0)

		var verts := _get_element_face_verts(Vector3.ZERO, Vector3.ONE, face_name)
		var uvs := PackedVector2Array([
			Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
		var normal := _face_name_to_normal(face_name)

		# Center at origin
		for i in range(verts.size()):
			verts[i] -= Vector3(0.5, 0.5, 0.5)

		_add_quad_to_mesh(mesh, verts, uvs, normal, material)

	return mesh


# ── Hotbar visual layout ─────────────────────────────────────


func _setup_hotbar() -> void:
	var total_width := HOTBAR_SLOTS * SLOT_SIZE + (HOTBAR_SLOTS - 1) * SLOT_GAP
	var bar_padding := 6

	var bar := PanelContainer.new()
	var bar_style := StyleBoxFlat.new()
	bar_style.bg_color = Color(0.0, 0.0, 0.0, 0.55)
	bar_style.corner_radius_top_left = 6
	bar_style.corner_radius_top_right = 6
	bar_style.corner_radius_bottom_left = 6
	bar_style.corner_radius_bottom_right = 6
	bar_style.content_margin_left = bar_padding
	bar_style.content_margin_right = bar_padding
	bar_style.content_margin_top = bar_padding
	bar_style.content_margin_bottom = bar_padding
	bar.add_theme_stylebox_override("panel", bar_style)

	bar.anchor_left = 0.5
	bar.anchor_right = 0.5
	bar.anchor_top = 1.0
	bar.anchor_bottom = 1.0
	var bar_width := total_width + bar_padding * 2
	var bar_height := SLOT_SIZE + bar_padding * 2
	bar.offset_left = -bar_width / 2.0
	bar.offset_right = bar_width / 2.0
	bar.offset_top = -bar_height - 8
	bar.offset_bottom = -8

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", SLOT_GAP)
	bar.add_child(hbox)

	for i in range(HOTBAR_SLOTS):
		var slot_data := _create_slot(i)
		hbox.add_child(slot_data["panel"])
		_slots.append(slot_data)

	_container = bar
	add_child(_container)


func _create_slot(slot_index: int) -> Dictionary:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(SLOT_SIZE, SLOT_SIZE)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.12, 0.15, 0.7)
	style.border_color = Color(0.3, 0.3, 0.35, 0.6)
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.corner_radius_top_left = SLOT_ROUNDING
	style.corner_radius_top_right = SLOT_ROUNDING
	style.corner_radius_bottom_left = SLOT_ROUNDING
	style.corner_radius_bottom_right = SLOT_ROUNDING
	style.content_margin_left = ICON_MARGIN
	style.content_margin_right = ICON_MARGIN
	style.content_margin_top = ICON_MARGIN
	style.content_margin_bottom = ICON_MARGIN
	panel.add_theme_stylebox_override("panel", style)

	var icon := TextureRect.new()
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.expand_mode = TextureRect.EXPAND_FIT_WIDTH_PROPORTIONAL
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	panel.add_child(icon)

	var count_label := Label.new()
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	count_label.add_theme_font_size_override("font_size", 11)
	count_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.95))
	count_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	count_label.add_theme_constant_override("shadow_offset_x", 1)
	count_label.add_theme_constant_override("shadow_offset_y", 1)
	count_label.anchor_right = 1.0
	count_label.anchor_bottom = 1.0
	count_label.offset_left = 2
	count_label.offset_top = 2
	count_label.offset_right = -3
	count_label.offset_bottom = -2
	count_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(count_label)

	var num_label := Label.new()
	num_label.text = str(slot_index + 1)
	num_label.add_theme_font_size_override("font_size", 9)
	num_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.3))
	num_label.anchor_left = 0.0
	num_label.anchor_top = 0.0
	num_label.offset_left = 2
	num_label.offset_top = 1
	num_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(num_label)

	return {
		"panel": panel,
		"icon": icon,
		"count_label": count_label,
		"style": style,
	}


func _update_slot(slot_index: int) -> void:
	var slot_data: Dictionary = _slots[slot_index]
	var icon: TextureRect = slot_data["icon"]
	var count_label: Label = slot_data["count_label"]
	var style: StyleBoxFlat = slot_data["style"]

	var stack = _world.player_inventory.get_stack_in_slot(slot_index)
	var is_selected := bool(slot_index == _world.player_inventory.selected_hotbar_slot)

	if stack != null and not stack.is_empty():
		var item_def = _world.item_registry.get_item(stack.item_id)
		var place_block_id := ""
		if item_def != null and item_def.can_place_block():
			place_block_id = item_def.place_block_id
		if not place_block_id.is_empty() and _icon_cache.has(place_block_id):
			icon.texture = _icon_cache[place_block_id]
		else:
			icon.texture = null
		count_label.text = str(stack.count) if stack.count > 1 else ""
	else:
		icon.texture = null
		count_label.text = ""

	if is_selected:
		style.border_color = Color(1.0, 0.85, 0.2, 0.95)
		style.border_width_left = 2
		style.border_width_right = 2
		style.border_width_top = 2
		style.border_width_bottom = 2
		style.bg_color = Color(0.2, 0.18, 0.08, 0.8)
	else:
		style.border_color = Color(0.3, 0.3, 0.35, 0.6)
		style.border_width_left = 1
		style.border_width_right = 1
		style.border_width_top = 1
		style.border_width_bottom = 1
		style.bg_color = Color(0.12, 0.12, 0.15, 0.7)
