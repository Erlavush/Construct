class_name ConstructDirection
extends RefCounted

const NORTH := Vector3i(0, 0, -1)
const SOUTH := Vector3i(0, 0, 1)
const EAST := Vector3i(1, 0, 0)
const WEST := Vector3i(-1, 0, 0)
const UP := Vector3i(0, 1, 0)
const DOWN := Vector3i(0, -1, 0)

const AXIS_X := "x"
const AXIS_Y := "y"
const AXIS_Z := "z"

const HORIZONTAL := [NORTH, SOUTH, EAST, WEST]
const ALL := [NORTH, SOUTH, EAST, WEST, UP, DOWN]
const AXES := [AXIS_X, AXIS_Y, AXIS_Z]


static func get_name(direction: Vector3i) -> String:
	match direction:
		NORTH:
			return "north"
		SOUTH:
			return "south"
		EAST:
			return "east"
		WEST:
			return "west"
		UP:
			return "up"
		DOWN:
			return "down"
	return "unknown"


static func from_name(direction_name: String) -> Vector3i:
	match direction_name:
		"north":
			return NORTH
		"south":
			return SOUTH
		"east":
			return EAST
		"west":
			return WEST
		"up":
			return UP
		"down":
			return DOWN
	return Vector3i.ZERO


static func get_opposite(direction: Vector3i) -> Vector3i:
	return -direction


static func get_axis(direction: Vector3i) -> String:
	if direction.x != 0:
		return AXIS_X
	if direction.y != 0:
		return AXIS_Y
	if direction.z != 0:
		return AXIS_Z
	return ""


static func axis_vector(axis: String, positive := true) -> Vector3i:
	var direction_sign := 1 if positive else -1
	match axis:
		AXIS_X:
			return Vector3i(direction_sign, 0, 0)
		AXIS_Y:
			return Vector3i(0, direction_sign, 0)
		AXIS_Z:
			return Vector3i(0, 0, direction_sign)
	return Vector3i.ZERO


static func directions_for_axis(axis: String) -> Array:
	match axis:
		AXIS_X:
			return [WEST, EAST]
		AXIS_Y:
			return [DOWN, UP]
		AXIS_Z:
			return [NORTH, SOUTH]
	return []


static func is_valid_axis(axis: String) -> bool:
	return axis in AXES


static func is_valid_direction(direction: Vector3i) -> bool:
	return direction in ALL
