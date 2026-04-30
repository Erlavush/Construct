class_name ConstructRotationPropagator
extends RefCounted

const DirectionScript = preload("res://scripts/core/construct_direction.gd")
const KineticNetworkScript = preload("res://scripts/core/construct_kinetic_network.gd")

const BEHAVIOUR_TYPE := "construct:kinetic"
const MAX_SPEED := 256.0
const EPSILON := 0.0001


static func rebuild(world) -> Dictionary:
	var kinetic_entries: Dictionary = _collect_kinetic_entries(world)
	for entry in kinetic_entries.values():
		var kinetic = entry["kinetic"]
		kinetic.reset_network_values()

	var networks: Dictionary = {}
	var visited: Dictionary = {}
	var next_network_id := 1

	for start_pos in kinetic_entries.keys():
		if visited.has(start_pos):
			continue

		var component_positions: Array = _collect_component(world, kinetic_entries, start_pos)
		for component_pos in component_positions:
			visited[component_pos] = true

		var source_positions: Array = _get_source_positions(kinetic_entries, component_positions)
		if source_positions.is_empty():
			continue

		var assigned_speeds: Dictionary = {}
		var source_directions: Dictionary = {}
		var network = KineticNetworkScript.new(next_network_id)
		next_network_id += 1

		var primary_source_pos: Vector3i = source_positions[0]
		var primary_source = kinetic_entries[primary_source_pos]["kinetic"]
		assigned_speeds[primary_source_pos] = primary_source.get_generated_speed()
		source_directions[primary_source_pos] = Vector3i.ZERO
		_propagate_component_speeds(world, kinetic_entries, primary_source_pos, assigned_speeds, source_directions, network)

		for source_pos in source_positions:
			var source = kinetic_entries[source_pos]["kinetic"]
			var assigned_speed := float(assigned_speeds.get(source_pos, 0.0))
			if absf(assigned_speed - source.get_generated_speed()) > EPSILON:
				network.speed_conflict = true

		for component_pos in component_positions:
			var kinetic = kinetic_entries[component_pos]["kinetic"]
			var member_speed := float(assigned_speeds.get(component_pos, 0.0))
			if absf(member_speed) > MAX_SPEED + EPSILON:
				network.max_speed_exceeded = true
			network.add_member(component_pos, kinetic, member_speed)

		network.finalize()

		for component_pos in component_positions:
			var kinetic = kinetic_entries[component_pos]["kinetic"]
			var member_speed := float(assigned_speeds.get(component_pos, 0.0))
			var source_pos = null
			if source_directions.has(component_pos):
				var source_direction: Vector3i = source_directions[component_pos]
				if source_direction != Vector3i.ZERO:
					source_pos = component_pos + source_direction
			if kinetic.is_source():
				source_pos = component_pos
			kinetic.apply_network_values(
				member_speed,
				source_pos,
				network.id,
				network.capacity,
				network.stress,
				network.overstressed,
				network.speed_conflict
			)

		networks[network.id] = network

	return networks


static func _collect_kinetic_entries(world) -> Dictionary:
	var entries: Dictionary = {}
	for world_pos in world._block_entities.keys():
		var block_entity = world._block_entities[world_pos]
		if block_entity == null:
			continue
		var kinetic = block_entity.get_behaviour(BEHAVIOUR_TYPE)
		if kinetic == null:
			continue
		entries[world_pos] = {
			"world_pos": world_pos,
			"block_entity": block_entity,
			"state": block_entity.block_state,
			"kinetic": kinetic,
		}
	return entries


static func _collect_component(world, kinetic_entries: Dictionary, start_pos: Vector3i) -> Array:
	var component_positions: Array = []
	var seen: Dictionary = {}
	var queue: Array[Vector3i] = [start_pos]
	seen[start_pos] = true

	var queue_index := 0
	while queue_index < queue.size():
		var current_pos: Vector3i = queue[queue_index]
		queue_index += 1
		component_positions.append(current_pos)

		for neighbour_pos in _get_connected_neighbour_positions(world, kinetic_entries, current_pos, {}, {}):
			if seen.has(neighbour_pos):
				continue
			seen[neighbour_pos] = true
			queue.append(neighbour_pos)

	return component_positions


static func _get_source_positions(kinetic_entries: Dictionary, component_positions: Array) -> Array:
	var source_positions: Array = []
	for component_pos in component_positions:
		var kinetic = kinetic_entries[component_pos]["kinetic"]
		if kinetic.is_source():
			source_positions.append(component_pos)
	return source_positions


static func _propagate_component_speeds(
	world,
	kinetic_entries: Dictionary,
	start_pos: Vector3i,
	assigned_speeds: Dictionary,
	source_directions: Dictionary,
	network
) -> void:
	var queue: Array[Vector3i] = [start_pos]
	var queue_index := 0

	while queue_index < queue.size():
		var current_pos: Vector3i = queue[queue_index]
		queue_index += 1
		var current_speed := float(assigned_speeds[current_pos])

		for neighbour_pos in _get_connected_neighbour_positions(world, kinetic_entries, current_pos, assigned_speeds, source_directions):
			var modifier := _get_rotation_speed_modifier(
				kinetic_entries,
				current_pos,
				neighbour_pos,
				source_directions
			)
			if is_zero_approx(modifier):
				continue

			var conveyed_speed := current_speed * modifier
			if assigned_speeds.has(neighbour_pos):
				if absf(float(assigned_speeds[neighbour_pos]) - conveyed_speed) > EPSILON:
					network.speed_conflict = true
				continue

			assigned_speeds[neighbour_pos] = conveyed_speed
			source_directions[neighbour_pos] = current_pos - neighbour_pos
			queue.append(neighbour_pos)


static func _get_connected_neighbour_positions(
	_world,
	kinetic_entries: Dictionary,
	current_pos: Vector3i,
	_assigned_speeds: Dictionary,
	source_directions: Dictionary
) -> Array[Vector3i]:
	var neighbours: Array[Vector3i] = []
	var current_state = kinetic_entries[current_pos]["state"]
	for neighbour_pos in _get_potential_neighbour_positions(current_pos, current_state):
		if not kinetic_entries.has(neighbour_pos):
			continue
		var forward_modifier := _get_rotation_speed_modifier(kinetic_entries, current_pos, neighbour_pos, source_directions)
		var reverse_modifier := _get_rotation_speed_modifier(kinetic_entries, neighbour_pos, current_pos, source_directions)
		if is_zero_approx(forward_modifier) and is_zero_approx(reverse_modifier):
			continue
		if not neighbour_pos in neighbours:
			neighbours.append(neighbour_pos)
	return neighbours


static func _get_potential_neighbour_positions(world_pos: Vector3i, state) -> Array[Vector3i]:
	var positions: Array[Vector3i] = []
	for direction in DirectionScript.ALL:
		positions.append(world_pos + direction)

	if state == null or not _is_cog(state):
		return positions

	var axis := _get_rotation_axis(state)
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				var offset := Vector3i(x, y, z)
				if offset == Vector3i.ZERO:
					continue
				if _distance_squared(offset) != 2:
					continue
				if _is_small_cog(state) and _axis_component(offset, axis) != 0:
					continue
				positions.append(world_pos + offset)

	return positions


static func _get_rotation_speed_modifier(
	kinetic_entries: Dictionary,
	from_pos: Vector3i,
	to_pos: Vector3i,
	source_directions: Dictionary
) -> float:
	var state_from = kinetic_entries[from_pos]["state"]
	var state_to = kinetic_entries[to_pos]["state"]
	if state_from == null or state_to == null:
		return 0.0

	var diff := to_pos - from_pos
	var direction := _nearest_direction(diff)
	var aligned_axes := _is_axis_aligned(diff)
	var connected_by_axis := aligned_axes \
		and _has_shaft_towards(state_from, direction) \
		and _has_shaft_towards(state_to, -direction)

	if connected_by_axis:
		var from_source_direction: Vector3i = source_directions.get(from_pos, Vector3i.ZERO)
		var to_source_direction := from_pos - to_pos
		var from_modifier := _get_axis_modifier(state_from, direction, from_source_direction)
		var to_modifier := _get_axis_modifier(state_to, -direction, to_source_direction)
		if is_zero_approx(to_modifier):
			return 0.0
		return from_modifier * (1.0 / to_modifier)

	if _is_large_to_large_gear(state_from, state_to, diff):
		var source_axis := _get_rotation_axis(state_from)
		var target_axis := _get_rotation_axis(state_to)
		var source_axis_diff := _axis_component(diff, source_axis)
		var target_axis_diff := _axis_component(diff, target_axis)
		return -1.0 if (source_axis_diff > 0) != (target_axis_diff > 0) else 1.0

	if _is_large_cog(state_from) and _is_small_cog(state_to):
		if _is_large_to_small_cog(state_from, state_to, diff):
			return -2.0

	if _is_large_cog(state_to) and _is_small_cog(state_from):
		if _is_large_to_small_cog(state_to, state_from, -diff):
			return -0.5

	if _is_small_cog(state_from) and _is_small_cog(state_to):
		if _manhattan_distance(diff) != 1:
			return 0.0
		if direction == Vector3i.ZERO:
			return 0.0
		if DirectionScript.get_axis(direction) == _get_rotation_axis(state_from):
			return 0.0
		if _get_rotation_axis(state_from) == _get_rotation_axis(state_to):
			return -1.0

	return 0.0


static func _get_axis_modifier(state, direction: Vector3i, source_direction: Vector3i) -> float:
	if state == null or state.block_id != "create:gearbox" or source_direction == Vector3i.ZERO:
		return 1.0
	if DirectionScript.get_axis(direction) == DirectionScript.get_axis(source_direction):
		return 1.0 if direction == source_direction else -1.0
	return -1.0 if _axis_direction_sign(direction) == _axis_direction_sign(source_direction) else 1.0


static func _has_shaft_towards(state, face: Vector3i) -> bool:
	if state == null or face == Vector3i.ZERO:
		return false
	match state.block_id:
		"create:shaft", "create:cogwheel", "create:large_cogwheel":
			return DirectionScript.get_axis(face) == str(state.properties.get("axis", "y"))
		"create:gearbox":
			return DirectionScript.get_axis(face) != str(state.properties.get("axis", "y"))
		"create:creative_motor":
			return face == DirectionScript.from_name(str(state.properties.get("facing", "south")))
		"create:millstone":
			return face == DirectionScript.DOWN
		"create:mechanical_press":
			return DirectionScript.get_axis(face) == DirectionScript.get_axis(
				DirectionScript.from_name(str(state.properties.get("facing", "north")))
			)
	return false


static func _get_rotation_axis(state) -> String:
	if state == null:
		return ""
	match state.block_id:
		"create:shaft", "create:cogwheel", "create:large_cogwheel", "create:gearbox":
			return str(state.properties.get("axis", "y"))
		"create:creative_motor", "create:mechanical_press":
			return DirectionScript.get_axis(DirectionScript.from_name(str(state.properties.get("facing", "south"))))
		"create:millstone":
			return "y"
	return ""


static func _is_large_to_large_gear(state_from, state_to, diff: Vector3i) -> bool:
	if not _is_large_cog(state_from) or not _is_large_cog(state_to):
		return false
	var from_axis := _get_rotation_axis(state_from)
	var to_axis := _get_rotation_axis(state_to)
	if from_axis == to_axis:
		return false
	for axis in DirectionScript.AXES:
		var axis_diff := _axis_component(diff, axis)
		if axis == from_axis or axis == to_axis:
			if axis_diff == 0:
				return false
		elif axis_diff != 0:
			return false
	return true


static func _is_large_to_small_cog(large_state, small_state, diff: Vector3i) -> bool:
	var axis := _get_rotation_axis(large_state)
	if axis != _get_rotation_axis(small_state):
		return false
	if _axis_component(diff, axis) != 0:
		return false
	for check_axis in DirectionScript.AXES:
		if check_axis == axis:
			continue
		if abs(_axis_component(diff, check_axis)) != 1:
			return false
	return true


static func _is_cog(state) -> bool:
	return _is_small_cog(state) or _is_large_cog(state)


static func _is_small_cog(state) -> bool:
	return state != null and state.block_id == "create:cogwheel"


static func _is_large_cog(state) -> bool:
	return state != null and state.block_id == "create:large_cogwheel"


static func _is_axis_aligned(diff: Vector3i) -> bool:
	return _manhattan_distance(diff) == 1


static func _nearest_direction(diff: Vector3i) -> Vector3i:
	if abs(diff.x) >= abs(diff.y) and abs(diff.x) >= abs(diff.z) and diff.x != 0:
		return Vector3i(signi(diff.x), 0, 0)
	if abs(diff.y) >= abs(diff.x) and abs(diff.y) >= abs(diff.z) and diff.y != 0:
		return Vector3i(0, signi(diff.y), 0)
	if diff.z != 0:
		return Vector3i(0, 0, signi(diff.z))
	return Vector3i.ZERO


static func _axis_component(value: Vector3i, axis: String) -> int:
	match axis:
		"x":
			return value.x
		"y":
			return value.y
		"z":
			return value.z
	return 0


static func _axis_direction_sign(direction: Vector3i) -> int:
	if direction.x != 0:
		return signi(direction.x)
	if direction.y != 0:
		return signi(direction.y)
	if direction.z != 0:
		return signi(direction.z)
	return 0


static func _manhattan_distance(value: Vector3i) -> int:
	return absi(value.x) + absi(value.y) + absi(value.z)


static func _distance_squared(value: Vector3i) -> int:
	return value.x * value.x + value.y * value.y + value.z * value.z
