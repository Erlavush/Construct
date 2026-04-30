class_name ConstructBlockPicker
extends Node3D

signal world_edited

const MAX_PICK_DISTANCE := 256.0
const OUTLINE_PADDING := 0.0125
const GHOST_ALPHA := 0.35
const RAY_EPSILON := 0.000001

var _world
var _camera_rig
var _debug_overlay
var _outline: MeshInstance3D
var _outline_material: StandardMaterial3D
var _placement_ghost: MeshInstance3D
var _placement_ghost_material: StandardMaterial3D
var _has_selection := false
var _selected_pos := Vector3i.ZERO
var _selected_normal := Vector3i.ZERO
var _selected_state
var _placement_block_id := "minecraft:grass_block"


func _ready() -> void:
	_outline_material = StandardMaterial3D.new()
	_outline_material.albedo_color = Color(1.0, 0.92, 0.15)
	_outline_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	_outline = MeshInstance3D.new()
	_outline.name = "SelectedBlockOutline"
	_outline.visible = false
	add_child(_outline)

	_placement_ghost_material = StandardMaterial3D.new()
	_placement_ghost_material.albedo_color = Color(0.15, 0.75, 1.0, GHOST_ALPHA)
	_placement_ghost_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_placement_ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	var ghost_mesh := BoxMesh.new()
	ghost_mesh.size = Vector3.ONE * 1.01

	_placement_ghost = MeshInstance3D.new()
	_placement_ghost.name = "PlacementGhost"
	_placement_ghost.mesh = ghost_mesh
	_placement_ghost.material_override = _placement_ghost_material
	_placement_ghost.visible = false
	add_child(_placement_ghost)


func bind(world, camera_rig, debug_overlay) -> void:
	_world = world
	_camera_rig = camera_rig
	_debug_overlay = debug_overlay
	_sync_selected_placement_from_inventory()
	if _debug_overlay != null:
		_debug_overlay.set_placement_block(_placement_block_id)
		_debug_overlay.set_edit_status("ready")


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo:
			var hotbar_index := _hotbar_index_for_key(key.keycode)
			if hotbar_index >= 0:
				_select_hotbar_slot(hotbar_index)
				get_viewport().set_input_as_handled()
				return

			match key.keycode:
				KEY_F:
					_place_block_at_cursor()
					get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.button_index == MOUSE_BUTTON_LEFT and button.pressed:
			_break_block_at_cursor()
			get_viewport().set_input_as_handled()
			return

		if button.button_index == MOUSE_BUTTON_MIDDLE and button.pressed:
			_place_block_at_cursor()
			get_viewport().set_input_as_handled()
			return


func _process(_delta: float) -> void:
	var hit := _get_current_hit()
	if hit.is_empty():
		_clear_selection()
		return

	_set_selection(hit["world_pos"], hit["state"], hit["normal"])


func _set_selection(world_pos: Vector3i, state, normal: Vector3) -> void:
	var selected_normal := Vector3i(roundi(normal.x), roundi(normal.y), roundi(normal.z))
	var changed: bool = not _has_selection or _selected_pos != world_pos or _selected_normal != selected_normal or _selected_state != state
	_has_selection = true
	_selected_pos = world_pos
	_selected_normal = selected_normal
	_selected_state = state

	if changed:
		_outline.mesh = _create_outline_mesh(world_pos, state)
		_outline.material_override = _outline_material
		_outline.visible = true

		if _debug_overlay != null:
			_debug_overlay.set_selected_block(world_pos, state, _selected_normal, world_pos + _selected_normal)
		_update_placement_ghost(world_pos + _selected_normal)


func _clear_selection() -> void:
	if not _has_selection:
		return

	_has_selection = false
	_selected_normal = Vector3i.ZERO
	_selected_state = null
	_outline.visible = false
	_placement_ghost.visible = false
	if _debug_overlay != null:
		_debug_overlay.clear_selected_block()


func _select_hotbar_slot(slot_index: int) -> void:
	if _world == null:
		return

	_world.player_inventory.select_hotbar_slot(slot_index)
	_sync_selected_placement_from_inventory()
	if _debug_overlay != null:
		_debug_overlay.set_placement_block(_placement_block_id)
		_debug_overlay.set_edit_status("Selected hotbar slot %d" % (slot_index + 1))


func _sync_selected_placement_from_inventory() -> void:
	if _world == null:
		return

	var stack = _world.player_inventory.get_selected_stack()
	if stack == null or stack.is_empty():
		_placement_block_id = ""
		return

	var item_definition = _world.item_registry.get_item(stack.item_id)
	if item_definition != null and item_definition.can_place_block():
		_placement_block_id = item_definition.place_block_id
	else:
		_placement_block_id = ""


func _break_block_at_cursor() -> void:
	var hit := _get_current_hit()
	if hit.is_empty():
		_set_edit_status("Break failed: no block under cursor")
		return

	var break_pos := hit["world_pos"] as Vector3i
	var drops: Array = _world.break_block(break_pos, true)
	_set_edit_status("Broke block at %d %d %d, picked up %d drop(s)" % [
		break_pos.x,
		break_pos.y,
		break_pos.z,
		drops.size(),
	])
	_clear_selection()
	world_edited.emit()


func _place_block_at_cursor() -> void:
	var hit := _get_current_hit()
	if hit.is_empty():
		_set_edit_status("Place failed: no block under cursor")
		return

	var selected_pos := hit["world_pos"] as Vector3i
	var selected_normal := _normal_to_grid(hit["normal"])
	_place_block_against(selected_pos, selected_normal)


func _place_block_against(selected_pos: Vector3i, selected_normal: Vector3i) -> void:
	if _world == null:
		_set_edit_status("Place failed: world is not ready")
		return
	if selected_normal == Vector3i.ZERO:
		_set_edit_status("Place failed: no face selected")
		return
	if _placement_block_id.is_empty():
		_set_edit_status("Place failed: selected hotbar item is not placeable")
		return

	var place_pos := selected_pos + selected_normal
	if not _world.can_place_block_at(place_pos):
		_set_edit_status("Place failed: target occupied %d %d %d" % [place_pos.x, place_pos.y, place_pos.z])
		return

	var placed_block_id := _placement_block_id
	if not _world.place_block(place_pos, placed_block_id, true, selected_normal):
		_set_edit_status("Place failed: no matching item in selected hotbar slot")
		return

	_sync_selected_placement_from_inventory()
	_set_edit_status("Placed %s at %d %d %d" % [placed_block_id, place_pos.x, place_pos.y, place_pos.z])
	_update_placement_ghost(place_pos + selected_normal)
	world_edited.emit()


func _get_current_hit() -> Dictionary:
	if _world == null or _camera_rig == null:
		return {}

	var camera := _camera_rig.get_camera() as Camera3D
	if camera == null:
		return {}

	var mouse_pos := get_viewport().get_mouse_position()
	var ray_origin := camera.project_ray_origin(mouse_pos)
	var ray_direction := camera.project_ray_normal(mouse_pos).normalized()
	return _raycast_world(ray_origin, ray_direction)


func _normal_to_grid(normal: Vector3) -> Vector3i:
	return Vector3i(roundi(normal.x), roundi(normal.y), roundi(normal.z))


func _set_edit_status(status: String) -> void:
	if _debug_overlay != null:
		_debug_overlay.set_edit_status(status)


func _update_placement_ghost(place_pos: Vector3i) -> void:
	if _placement_ghost == null or _world == null:
		return

	var blocked: bool = not _world.can_place_block_at(place_pos)
	if blocked:
		_placement_ghost_material.albedo_color = Color(1.0, 0.2, 0.16, GHOST_ALPHA)
	else:
		_placement_ghost_material.albedo_color = Color(0.15, 0.75, 1.0, GHOST_ALPHA)

	_placement_ghost.position = Vector3(place_pos) + Vector3.ONE * 0.5
	_placement_ghost.visible = true


func _raycast_world(ray_origin: Vector3, ray_direction: Vector3) -> Dictionary:
	var direction := ray_direction.normalized()
	if direction.length_squared() <= RAY_EPSILON:
		return {}

	var current_pos := Vector3i(
		floori(ray_origin.x),
		floori(ray_origin.y),
		floori(ray_origin.z)
	)
	var step := Vector3i.ZERO
	var t_max := Vector3(INF, INF, INF)
	var t_delta := Vector3(INF, INF, INF)

	if absf(direction.x) > RAY_EPSILON:
		step.x = 1 if direction.x > 0.0 else -1
		var boundary_x := float(current_pos.x + (1 if step.x > 0 else 0))
		t_max.x = maxf(0.0, (boundary_x - ray_origin.x) / direction.x)
		t_delta.x = 1.0 / absf(direction.x)
	if absf(direction.y) > RAY_EPSILON:
		step.y = 1 if direction.y > 0.0 else -1
		var boundary_y := float(current_pos.y + (1 if step.y > 0 else 0))
		t_max.y = maxf(0.0, (boundary_y - ray_origin.y) / direction.y)
		t_delta.y = 1.0 / absf(direction.y)
	if absf(direction.z) > RAY_EPSILON:
		step.z = 1 if direction.z > 0.0 else -1
		var boundary_z := float(current_pos.z + (1 if step.z > 0 else 0))
		t_max.z = maxf(0.0, (boundary_z - ray_origin.z) / direction.z)
		t_delta.z = 1.0 / absf(direction.z)

	var travelled := 0.0
	while travelled <= MAX_PICK_DISTANCE:
		var hit := _intersect_block_at(current_pos, ray_origin, direction, travelled)
		if not hit.is_empty():
			return hit

		if t_max.x <= t_max.y and t_max.x <= t_max.z:
			current_pos.x += step.x
			travelled = t_max.x
			t_max.x += t_delta.x
		elif t_max.y <= t_max.z:
			current_pos.y += step.y
			travelled = t_max.y
			t_max.y += t_delta.y
		else:
			current_pos.z += step.z
			travelled = t_max.z
			t_max.z += t_delta.z

	return {}


func _intersect_block_at(world_pos: Vector3i, ray_origin: Vector3, ray_direction: Vector3, min_distance: float) -> Dictionary:
	var state = _world.get_block(world_pos)
	if state == null:
		return {}

	var definition = _world.block_registry.get_block(state.block_id)
	if definition == null or not definition.is_solid:
		return {}

	var best_hit := {}
	var best_distance := MAX_PICK_DISTANCE + 1.0
	for box in definition.get_outline_boxes(state):
		var box_min := Vector3(world_pos) + (box["min"] as Vector3)
		var box_max := Vector3(world_pos) + (box["max"] as Vector3)
		var hit := _intersect_ray_aabb(ray_origin, ray_direction, box_min, box_max)
		if hit.is_empty():
			continue

		var distance := hit["distance"] as float
		if distance > MAX_PICK_DISTANCE:
			continue
		if distance + 0.001 < min_distance:
			continue
		if distance < best_distance:
			best_distance = distance
			best_hit = {
				"world_pos": world_pos,
				"state": state,
				"distance": distance,
				"normal": hit["normal"],
			}

	return best_hit


func _intersect_ray_aabb(ray_origin: Vector3, ray_direction: Vector3, box_min: Vector3, box_max: Vector3) -> Dictionary:
	var t_min := -INF
	var t_max := INF
	var enter_normal := Vector3.ZERO
	var exit_normal := Vector3.ZERO

	for axis in range(3):
		var origin_axis := _axis_value(ray_origin, axis)
		var direction_axis := _axis_value(ray_direction, axis)
		var min_axis := _axis_value(box_min, axis)
		var max_axis := _axis_value(box_max, axis)

		if absf(direction_axis) < 0.000001:
			if origin_axis < min_axis or origin_axis > max_axis:
				return {}
			continue

		var inverse_direction := 1.0 / direction_axis
		var t1 := (min_axis - origin_axis) * inverse_direction
		var t2 := (max_axis - origin_axis) * inverse_direction
		var near_normal := _axis_normal(axis, -1.0)
		var far_normal := _axis_normal(axis, 1.0)

		if t1 > t2:
			var previous_t1 := t1
			t1 = t2
			t2 = previous_t1

			var previous_normal := near_normal
			near_normal = far_normal
			far_normal = previous_normal

		if t1 > t_min:
			t_min = t1
			enter_normal = near_normal

		if t2 < t_max:
			t_max = t2
			exit_normal = far_normal

		if t_min > t_max:
			return {}

	if t_max < 0.0:
		return {}

	var distance := t_min
	var normal := enter_normal
	if distance < 0.0:
		distance = t_max
		normal = exit_normal

	if distance > MAX_PICK_DISTANCE:
		return {}

	return {
		"distance": distance,
		"normal": normal,
	}


func _axis_value(value: Vector3, axis: int) -> float:
	match axis:
		0:
			return value.x
		1:
			return value.y
		_:
			return value.z


func _axis_normal(axis: int, direction: float) -> Vector3:
	match axis:
		0:
			return Vector3(direction, 0.0, 0.0)
		1:
			return Vector3(0.0, direction, 0.0)
		_:
			return Vector3(0.0, 0.0, direction)


func _create_outline_mesh(block_pos: Vector3i, state) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	var definition = _world.block_registry.get_block(state.block_id) if _world != null and state != null else null
	var boxes: Array = definition.get_outline_boxes(state) if definition != null else [{"min": Vector3.ZERO, "max": Vector3.ONE}]

	for box in boxes:
		var min_corner := Vector3(block_pos) + (box["min"] as Vector3) - Vector3.ONE * OUTLINE_PADDING
		var max_corner := Vector3(block_pos) + (box["max"] as Vector3) + Vector3.ONE * OUTLINE_PADDING
		var start_index := vertices.size()

		vertices.append_array(PackedVector3Array([
			Vector3(min_corner.x, min_corner.y, min_corner.z),
			Vector3(max_corner.x, min_corner.y, min_corner.z),
			Vector3(max_corner.x, max_corner.y, min_corner.z),
			Vector3(min_corner.x, max_corner.y, min_corner.z),
			Vector3(min_corner.x, min_corner.y, max_corner.z),
			Vector3(max_corner.x, min_corner.y, max_corner.z),
			Vector3(max_corner.x, max_corner.y, max_corner.z),
			Vector3(min_corner.x, max_corner.y, max_corner.z),
		]))

		indices.append_array(PackedInt32Array([
			start_index,
			start_index + 1,
			start_index + 1,
			start_index + 2,
			start_index + 2,
			start_index + 3,
			start_index + 3,
			start_index,
			start_index + 4,
			start_index + 5,
			start_index + 5,
			start_index + 6,
			start_index + 6,
			start_index + 7,
			start_index + 7,
			start_index + 4,
			start_index,
			start_index + 4,
			start_index + 1,
			start_index + 5,
			start_index + 2,
			start_index + 6,
			start_index + 3,
			start_index + 7,
		]))

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices

	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	return mesh


func _hotbar_index_for_key(keycode: int) -> int:
	match keycode:
		KEY_1:
			return 0
		KEY_2:
			return 1
		KEY_3:
			return 2
		KEY_4:
			return 3
		KEY_5:
			return 4
		KEY_6:
			return 5
		KEY_7:
			return 6
		KEY_8:
			return 7
		KEY_9:
			return 8
	return -1
