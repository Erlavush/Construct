class_name ConstructItemStack
extends RefCounted

var item_id: String
var count: int
var components: Dictionary


func _init(stack_item_id := "", stack_count := 0, stack_components: Dictionary = {}) -> void:
	item_id = stack_item_id
	count = maxi(0, stack_count)
	components = stack_components.duplicate(true)
	if item_id.is_empty():
		count = 0


func is_empty() -> bool:
	return item_id.is_empty() or count <= 0


func copy(amount := -1):
	var copied_count := count if amount < 0 else amount
	return get_script().new(item_id, copied_count, components)


func can_stack_with(other) -> bool:
	if other == null:
		return false
	if is_empty() or other.is_empty():
		return false
	return item_id == other.item_id and components == other.components


func get_max_stack_size(item_registry) -> int:
	if item_registry == null:
		return 64
	var definition = item_registry.get_item(item_id)
	if definition == null:
		return 64
	return definition.max_stack_size


func split(amount: int):
	if amount <= 0 or is_empty():
		return get_script().new()
	var taken := mini(amount, count)
	count -= taken
	return get_script().new(item_id, taken, components)


func to_data() -> Dictionary:
	if is_empty():
		return {}
	return {
		"id": item_id,
		"count": count,
		"components": components.duplicate(true),
	}


static func from_data(data):
	var item_stack_script = load("res://scripts/core/construct_item_stack.gd")
	if not (data is Dictionary):
		return item_stack_script.new()
	var loaded_item_id := str(data.get("id", ""))
	var loaded_count := int(data.get("count", 0))
	var loaded_components = data.get("components", {})
	if not (loaded_components is Dictionary):
		loaded_components = {}
	return item_stack_script.new(loaded_item_id, loaded_count, loaded_components)
