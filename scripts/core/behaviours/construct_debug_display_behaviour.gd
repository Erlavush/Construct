class_name ConstructDebugDisplayBehaviour
extends ConstructBlockEntityBehaviour

var lines: Array = []


func _init() -> void:
	super._init("construct:debug_display")


func set_lines(next_lines: Array) -> void:
	lines = next_lines.duplicate()


func read(data) -> void:
	if not (data is Dictionary):
		return
	var raw_lines = data.get("lines", [])
	lines.clear()
	if raw_lines is Array:
		for line in raw_lines:
			lines.append(str(line))


func write() -> Dictionary:
	return {
		"lines": lines.duplicate(),
	}
