class_name ConstructInventoryBehaviour
extends ConstructBlockEntityBehaviour

const InventoryScript = preload("res://scripts/core/construct_inventory.gd")

var inventory


func _init(slot_count := 1) -> void:
	super._init("construct:inventory")
	inventory = InventoryScript.new(slot_count, 0)


func read(data) -> void:
	if block_entity == null or block_entity.world == null:
		inventory.read(data)
		return
	inventory.read(data, block_entity.world.item_registry)


func write() -> Dictionary:
	return inventory.to_data()
