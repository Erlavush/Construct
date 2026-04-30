class_name ConstructMinecraftModelLoader
extends RefCounted

const DEFAULT_UV := [0.0, 0.0, 16.0, 16.0]
const DEFAULT_TEXTURE_SIZE := [16.0, 16.0]
const PRIVATE_ASSET_ROOT := "res://assets/private_temp"

var _model_cache: Dictionary = {}
var _blockstate_cache: Dictionary = {}


func get_block_model(block_id: String, state) -> Dictionary:
	var variant: Dictionary = _get_blockstate_variant(block_id, state)
	if variant.is_empty():
		return {}

	var model_id := str(variant.get("model", ""))
	if model_id.is_empty():
		return {}

	var model: Dictionary = load_model(model_id)
	if model.is_empty():
		return {}

	var resolved: Dictionary = model.duplicate(true)
	resolved["variant_rotation"] = Vector3(
		float(variant.get("x", 0.0)),
		float(variant.get("y", 0.0)),
		float(variant.get("z", 0.0))
	)
	return resolved


func load_model(model_id: String) -> Dictionary:
	if model_id.is_empty():
		return {}
	if _model_cache.has(model_id):
		return _model_cache[model_id]

	var path: String = _model_id_to_path(model_id)
	var data: Dictionary = _load_json_file(path)
	if data.is_empty():
		_model_cache[model_id] = {}
		return {}

	var parent_model: Dictionary = {}
	var parent_id := str(data.get("parent", ""))
	if not parent_id.is_empty():
		parent_model = load_model(parent_id)

	var textures: Dictionary = {}
	if parent_model.has("textures"):
		textures = parent_model["textures"].duplicate(true)
	if data.has("textures") and data["textures"] is Dictionary:
		for texture_key in data["textures"].keys():
			textures[str(texture_key)] = str(data["textures"][texture_key])

	var elements: Array = []
	if data.has("elements") and data["elements"] is Array:
		for raw_element in data["elements"]:
			var element: Dictionary = _normalize_element(raw_element)
			if not element.is_empty():
				elements.append(element)
	elif parent_model.has("elements"):
		elements = parent_model["elements"].duplicate(true)

	var texture_size: Vector2 = Vector2(16.0, 16.0)
	if parent_model.has("texture_size"):
		texture_size = parent_model["texture_size"]
	if data.has("texture_size"):
		texture_size = _array_to_vector2(data["texture_size"], texture_size)

	var model: Dictionary = {
		"id": model_id,
		"textures": textures,
		"elements": elements,
		"texture_size": texture_size,
		"variant_rotation": Vector3.ZERO,
	}
	_model_cache[model_id] = model
	return model


func resolve_texture(model: Dictionary, texture_ref: String) -> String:
	var resolved: String = texture_ref
	var textures: Dictionary = model.get("textures", {})
	var guard := 0
	while resolved.begins_with("#") and guard < 16:
		guard += 1
		var texture_key: String = resolved.substr(1)
		if not textures.has(texture_key):
			return ""
		resolved = str(textures[texture_key])

	if resolved.is_empty():
		return ""
	if resolved.begins_with("res://"):
		return resolved
	return _texture_id_to_path(resolved)


func _get_blockstate_variant(block_id: String, state) -> Dictionary:
	var data: Dictionary = _load_blockstate(block_id)
	if data.is_empty() or not data.has("variants") or not (data["variants"] is Dictionary):
		return {}

	var variants: Dictionary = data["variants"]
	var state_key: String = _state_properties_key(state)
	if variants.has(state_key):
		return _normalize_variant(variants[state_key])
	if variants.has(""):
		return _normalize_variant(variants[""])

	for variant_key in variants.keys():
		if _variant_key_matches_state(str(variant_key), state):
			return _normalize_variant(variants[variant_key])

	return {}


func _load_blockstate(block_id: String) -> Dictionary:
	if _blockstate_cache.has(block_id):
		return _blockstate_cache[block_id]

	var path: String = _blockstate_id_to_path(block_id)
	var data: Dictionary = _load_json_file(path)
	_blockstate_cache[block_id] = data
	return data


func _normalize_variant(raw_variant) -> Dictionary:
	if raw_variant is Array:
		if raw_variant.is_empty():
			return {}
		raw_variant = raw_variant[0]
	if not (raw_variant is Dictionary):
		return {}
	return raw_variant.duplicate(true)


func _normalize_element(raw_element) -> Dictionary:
	if not (raw_element is Dictionary):
		return {}

	var from_point: Vector3 = _array_to_vector3(raw_element.get("from", [0, 0, 0])) / 16.0
	var to_point: Vector3 = _array_to_vector3(raw_element.get("to", [16, 16, 16])) / 16.0
	var faces: Dictionary = {}
	if raw_element.has("faces") and raw_element["faces"] is Dictionary:
		for face_name in raw_element["faces"].keys():
			var raw_face = raw_element["faces"][face_name]
			if not (raw_face is Dictionary):
				continue
			faces[str(face_name)] = {
				"texture": str(raw_face.get("texture", "")),
				"uv": _normalize_uv(raw_face.get("uv", DEFAULT_UV)),
				"rotation": int(raw_face.get("rotation", 0)),
			}

	var rotation: Dictionary = {}
	if raw_element.has("rotation") and raw_element["rotation"] is Dictionary:
		var raw_rotation: Dictionary = raw_element["rotation"]
		rotation = {
			"origin": _array_to_vector3(raw_rotation.get("origin", [8, 8, 8])) / 16.0,
			"axis": str(raw_rotation.get("axis", "")),
			"angle": float(raw_rotation.get("angle", 0.0)),
		}

	return {
		"from": from_point,
		"to": to_point,
		"faces": faces,
		"rotation": rotation,
	}


func _normalize_uv(raw_uv) -> PackedFloat32Array:
	var values := PackedFloat32Array()
	if raw_uv is PackedFloat32Array:
		values = raw_uv
	elif raw_uv is Array:
		for value in raw_uv:
			values.append(float(value))
	if values.size() != 4:
		return _default_uv()
	return values


func _default_uv() -> PackedFloat32Array:
	return PackedFloat32Array(DEFAULT_UV)


func _array_to_vector3(raw_value) -> Vector3:
	if raw_value is Vector3:
		return raw_value
	if raw_value is Vector3i:
		return Vector3(raw_value)
	if raw_value is Array and raw_value.size() >= 3:
		return Vector3(float(raw_value[0]), float(raw_value[1]), float(raw_value[2]))
	return Vector3.ZERO


func _array_to_vector2(raw_value, fallback: Vector2 = Vector2.ZERO) -> Vector2:
	if raw_value is Vector2:
		return raw_value
	if raw_value is Vector2i:
		return Vector2(raw_value)
	if raw_value is Array and raw_value.size() >= 2:
		return Vector2(float(raw_value[0]), float(raw_value[1]))
	return fallback


func _state_properties_key(state) -> String:
	if state == null or state.properties.is_empty():
		return ""
	var keys: Array = state.properties.keys()
	keys.sort()
	var parts: Array[String] = []
	for key in keys:
		parts.append("%s=%s" % [str(key), str(state.properties[key])])
	return ",".join(parts)


func _variant_key_matches_state(variant_key: String, state) -> bool:
	if state == null:
		return variant_key.is_empty()
	if variant_key.is_empty():
		return state.properties.is_empty()
	for part in variant_key.split(",", false):
		var pair: PackedStringArray = part.split("=", false)
		if pair.size() != 2:
			return false
		if str(state.properties.get(pair[0], "")) != pair[1]:
			return false
	return true


func _load_json_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_warning("Failed to read JSON file %s: %s" % [path, error_string(FileAccess.get_open_error())])
		return {}

	var json := JSON.new()
	var parse_error: Error = json.parse(file.get_as_text())
	if parse_error != OK:
		push_warning("Failed to parse JSON file %s: %s" % [path, json.get_error_message()])
		return {}
	if not (json.data is Dictionary):
		push_warning("JSON file is not an object: %s" % path)
		return {}
	return json.data


func _model_id_to_path(model_id: String) -> String:
	var parts: Dictionary = _split_resource_id(model_id)
	return _find_asset_file("models", str(parts["namespace"]), str(parts["path"]), "json")


func _blockstate_id_to_path(block_id: String) -> String:
	var parts: Dictionary = _split_resource_id(block_id)
	return _find_asset_file("blockstates", str(parts["namespace"]), str(parts["path"]), "json")


func _texture_id_to_path(texture_id: String) -> String:
	var parts: Dictionary = _split_resource_id(texture_id)
	var resource_namespace: String = str(parts["namespace"])
	var resource_path: String = str(parts["path"])
	var namespaced_path: String = _find_asset_file("textures", resource_namespace, resource_path, "png")
	if not namespaced_path.is_empty():
		return namespaced_path

	var path_parts: PackedStringArray = resource_path.split("/", false)
	var fallback_name: String = path_parts[path_parts.size() - 1] if not path_parts.is_empty() else resource_path
	var fallback_path := "res://assets/textures/blocks/%s.png" % fallback_name
	if _asset_file_exists(fallback_path, "Texture2D"):
		return fallback_path
	return ""


func _find_asset_file(kind: String, resource_namespace: String, resource_path: String, extension: String) -> String:
	var primary_path := "res://assets/%s/%s/%s.%s" % [kind, resource_namespace, resource_path, extension]
	if _asset_file_exists(primary_path, _asset_type_for_extension(extension)):
		return primary_path

	var private_path := "%s/%s/%s/%s.%s" % [PRIVATE_ASSET_ROOT, kind, resource_namespace, resource_path, extension]
	if _asset_file_exists(private_path, _asset_type_for_extension(extension)):
		return private_path

	return ""


func _asset_file_exists(path: String, resource_type: String) -> bool:
	if FileAccess.file_exists(path):
		return true
	return not resource_type.is_empty() and ResourceLoader.exists(path, resource_type)


func _asset_type_for_extension(extension: String) -> String:
	match extension:
		"png":
			return "Texture2D"
		_:
			return ""


func _split_resource_id(resource_id: String) -> Dictionary:
	var resource_namespace := "minecraft"
	var resource_path := resource_id
	if resource_id.contains(":"):
		var pieces: PackedStringArray = resource_id.split(":", true, 1)
		resource_namespace = pieces[0]
		resource_path = pieces[1]
	return {
		"namespace": resource_namespace,
		"path": resource_path,
	}
