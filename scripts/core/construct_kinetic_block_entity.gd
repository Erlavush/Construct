class_name ConstructKineticBlockEntity
extends ConstructBlockEntity

const DebugDisplayBehaviourScript = preload("res://scripts/core/behaviours/construct_debug_display_behaviour.gd")
const DirectionScript = preload("res://scripts/core/construct_direction.gd")
const KineticBehaviourScript = preload("res://scripts/core/behaviours/construct_kinetic_behaviour.gd")

var _kinetic
var _debug_display


func add_behaviours(behaviours_out: Array) -> void:
	_kinetic = KineticBehaviourScript.new()
	_kinetic.configure(_get_kinetic_options(block_state))
	behaviours_out.append(_kinetic)

	_debug_display = DebugDisplayBehaviourScript.new()
	behaviours_out.append(_debug_display)


func lazy_tick() -> void:
	_update_debug_lines()


func on_block_state_changed(new_state) -> void:
	super.on_block_state_changed(new_state)
	if _kinetic != null:
		_kinetic.configure(_get_kinetic_options(new_state))
		if world != null and world.has_method("request_kinetic_rebuild"):
			world.request_kinetic_rebuild()
	_update_debug_lines()


func get_debug_text() -> String:
	if _kinetic == null:
		return block_entity_type
	return "%s %s" % [block_state.block_id, _kinetic.get_debug_summary()]


func _update_debug_lines() -> void:
	if _debug_display == null or _kinetic == null:
		return
	var lines: Array[String] = [
		"Block: %s" % block_state.get_debug_text(),
	]
	lines.append_array(_kinetic.get_debug_lines())
	_debug_display.set_lines(lines)


func _get_kinetic_options(state) -> Dictionary:
	if state == null:
		return {}
	match state.block_id:
		"create:creative_motor":
			return {
				"generated_speed": _get_signed_generated_speed(state, 16.0),
				"max_speed": 256.0,
				"stress_capacity": 16384.0,
				"stress_impact": 0.0,
			}
		"create:millstone":
			return {
				"max_speed": 256.0,
				"stress_impact": 4.0,
			}
		"create:mechanical_press":
			return {
				"max_speed": 256.0,
				"stress_impact": 8.0,
			}
		_:
			return {
				"max_speed": 256.0,
				"stress_impact": 0.0,
			}


func _get_signed_generated_speed(state, base_speed: float) -> float:
	var facing := DirectionScript.from_name(str(state.properties.get("facing", "south")))
	var axis_sign := 1.0
	if facing.x < 0 or facing.y < 0 or facing.z < 0:
		axis_sign = -1.0
	return base_speed * axis_sign
