class_name ConstructRecipeDefinition
extends RefCounted

const ItemStackScript = preload("res://scripts/core/construct_item_stack.gd")

var id: String
var recipe_type: String
var result
var ingredients: Array
var pattern: Array
var key: Dictionary


func _init(recipe_id := "", type_id := "", recipe_result = null, options: Dictionary = {}) -> void:
	id = recipe_id
	recipe_type = type_id
	result = recipe_result.copy() if recipe_result != null else ItemStackScript.new()
	ingredients = (options.get("ingredients", []) as Array).duplicate()
	pattern = (options.get("pattern", []) as Array).duplicate()
	key = options.get("key", {}).duplicate()


func matches_shapeless(input_stacks: Array, item_tags) -> bool:
	if recipe_type != "minecraft:crafting_shapeless":
		return false

	var remaining := ingredients.duplicate()
	for stack in input_stacks:
		if stack == null or stack.is_empty():
			continue

		var matched_index := -1
		for ingredient_index in range(remaining.size()):
			var ingredient = remaining[ingredient_index]
			if ingredient != null and ingredient.matches_stack(stack, item_tags):
				matched_index = ingredient_index
				break

		if matched_index == -1:
			return false
		remaining.remove_at(matched_index)

	return remaining.is_empty()


func matches_shaped(grid: Array, width: int, height: int, item_tags) -> bool:
	if recipe_type != "minecraft:crafting_shaped":
		return false
	if height != pattern.size():
		return false
	if height == 0:
		return false
	if width != str(pattern[0]).length():
		return false

	for y in range(height):
		var row := str(pattern[y])
		for x in range(width):
			var slot_index := y * width + x
			var stack = grid[slot_index] if slot_index < grid.size() else null
			var key_char := row.substr(x, 1)
			if key_char == " ":
				if stack != null and not stack.is_empty():
					return false
				continue

			if not key.has(key_char):
				return false
			var ingredient = key[key_char]
			if not ingredient.matches_stack(stack, item_tags):
				return false

	return true


func get_result():
	return result.copy()
