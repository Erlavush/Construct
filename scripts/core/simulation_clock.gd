class_name ConstructSimulationClock
extends Node

signal simulation_tick(tick_number: int)

const TICKS_PER_SECOND := 20
const SECONDS_PER_TICK := 1.0 / float(TICKS_PER_SECOND)
const DAY_LENGTH_TICKS := 24000

var tick_number := 0
var running := true
var max_ticks_per_frame := 8

var _accumulator := 0.0


func _process(delta: float) -> void:
	if not running:
		return

	_accumulator += delta
	var ticks_this_frame := 0

	while _accumulator >= SECONDS_PER_TICK and ticks_this_frame < max_ticks_per_frame:
		_accumulator -= SECONDS_PER_TICK
		tick_number += 1
		ticks_this_frame += 1
		simulation_tick.emit(tick_number)

	if ticks_this_frame == max_ticks_per_frame:
		_accumulator = minf(_accumulator, SECONDS_PER_TICK)


func get_day_time() -> int:
	return tick_number % DAY_LENGTH_TICKS
