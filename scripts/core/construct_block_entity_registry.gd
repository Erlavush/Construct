class_name ConstructBlockEntityRegistry
extends RefCounted

var _types: Dictionary = {}


func register(type_id: String, block_entity_script: Script) -> void:
	if type_id.is_empty():
		push_error("Cannot register a block entity type with an empty id.")
		return
	if block_entity_script == null:
		push_error("Cannot register a null block entity script: %s" % type_id)
		return
	if _types.has(type_id):
		push_error("Block entity type already registered: %s" % type_id)
		return

	_types[type_id] = block_entity_script


func has_type(type_id: String) -> bool:
	return _types.has(type_id)


func create(type_id: String, world, world_pos: Vector3i, block_state):
	if not _types.has(type_id):
		push_warning("Cannot create unregistered block entity type: %s" % type_id)
		return null

	var block_entity = _types[type_id].new()
	if not block_entity.has_method("setup"):
		push_error("Block entity type has no setup method: %s" % type_id)
		return null

	block_entity.setup(type_id, world, world_pos, block_state)
	return block_entity


func get_registered_ids() -> Array:
	var ids := _types.keys()
	ids.sort()
	return ids
