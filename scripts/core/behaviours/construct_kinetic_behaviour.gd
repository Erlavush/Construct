class_name ConstructKineticBehaviour
extends ConstructBlockEntityBehaviour

var speed := 0.0
var source_pos = null
var network_id := 0
var network_dirty := false
var update_speed := true
var capacity := 0.0
var stress := 0.0
var overstressed := false
var last_stress_applied := 0.0
var last_capacity_provided := 0.0
var generated_speed := 0.0
var max_speed := 256.0
var stress_impact := 0.0
var stress_capacity := 0.0
var speed_conflict := false


func _init() -> void:
	super._init("construct:kinetic")


func configure(options: Dictionary) -> void:
	generated_speed = clampf(float(options.get("generated_speed", generated_speed)), -max_speed, max_speed)
	max_speed = absf(float(options.get("max_speed", max_speed)))
	stress_impact = maxf(0.0, float(options.get("stress_impact", stress_impact)))
	stress_capacity = maxf(0.0, float(options.get("stress_capacity", stress_capacity)))
	if max_speed <= 0.0:
		max_speed = 256.0
	generated_speed = clampf(generated_speed, -max_speed, max_speed)


func initialize() -> void:
	pass


func get_effective_speed() -> float:
	return 0.0 if overstressed else speed


func get_generated_speed() -> float:
	return clampf(generated_speed, -max_speed, max_speed)


func get_stress_impact() -> float:
	return stress_impact


func get_stress_capacity() -> float:
	return stress_capacity


func is_source() -> bool:
	return not is_zero_approx(get_generated_speed()) and stress_capacity > 0.0


func reset_network_values() -> void:
	speed = 0.0
	source_pos = null
	network_id = 0
	network_dirty = false
	capacity = 0.0
	stress = 0.0
	overstressed = false
	last_stress_applied = 0.0
	last_capacity_provided = 0.0
	speed_conflict = false


func apply_network_values(
	next_speed: float,
	next_source_pos,
	next_network_id: int,
	next_capacity: float,
	next_stress: float,
	next_overstressed: bool,
	next_speed_conflict: bool
) -> void:
	speed = clampf(next_speed, -max_speed, max_speed)
	source_pos = next_source_pos
	network_id = next_network_id
	capacity = next_capacity
	stress = next_stress
	overstressed = next_overstressed
	speed_conflict = next_speed_conflict
	network_dirty = false


func get_debug_lines() -> Array[String]:
	var source_text := "none"
	if source_pos != null:
		source_text = "%d %d %d" % [source_pos.x, source_pos.y, source_pos.z]
	return [
		"Speed: %.2f RPM" % speed,
		"Effective: %.2f RPM" % get_effective_speed(),
		"Generated: %.2f RPM" % get_generated_speed(),
		"Source: %s" % source_text,
		"Network: %d" % network_id,
		"Capacity: %.2f SU" % capacity,
		"Stress: %.2f SU" % stress,
		"Overstressed: %s" % str(overstressed),
		"Speed Conflict: %s" % str(speed_conflict),
	]


func get_debug_summary() -> String:
	return "speed=%.2f net=%d stress=%.2f/%.2f over=%s" % [
		speed,
		network_id,
		stress,
		capacity,
		str(overstressed),
	]


func read(data) -> void:
	if not (data is Dictionary):
		return
	speed = float(data.get("speed", 0.0))
	source_pos = _read_pos(data.get("source_pos", null))
	network_id = int(data.get("network_id", 0))
	network_dirty = bool(data.get("network_dirty", false))
	update_speed = bool(data.get("update_speed", true))
	capacity = float(data.get("capacity", 0.0))
	stress = float(data.get("stress", 0.0))
	overstressed = bool(data.get("overstressed", false))
	last_stress_applied = float(data.get("last_stress_applied", 0.0))
	last_capacity_provided = float(data.get("last_capacity_provided", 0.0))
	generated_speed = clampf(float(data.get("generated_speed", generated_speed)), -max_speed, max_speed)
	max_speed = absf(float(data.get("max_speed", max_speed)))
	stress_impact = maxf(0.0, float(data.get("stress_impact", stress_impact)))
	stress_capacity = maxf(0.0, float(data.get("stress_capacity", stress_capacity)))
	speed_conflict = bool(data.get("speed_conflict", false))
	_request_kinetic_rebuild()


func write() -> Dictionary:
	return {
		"speed": speed,
		"source_pos": _write_pos(source_pos),
		"network_id": network_id,
		"network_dirty": network_dirty,
		"update_speed": update_speed,
		"capacity": capacity,
		"stress": stress,
		"overstressed": overstressed,
		"last_stress_applied": last_stress_applied,
		"last_capacity_provided": last_capacity_provided,
		"generated_speed": generated_speed,
		"max_speed": max_speed,
		"stress_impact": stress_impact,
		"stress_capacity": stress_capacity,
		"speed_conflict": speed_conflict,
	}


func on_block_changed(_new_state) -> void:
	_request_kinetic_rebuild()


func on_neighbor_changed(_neighbor_pos: Vector3i) -> void:
	pass


func destroy() -> void:
	_request_kinetic_rebuild()


func _request_kinetic_rebuild() -> void:
	network_dirty = true
	if block_entity == null or block_entity.world == null:
		return
	if block_entity.world.has_method("request_kinetic_rebuild"):
		block_entity.world.request_kinetic_rebuild()


func _write_pos(pos) -> Dictionary:
	if pos == null:
		return {}
	return {
		"x": pos.x,
		"y": pos.y,
		"z": pos.z,
	}


func _read_pos(data):
	if not (data is Dictionary):
		return null
	if data.is_empty():
		return null
	return Vector3i(int(data.get("x", 0)), int(data.get("y", 0)), int(data.get("z", 0)))
