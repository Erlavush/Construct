class_name ConstructProcessingBehaviour
extends ConstructBlockEntityBehaviour

var recipe_id := ""
var timer := 0
var processing := false


func _init() -> void:
	super._init("construct:processing")


func read(data) -> void:
	if not (data is Dictionary):
		return
	recipe_id = str(data.get("recipe_id", ""))
	timer = int(data.get("timer", 0))
	processing = bool(data.get("processing", false))


func write() -> Dictionary:
	return {
		"recipe_id": recipe_id,
		"timer": timer,
		"processing": processing,
	}
