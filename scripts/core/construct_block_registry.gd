class_name ConstructBlockRegistry
extends RefCounted

var _blocks: Dictionary = {}


func register(definition) -> void:
	if definition == null:
		push_error("Cannot register a null block definition.")
		return
	if definition.id.is_empty():
		push_error("Cannot register a block definition with an empty id.")
		return
	if _blocks.has(definition.id):
		push_error("Block id already registered: %s" % definition.id)
		return

	_blocks[definition.id] = definition


func has_block(block_id: String) -> bool:
	return _blocks.has(block_id)


func get_block(block_id: String):
	return _blocks.get(block_id)


func get_registered_ids() -> Array:
	var ids := _blocks.keys()
	ids.sort()
	return ids
