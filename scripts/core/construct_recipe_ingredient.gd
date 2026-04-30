class_name ConstructRecipeIngredient
extends RefCounted

var item_ids: Array
var tag_ids: Array


func _init(options: Dictionary = {}) -> void:
	item_ids = (options.get("item_ids", []) as Array).duplicate()
	tag_ids = (options.get("tag_ids", []) as Array).duplicate()


func matches_item(item_id: String, item_tags) -> bool:
	if item_id in item_ids:
		return true
	if item_tags != null:
		for tag_id in tag_ids:
			if item_tags.has_entry(str(tag_id), item_id):
				return true
	return false


func matches_stack(stack, item_tags) -> bool:
	return stack != null and not stack.is_empty() and matches_item(stack.item_id, item_tags)


func to_data() -> Dictionary:
	return {
		"item_ids": item_ids.duplicate(),
		"tag_ids": tag_ids.duplicate(),
	}


static func item(item_id: String):
	return load("res://scripts/core/construct_recipe_ingredient.gd").new({"item_ids": [item_id]})


static func tag(tag_id: String):
	return load("res://scripts/core/construct_recipe_ingredient.gd").new({"tag_ids": [tag_id]})
