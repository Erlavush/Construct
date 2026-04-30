class_name ConstructItemRegistry
extends RefCounted

var _items: Dictionary = {}


func register(definition) -> void:
	if definition == null:
		push_error("Cannot register a null item definition.")
		return
	if definition.id.is_empty():
		push_error("Cannot register an item definition with an empty id.")
		return
	if _items.has(definition.id):
		push_error("Item id already registered: %s" % definition.id)
		return

	_items[definition.id] = definition


func has_item(item_id: String) -> bool:
	return _items.has(item_id)


func get_item(item_id: String):
	return _items.get(item_id)


func get_registered_ids() -> Array:
	var ids := _items.keys()
	ids.sort()
	return ids
