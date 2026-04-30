class_name ConstructKineticNetwork
extends RefCounted

const EPSILON := 0.0001

var id := 0
var source_positions: Array[Vector3i] = []
var member_positions: Array[Vector3i] = []
var capacity := 0.0
var stress := 0.0
var overstressed := false
var speed_conflict := false
var max_speed_exceeded := false


func _init(network_id := 0) -> void:
	id = network_id


func add_member(world_pos: Vector3i, kinetic, member_speed: float) -> void:
	member_positions.append(world_pos)
	kinetic.last_stress_applied = kinetic.get_stress_impact()
	stress += kinetic.last_stress_applied * absf(member_speed)

	if kinetic.is_source():
		source_positions.append(world_pos)
		kinetic.last_capacity_provided = kinetic.get_stress_capacity()
		capacity += kinetic.last_capacity_provided * absf(kinetic.get_generated_speed())


func finalize() -> void:
	overstressed = speed_conflict or max_speed_exceeded or stress > capacity + EPSILON


func get_debug_text() -> String:
	return "id=%d members=%d sources=%d stress=%.2f/%.2f over=%s conflict=%s" % [
		id,
		member_positions.size(),
		source_positions.size(),
		stress,
		capacity,
		str(overstressed),
		str(speed_conflict),
	]
