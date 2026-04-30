class_name ConstructBlockDefinition
extends RefCounted

const BlockStateScript = preload("res://scripts/core/construct_block_state.gd")

var id: String
var display_name: String
var render_model: String
var is_solid: bool
var face_textures: Dictionary
var default_properties: Dictionary
var state_property_schema: Dictionary
var collision_shape: Array
var outline_shape: Array
var drops: Array
var tool_requirements: Dictionary
var replaceable: bool
var placement_metadata: Dictionary
var block_entity_type: String
var item_id: String
var is_full_cube: bool


func _init(
	block_id: String,
	block_display_name: String,
	block_render_model := "cube",
	block_is_solid := true,
	block_face_textures: Dictionary = {},
	options: Dictionary = {}
) -> void:
	id = block_id
	display_name = block_display_name
	render_model = block_render_model
	is_solid = block_is_solid
	face_textures = block_face_textures.duplicate(true)
	default_properties = options.get("default_properties", {}).duplicate(true)
	state_property_schema = options.get("state_properties", {}).duplicate(true)
	collision_shape = _normalize_shape(options.get("collision_shape", [make_box()]))
	outline_shape = _normalize_shape(options.get("outline_shape", collision_shape))
	drops = (options.get("drops", []) as Array).duplicate(true)
	tool_requirements = options.get("tool_requirements", {}).duplicate(true)
	replaceable = bool(options.get("replaceable", false))
	placement_metadata = options.get("placement_metadata", {}).duplicate(true)
	block_entity_type = str(options.get("block_entity_type", ""))
	item_id = str(options.get("item_id", block_id))
	is_full_cube = bool(options.get("is_full_cube", _is_default_full_cube(block_is_solid, block_render_model)))


func get_default_state():
	return BlockStateScript.new(id, default_properties)


func normalize_state(state):
	if state == null:
		return get_default_state()

	var next_properties := default_properties.duplicate(true)
	for key in state.properties.keys():
		next_properties[key] = state.properties[key]
	return BlockStateScript.new(id, next_properties)


func is_valid_state(state) -> bool:
	if state == null or state.block_id != id:
		return false

	for property_name in state.properties.keys():
		if not state_property_schema.has(property_name):
			continue
		var allowed_values = state_property_schema[property_name]
		if allowed_values is Array and not (state.properties[property_name] in allowed_values):
			return false

	for property_name in default_properties.keys():
		if not state.properties.has(property_name):
			return false

	return true


func get_texture_for_face(direction: Vector3i) -> String:
	var face_name := _get_face_name(direction)
	if face_textures.has(face_name):
		return str(face_textures[face_name])

	if direction.y == 0 and face_textures.has("side"):
		return str(face_textures["side"])

	if face_textures.has("all"):
		return str(face_textures["all"])

	return ""


func get_collision_boxes(_state = null) -> Array:
	return collision_shape.duplicate(true)


func get_outline_boxes(_state = null) -> Array:
	return outline_shape.duplicate(true)


func get_drops(_state = null) -> Array:
	return drops.duplicate(true)


func get_item_id() -> String:
	return item_id


static func make_box(min_corner := Vector3.ZERO, max_corner := Vector3.ONE) -> Dictionary:
	return {
		"min": min_corner,
		"max": max_corner,
	}


static func _get_face_name(direction: Vector3i) -> String:
	match direction:
		Vector3i(0, 1, 0):
			return "top"
		Vector3i(0, -1, 0):
			return "bottom"
		Vector3i(1, 0, 0):
			return "east"
		Vector3i(-1, 0, 0):
			return "west"
		Vector3i(0, 0, 1):
			return "south"
		Vector3i(0, 0, -1):
			return "north"

	return "all"


static func _normalize_shape(raw_shape) -> Array:
	var boxes: Array = []
	if raw_shape is Dictionary:
		raw_shape = [raw_shape]
	if not (raw_shape is Array):
		raw_shape = [make_box()]

	for raw_box in raw_shape:
		if not (raw_box is Dictionary):
			continue
		var min_corner = raw_box.get("min", Vector3.ZERO)
		var max_corner = raw_box.get("max", Vector3.ONE)
		if min_corner is Vector3i:
			min_corner = Vector3(min_corner)
		if max_corner is Vector3i:
			max_corner = Vector3(max_corner)
		if not (min_corner is Vector3) or not (max_corner is Vector3):
			continue
		boxes.append(make_box(min_corner, max_corner))

	if boxes.is_empty():
		boxes.append(make_box())

	return boxes


static func _is_default_full_cube(block_is_solid: bool, block_render_model: String) -> bool:
	# Only standard solid cubes should cull neighboring faces.
	# Partial-shape blocks (shafts, cogwheels, etc.) shouldn't.
	if not block_is_solid:
		return false
	match block_render_model:
		"cube", "minecraft_grass_block", "minecraft_dirt", "minecraft_stone":
			return true
	# If the render model contains a namespace prefix (like create_shaft), it's probably not a full cube
	return not block_render_model.contains("_") or block_render_model.begins_with("minecraft_")
