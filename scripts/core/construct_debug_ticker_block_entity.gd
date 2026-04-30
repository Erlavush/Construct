class_name ConstructDebugTickerBlockEntity
extends ConstructBlockEntity

const DebugDisplayBehaviourScript = preload("res://scripts/core/behaviours/construct_debug_display_behaviour.gd")

var tick_counter := 0
var lazy_tick_counter_total := 0
var neighbor_change_count := 0


func add_behaviours(behaviours: Array) -> void:
	behaviours.append(DebugDisplayBehaviourScript.new())


func tick() -> void:
	super.tick()
	tick_counter += 1
	_update_display()


func lazy_tick() -> void:
	lazy_tick_counter_total += 1


func on_neighbor_changed(neighbor_pos: Vector3i) -> void:
	neighbor_change_count += 1
	super.on_neighbor_changed(neighbor_pos)
	_update_display()


func read(data) -> void:
	if data is Dictionary:
		tick_counter = int(data.get("tick_counter", 0))
		lazy_tick_counter_total = int(data.get("lazy_tick_counter_total", 0))
		neighbor_change_count = int(data.get("neighbor_change_count", 0))
	super.read(data)
	_update_display()


func write() -> Dictionary:
	var data := super.write()
	data["tick_counter"] = tick_counter
	data["lazy_tick_counter_total"] = lazy_tick_counter_total
	data["neighbor_change_count"] = neighbor_change_count
	return data


func get_debug_text() -> String:
	return "ticks=%d lazy=%d neighbors=%d" % [
		tick_counter,
		lazy_tick_counter_total,
		neighbor_change_count,
	]


func _update_display() -> void:
	var display = get_behaviour("construct:debug_display")
	if display == null:
		return
	display.set_lines([
		"Ticks: %d" % tick_counter,
		"Lazy: %d" % lazy_tick_counter_total,
		"Neighbors: %d" % neighbor_change_count,
	])
