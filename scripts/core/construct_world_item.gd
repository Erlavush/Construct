class_name ConstructWorldItem
extends RefCounted

const ItemStackScript = preload("res://scripts/core/construct_item_stack.gd")

var id := 0
var position := Vector3.ZERO
var stack


func _init(item_record_id := 0, item_position := Vector3.ZERO, item_stack = null) -> void:
	id = item_record_id
	position = item_position
	stack = item_stack.copy() if item_stack != null else ItemStackScript.new()


func is_empty() -> bool:
	return stack == null or stack.is_empty()


func to_data() -> Dictionary:
	return {
		"id": id,
		"x": position.x,
		"y": position.y,
		"z": position.z,
		"stack": stack.to_data() if stack != null else {},
	}


static func from_data(data):
	var world_item_script = load("res://scripts/core/construct_world_item.gd")
	if not (data is Dictionary):
		return world_item_script.new()
	var item_stack = ItemStackScript.from_data(data.get("stack", {}))
	return world_item_script.new(
		int(data.get("id", 0)),
		Vector3(
			float(data.get("x", 0.0)),
			float(data.get("y", 0.0)),
			float(data.get("z", 0.0))
		),
		item_stack
	)
