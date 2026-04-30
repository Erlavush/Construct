class_name ConstructItemDefinition
extends RefCounted

var id: String
var display_name: String
var max_stack_size: int
var place_block_id: String
var tags: Array
var metadata: Dictionary


func _init(
	item_id := "",
	item_display_name := "",
	item_max_stack_size := 64,
	options: Dictionary = {}
) -> void:
	id = item_id
	display_name = item_display_name
	max_stack_size = maxi(1, item_max_stack_size)
	place_block_id = str(options.get("place_block_id", ""))
	tags = (options.get("tags", []) as Array).duplicate()
	metadata = options.get("metadata", {}).duplicate(true)


func can_place_block() -> bool:
	return not place_block_id.is_empty()
