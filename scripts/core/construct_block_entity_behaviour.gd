class_name ConstructBlockEntityBehaviour
extends RefCounted

var block_entity
var behaviour_type: String
var lazy_tick_rate := 10
var lazy_tick_counter := 10


func _init(type_id := "", owner = null) -> void:
	behaviour_type = type_id
	block_entity = owner


func initialize() -> void:
	pass


func tick() -> void:
	if lazy_tick_counter <= 0:
		lazy_tick_counter = lazy_tick_rate
		lazy_tick()
	lazy_tick_counter -= 1


func lazy_tick() -> void:
	pass


func read(_data) -> void:
	pass


func write() -> Dictionary:
	return {}


func on_block_changed(_new_state) -> void:
	pass


func on_neighbor_changed(_neighbor_pos: Vector3i) -> void:
	pass


func destroy() -> void:
	pass


func set_lazy_tick_rate(tick_rate: int) -> void:
	lazy_tick_rate = maxi(1, tick_rate)
	lazy_tick_counter = lazy_tick_rate
