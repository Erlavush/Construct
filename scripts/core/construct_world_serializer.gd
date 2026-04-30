class_name ConstructWorldSerializer
extends RefCounted

const BlockStateScript = preload("res://scripts/core/construct_block_state.gd")
const WorldItemScript = preload("res://scripts/core/construct_world_item.gd")


static func save_world(world, save_path: String) -> bool:
	var blocks: Array = []
	for chunk_pos in world._chunks.keys():
		var chunk = world._chunks[chunk_pos]
		var chunk_offset_x: int = chunk.chunk_pos.x * world.CHUNK_SIZE
		var chunk_offset_z: int = chunk.chunk_pos.y * world.CHUNK_SIZE

		for local_pos in chunk._blocks.keys():
			var state = chunk._blocks[local_pos]
			if state == null:
				continue

			blocks.append({
				"x": chunk_offset_x + local_pos.x,
				"y": local_pos.y,
				"z": chunk_offset_z + local_pos.z,
				"id": state.block_id,
				"properties": state.properties.duplicate(true),
			})

	var payload := {
		"version": 1,
		"blocks": blocks,
		"block_entities": _block_entities_to_data(world),
		"inventory": world.player_inventory.to_data(),
		"world_items": _world_items_to_data(world),
	}

	var directory_path := ProjectSettings.globalize_path(save_path.get_base_dir())
	var directory_error := DirAccess.make_dir_recursive_absolute(directory_path)
	if directory_error != OK:
		push_error("Failed to create save directory %s: %s" % [directory_path, error_string(directory_error)])
		return false

	var file := FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_error("Failed to open world save for writing %s: %s" % [save_path, error_string(FileAccess.get_open_error())])
		return false

	file.store_string(JSON.stringify(payload, "\t"))
	return true


static func load_world(world, save_path: String) -> bool:
	if not FileAccess.file_exists(save_path):
		return false

	var file := FileAccess.open(save_path, FileAccess.READ)
	if file == null:
		push_error("Failed to open world save for reading %s: %s" % [save_path, error_string(FileAccess.get_open_error())])
		return false

	var save_text := file.get_as_text()
	if save_text.strip_edges().is_empty():
		push_warning("World save is empty, regenerating starter world: %s" % save_path)
		return false

	var json := JSON.new()
	var parse_error := json.parse(save_text)
	if parse_error != OK:
		push_warning("World save is invalid, regenerating starter world %s: %s" % [save_path, json.get_error_message()])
		return false

	var parsed = json.data
	if not (parsed is Dictionary):
		push_warning("World save is not a JSON object, regenerating starter world: %s" % save_path)
		return false

	var block_records = parsed.get("blocks", [])
	if not (block_records is Array):
		push_warning("World save has no block array, regenerating starter world: %s" % save_path)
		return false

	world.clear_blocks()
	world.clear_world_items()
	for raw_block in block_records:
		if not (raw_block is Dictionary):
			continue

		var block_id := str(raw_block.get("id", ""))
		if block_id.is_empty():
			continue
		if not world.block_registry.has_block(block_id):
			push_warning("Skipping unregistered saved block: %s" % block_id)
			continue

		var properties = raw_block.get("properties", {})
		if not (properties is Dictionary):
			properties = {}

		var world_pos := Vector3i(
			int(raw_block.get("x", 0)),
			int(raw_block.get("y", 0)),
			int(raw_block.get("z", 0))
		)
		world.set_block(world_pos, BlockStateScript.new(block_id, properties))

	var block_entity_records = parsed.get("block_entities", [])
	if block_entity_records is Array:
		for raw_block_entity in block_entity_records:
			if not (raw_block_entity is Dictionary):
				continue
			var block_entity_pos := Vector3i(
				int(raw_block_entity.get("x", 0)),
				int(raw_block_entity.get("y", 0)),
				int(raw_block_entity.get("z", 0))
			)
			var block_entity = world.get_block_entity(block_entity_pos)
			if block_entity == null:
				continue
			var type_id := str(raw_block_entity.get("type", ""))
			if not type_id.is_empty() and type_id != block_entity.block_entity_type:
				push_warning("Skipping mismatched block entity save at %s: %s != %s" % [
					str(block_entity_pos),
					type_id,
					block_entity.block_entity_type,
				])
				continue
			block_entity.read(raw_block_entity.get("data", {}))

	world.player_inventory.read(parsed.get("inventory", {}), world.item_registry)

	var world_item_records = parsed.get("world_items", [])
	if world_item_records is Array:
		for raw_item in world_item_records:
			var item_record = WorldItemScript.from_data(raw_item)
			if item_record.is_empty():
				continue
			if not world.item_registry.has_item(item_record.stack.item_id):
				continue
			world.add_world_item_record(item_record)

	return true


static func _block_entities_to_data(world) -> Array:
	var records: Array = []
	for world_pos in world._block_entities.keys():
		var block_entity = world._block_entities[world_pos]
		if block_entity == null:
			continue
		records.append({
			"x": world_pos.x,
			"y": world_pos.y,
			"z": world_pos.z,
			"type": block_entity.block_entity_type,
			"data": block_entity.write(),
		})
	return records


static func _world_items_to_data(world) -> Array:
	var records: Array = []
	for item_record in world.get_world_item_records():
		if item_record == null or item_record.is_empty():
			continue
		records.append(item_record.to_data())
	return records
