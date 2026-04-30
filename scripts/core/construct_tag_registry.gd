class_name ConstructTagRegistry
extends RefCounted

var _tags: Dictionary = {}


func add(tag_id: String, entry_id: String) -> void:
	if tag_id.is_empty() or entry_id.is_empty():
		return
	if not _tags.has(tag_id):
		_tags[tag_id] = []
	if not entry_id in _tags[tag_id]:
		_tags[tag_id].append(entry_id)


func add_many(tag_id: String, entry_ids: Array) -> void:
	for entry_id in entry_ids:
		add(tag_id, str(entry_id))


func has_tag(tag_id: String) -> bool:
	return _tags.has(tag_id)


func has_entry(tag_id: String, entry_id: String) -> bool:
	return _tags.has(tag_id) and entry_id in _tags[tag_id]


func get_entries(tag_id: String) -> Array:
	if not _tags.has(tag_id):
		return []
	return _tags[tag_id].duplicate()


func get_registered_tags() -> Array:
	var ids := _tags.keys()
	ids.sort()
	return ids


func clear() -> void:
	_tags.clear()
