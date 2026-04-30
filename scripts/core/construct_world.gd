class_name ConstructWorld
extends RefCounted

const BlockRegistryScript = preload("res://scripts/core/construct_block_registry.gd")
const BlockEntityRegistryScript = preload("res://scripts/core/construct_block_entity_registry.gd")
const ChunkScript = preload("res://scripts/core/construct_chunk.gd")
const DirectionScript = preload("res://scripts/core/construct_direction.gd")
const ItemRegistryScript = preload("res://scripts/core/construct_item_registry.gd")
const ItemStackScript = preload("res://scripts/core/construct_item_stack.gd")
const InventoryScript = preload("res://scripts/core/construct_inventory.gd")
const RecipeRegistryScript = preload("res://scripts/core/construct_recipe_registry.gd")
const RotationPropagatorScript = preload("res://scripts/core/construct_rotation_propagator.gd")
const TagRegistryScript = preload("res://scripts/core/construct_tag_registry.gd")
const WorldItemScript = preload("res://scripts/core/construct_world_item.gd")

signal block_changed(world_pos: Vector3i, old_state, new_state)
signal neighbor_changed(world_pos: Vector3i, changed_neighbor_pos: Vector3i)
signal mesh_rebuild_requested(world_pos: Vector3i)

const CHUNK_SIZE := 16
const DAY_LENGTH_TICKS := 24000

var block_registry = BlockRegistryScript.new()
var block_entity_registry = BlockEntityRegistryScript.new()
var item_registry = ItemRegistryScript.new()
var block_tags = TagRegistryScript.new()
var item_tags = TagRegistryScript.new()
var recipe_registry = RecipeRegistryScript.new()
var player_inventory = InventoryScript.new(36, 9)
var total_ticks := 0
var day_time := 0
var kinetic_networks: Dictionary = {}

var _chunks: Dictionary = {}
var _block_entities: Dictionary = {}
var _world_items: Dictionary = {}
var _mesh_rebuild_queue: Dictionary = {}
var _next_world_item_id := 1
var _kinetic_rebuild_requested := true


func tick() -> void:
	total_ticks += 1
	day_time = total_ticks % DAY_LENGTH_TICKS
	rebuild_kinetics_if_needed()
	_tick_block_entities()


func set_block(world_pos: Vector3i, state) -> bool:
	var old_state = get_block(world_pos)
	var normalized_state = _normalize_state_for_set(state)
	if normalized_state == null and state != null:
		return false
	if _states_equal(old_state, normalized_state):
		return true

	if old_state != null:
		_destroy_block_entity(world_pos)

	var chunk_pos := world_to_chunk_pos(world_pos)
	var local_pos := world_to_local_pos(world_pos)
	var chunk = get_or_create_chunk(chunk_pos)
	chunk.set_block(local_pos, normalized_state)

	if normalized_state != null:
		_create_block_entity_if_needed(world_pos, normalized_state)

	_notify_block_changed(world_pos, old_state, normalized_state)
	return true


func get_block(world_pos: Vector3i):
	var chunk_pos := world_to_chunk_pos(world_pos)
	var chunk = get_chunk(chunk_pos)
	if chunk == null:
		return null
	return chunk.get_block(world_to_local_pos(world_pos))


func clear_blocks() -> void:
	for block_entity_pos in _block_entities.keys():
		_destroy_block_entity(block_entity_pos)
	_chunks.clear()
	_block_entities.clear()
	_mesh_rebuild_queue.clear()
	request_kinetic_rebuild()


func can_place_block_at(world_pos: Vector3i) -> bool:
	var existing_state = get_block(world_pos)
	if existing_state == null:
		return true
	var definition = block_registry.get_block(existing_state.block_id)
	return definition != null and definition.replaceable


func place_block(
	world_pos: Vector3i,
	block_id: String,
	consume_selected_item := true,
	placement_face := Vector3i.ZERO
) -> bool:
	if not block_registry.has_block(block_id):
		push_warning("Cannot place unregistered block: %s" % block_id)
		return false
	if not can_place_block_at(world_pos):
		return false

	var selected_stack = player_inventory.get_selected_stack()
	if consume_selected_item:
		if selected_stack == null or selected_stack.is_empty():
			return false
		var selected_item = item_registry.get_item(selected_stack.item_id)
		if selected_item == null or selected_item.place_block_id != block_id:
			return false

	var definition = block_registry.get_block(block_id)
	if not set_block(world_pos, _make_placement_state(definition, placement_face)):
		return false

	if consume_selected_item:
		player_inventory.take_one_from_selected()

	return true


func break_block(world_pos: Vector3i, pickup_to_inventory := true) -> Array:
	var state = get_block(world_pos)
	if state == null:
		return []

	var definition = block_registry.get_block(state.block_id)
	var drop_stacks: Array = []
	if definition != null:
		for raw_drop in definition.get_drops(state):
			var stack = _stack_from_drop(raw_drop)
			if stack != null and not stack.is_empty():
				drop_stacks.append(stack)

	if not set_block(world_pos, null):
		return []

	for stack in drop_stacks:
		var remainder = stack
		if pickup_to_inventory:
			remainder = player_inventory.add_stack(stack, item_registry)
		if remainder != null and not remainder.is_empty():
			spawn_item(Vector3(world_pos) + Vector3.ONE * 0.5, remainder)

	return drop_stacks


func get_or_create_chunk(chunk_pos: Vector2i):
	if not _chunks.has(chunk_pos):
		_chunks[chunk_pos] = ChunkScript.new(chunk_pos)
	return _chunks[chunk_pos]


func get_chunk(chunk_pos: Vector2i):
	return _chunks.get(chunk_pos)


func get_block_count() -> int:
	var count := 0
	for chunk in _chunks.values():
		count += chunk._blocks.size()
	return count


func get_block_entity(world_pos: Vector3i):
	return _block_entities.get(world_pos)


func get_block_entity_count() -> int:
	var count := 0
	for block_entity in _block_entities.values():
		if block_entity != null:
			count += 1
	return count


func request_kinetic_rebuild() -> void:
	_kinetic_rebuild_requested = true


func rebuild_kinetics_if_needed() -> void:
	if not _kinetic_rebuild_requested:
		return
	kinetic_networks = RotationPropagatorScript.rebuild(self)
	_kinetic_rebuild_requested = false


func get_kinetic_network_count() -> int:
	rebuild_kinetics_if_needed()
	return kinetic_networks.size()


func get_kinetic_network_debug_text() -> String:
	rebuild_kinetics_if_needed()
	if kinetic_networks.is_empty():
		return "none"
	var lines: Array[String] = []
	for network_id in kinetic_networks.keys():
		var network = kinetic_networks[network_id]
		lines.append(network.get_debug_text())
	return " | ".join(lines)


func spawn_item(position: Vector3, stack) -> int:
	if stack == null or stack.is_empty():
		return 0
	var item_id := _next_world_item_id
	_next_world_item_id += 1
	_world_items[item_id] = WorldItemScript.new(item_id, position, stack)
	return item_id


func pickup_world_item(item_id: int) -> bool:
	var item_record = _world_items.get(item_id)
	if item_record == null or item_record.is_empty():
		_world_items.erase(item_id)
		return false

	var remainder = player_inventory.add_stack(item_record.stack, item_registry)
	if remainder == null or remainder.is_empty():
		_world_items.erase(item_id)
		return true

	item_record.stack = remainder
	return false


func pickup_items_at_block(world_pos: Vector3i) -> int:
	var picked_up := 0
	var block_min := Vector3(world_pos)
	var block_max := block_min + Vector3.ONE
	for item_id in _world_items.keys():
		var item_record = _world_items[item_id]
		if item_record.position.x < block_min.x or item_record.position.x > block_max.x:
			continue
		if item_record.position.y < block_min.y or item_record.position.y > block_max.y:
			continue
		if item_record.position.z < block_min.z or item_record.position.z > block_max.z:
			continue
		if pickup_world_item(item_id):
			picked_up += 1
	return picked_up


func clear_world_items() -> void:
	_world_items.clear()
	_next_world_item_id = 1


func add_world_item_record(item_record) -> void:
	if item_record == null or item_record.is_empty():
		return
	var item_id = item_record.id
	if item_id <= 0:
		item_id = _next_world_item_id
	item_record.id = item_id
	_world_items[item_id] = item_record
	_next_world_item_id = maxi(_next_world_item_id, item_id + 1)


func get_world_item_records() -> Array:
	return _world_items.values()


func get_world_item_count() -> int:
	return _world_items.size()


func consume_mesh_rebuild_requests() -> Array:
	var positions := _mesh_rebuild_queue.keys()
	_mesh_rebuild_queue.clear()
	return positions


static func world_to_chunk_pos(world_pos: Vector3i) -> Vector2i:
	return Vector2i(
		_floor_div(world_pos.x, CHUNK_SIZE),
		_floor_div(world_pos.z, CHUNK_SIZE)
	)


static func world_to_local_pos(world_pos: Vector3i) -> Vector3i:
	return Vector3i(
		_floor_mod(world_pos.x, CHUNK_SIZE),
		world_pos.y,
		_floor_mod(world_pos.z, CHUNK_SIZE)
	)


static func _floor_div(value: int, divisor: int) -> int:
	return floori(float(value) / float(divisor))


static func _floor_mod(value: int, divisor: int) -> int:
	return value - _floor_div(value, divisor) * divisor


func _normalize_state_for_set(state):
	if state == null:
		return null
	if state.block_id.is_empty():
		return null

	var definition = block_registry.get_block(state.block_id)
	if definition == null:
		push_warning("Cannot set unregistered block: %s" % state.block_id)
		return null

	var normalized_state = definition.normalize_state(state)
	if not definition.is_valid_state(normalized_state):
		push_warning("Cannot set invalid block state: %s" % normalized_state.get_debug_text())
		return null

	return normalized_state


func _states_equal(left, right) -> bool:
	if left == null and right == null:
		return true
	if left == null or right == null:
		return false
	return left.block_id == right.block_id and left.properties == right.properties


func _make_placement_state(definition, placement_face: Vector3i):
	var state = definition.get_default_state()
	if placement_face == Vector3i.ZERO:
		return state

	var placement_metadata: Dictionary = definition.placement_metadata
	if bool(placement_metadata.get("axis_from_placement_face", false)):
		var axis := DirectionScript.get_axis(placement_face)
		if DirectionScript.is_valid_axis(axis):
			state = state.with_property("axis", axis)

	if bool(placement_metadata.get("facing_from_placement_face", false)):
		var facing := DirectionScript.get_name(placement_face)
		if facing != "unknown":
			state = state.with_property("facing", facing)

	if bool(placement_metadata.get("horizontal_facing_from_placement_face", false)) and placement_face.y == 0:
		var horizontal_facing := DirectionScript.get_name(placement_face)
		if horizontal_facing != "unknown":
			state = state.with_property("facing", horizontal_facing)

	return state


func _destroy_block_entity(world_pos: Vector3i) -> void:
	if not _block_entities.has(world_pos):
		return
	var block_entity = _block_entities[world_pos]
	if block_entity != null and block_entity.has_method("destroy"):
		block_entity.destroy()
	_block_entities.erase(world_pos)


func _create_block_entity_if_needed(world_pos: Vector3i, state) -> void:
	var definition = block_registry.get_block(state.block_id)
	if definition == null or definition.block_entity_type.is_empty():
		return
	if not block_entity_registry.has_type(definition.block_entity_type):
		push_warning("Block %s references unregistered block entity type: %s" % [
			state.block_id,
			definition.block_entity_type,
		])
		return

	_block_entities[world_pos] = block_entity_registry.create(
		definition.block_entity_type,
		self,
		world_pos,
		state
	)


func _notify_block_changed(world_pos: Vector3i, old_state, new_state) -> void:
	block_changed.emit(world_pos, old_state, new_state)
	_queue_mesh_rebuild(world_pos)
	var block_entity = get_block_entity(world_pos)
	if block_entity != null:
		block_entity.on_block_state_changed(new_state)

	for direction in DirectionScript.ALL:
		var neighbor_pos: Vector3i = world_pos + direction
		neighbor_changed.emit(neighbor_pos, world_pos)
		var neighbor_block_entity = get_block_entity(neighbor_pos)
		if neighbor_block_entity != null:
			neighbor_block_entity.on_neighbor_changed(world_pos)
		_queue_mesh_rebuild(neighbor_pos)


func _queue_mesh_rebuild(world_pos: Vector3i) -> void:
	_mesh_rebuild_queue[world_pos] = true
	mesh_rebuild_requested.emit(world_pos)


func _stack_from_drop(raw_drop):
	if raw_drop == null:
		return null

	if raw_drop is Dictionary:
		var drop_item_id := str(raw_drop.get("item_id", raw_drop.get("id", "")))
		var drop_count := int(raw_drop.get("count", 1))
		var drop_components = raw_drop.get("components", {})
		if not (drop_components is Dictionary):
			drop_components = {}
		if drop_item_id.is_empty() or drop_count <= 0:
			return null
		if not item_registry.has_item(drop_item_id):
			push_warning("Skipping drop for unregistered item: %s" % drop_item_id)
			return null
		return ItemStackScript.new(drop_item_id, drop_count, drop_components)

	if raw_drop is Object and raw_drop.has_method("copy") and raw_drop.has_method("is_empty"):
		return raw_drop.copy()

	return null


func _tick_block_entities() -> void:
	var positions := _block_entities.keys()
	for world_pos in positions:
		if not _block_entities.has(world_pos):
			continue
		var block_entity = _block_entities[world_pos]
		if block_entity == null:
			continue
		block_entity.tick()
