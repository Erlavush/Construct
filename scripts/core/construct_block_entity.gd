class_name ConstructBlockEntity
extends RefCounted

var block_entity_type: String
var world
var world_pos := Vector3i.ZERO
var block_state
var initialized := false
var lazy_tick_rate := 10
var lazy_tick_counter := 0

var _behaviours: Array = []
var _behaviours_by_type: Dictionary = {}


func setup(type_id: String, owner_world, owner_pos: Vector3i, owner_state) -> void:
	block_entity_type = type_id
	world = owner_world
	world_pos = owner_pos
	block_state = owner_state
	initialized = false
	lazy_tick_counter = 0

	var behaviours: Array = []
	add_behaviours(behaviours)
	for behaviour in behaviours:
		add_behaviour(behaviour)


func add_behaviours(_behaviours_out: Array) -> void:
	pass


func add_behaviour(behaviour) -> void:
	if behaviour == null:
		return
	behaviour.block_entity = self
	_behaviours.append(behaviour)
	if not behaviour.behaviour_type.is_empty():
		_behaviours_by_type[behaviour.behaviour_type] = behaviour


func get_behaviour(behaviour_type: String):
	return _behaviours_by_type.get(behaviour_type)


func get_behaviours() -> Array:
	return _behaviours.duplicate()


func initialize() -> void:
	for behaviour in _behaviours:
		behaviour.initialize()
	lazy_tick()


func tick() -> void:
	if not initialized:
		initialize()
		initialized = true

	if lazy_tick_counter <= 0:
		lazy_tick_counter = lazy_tick_rate
		lazy_tick()
	lazy_tick_counter -= 1

	for behaviour in _behaviours:
		behaviour.tick()


func lazy_tick() -> void:
	pass


func read(data) -> void:
	if not (data is Dictionary):
		return
	var behaviour_data = data.get("behaviours", {})
	if behaviour_data is Dictionary:
		for behaviour_type in behaviour_data.keys():
			var behaviour = get_behaviour(str(behaviour_type))
			if behaviour != null:
				behaviour.read(behaviour_data[behaviour_type])


func write() -> Dictionary:
	var behaviour_data := {}
	for behaviour in _behaviours:
		if behaviour.behaviour_type.is_empty():
			continue
		behaviour_data[behaviour.behaviour_type] = behaviour.write()
	return {
		"behaviours": behaviour_data,
	}


func on_block_state_changed(new_state) -> void:
	block_state = new_state
	for behaviour in _behaviours:
		if behaviour.has_method("on_block_changed"):
			behaviour.on_block_changed(new_state)


func on_neighbor_changed(neighbor_pos: Vector3i) -> void:
	for behaviour in _behaviours:
		behaviour.on_neighbor_changed(neighbor_pos)


func destroy() -> void:
	for behaviour in _behaviours:
		behaviour.destroy()
		behaviour.block_entity = null
	_behaviours.clear()
	_behaviours_by_type.clear()
	world = null
	block_state = null


func get_debug_text() -> String:
	return block_entity_type
