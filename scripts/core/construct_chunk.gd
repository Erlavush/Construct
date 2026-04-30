class_name ConstructChunk
extends RefCounted

const SIZE_X := 16
const SIZE_Z := 16

var chunk_pos: Vector2i
var _blocks: Dictionary = {}


func _init(pos := Vector2i.ZERO) -> void:
	chunk_pos = pos


func set_block(local_pos: Vector3i, state) -> void:
	if not is_local_position_valid(local_pos):
		push_error("Block position is outside chunk bounds: %s" % str(local_pos))
		return

	if state == null or state.block_id.is_empty():
		_blocks.erase(local_pos)
		return

	_blocks[local_pos] = state


func get_block(local_pos: Vector3i):
	return _blocks.get(local_pos)


func is_local_position_valid(local_pos: Vector3i) -> bool:
	return local_pos.x >= 0 and local_pos.x < SIZE_X and local_pos.z >= 0 and local_pos.z < SIZE_Z


func get_block_entries() -> Array:
	var entries: Array = []
	for local_pos in _blocks.keys():
		entries.append({
			"local_pos": local_pos,
			"state": _blocks[local_pos],
		})
	return entries
