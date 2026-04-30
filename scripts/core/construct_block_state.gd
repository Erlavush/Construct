class_name ConstructBlockState
extends RefCounted

var block_id: String
var properties: Dictionary


func _init(state_block_id := "", state_properties: Dictionary = {}) -> void:
	block_id = state_block_id
	properties = state_properties.duplicate(true)


func get_property(property_name: String, default_value = null):
	return properties.get(property_name, default_value)


func with_property(property_name: String, value):
	var next_properties := properties.duplicate(true)
	next_properties[property_name] = value
	return get_script().new(block_id, next_properties)


func get_debug_text() -> String:
	if properties.is_empty():
		return block_id

	var keys := properties.keys()
	keys.sort()

	var property_text: Array[String] = []
	for key in keys:
		property_text.append("%s=%s" % [str(key), str(properties[key])])

	return "%s[%s]" % [block_id, ", ".join(property_text)]
