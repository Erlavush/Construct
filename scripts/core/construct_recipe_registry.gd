class_name ConstructRecipeRegistry
extends RefCounted

var _recipes: Dictionary = {}


func register(recipe) -> void:
	if recipe == null:
		push_error("Cannot register a null recipe.")
		return
	if recipe.id.is_empty():
		push_error("Cannot register a recipe with an empty id.")
		return
	if _recipes.has(recipe.id):
		push_error("Recipe id already registered: %s" % recipe.id)
		return
	_recipes[recipe.id] = recipe


func get_recipe(recipe_id: String):
	return _recipes.get(recipe_id)


func get_registered_ids() -> Array:
	var ids := _recipes.keys()
	ids.sort()
	return ids


func find_shapeless_match(input_stacks: Array, item_tags):
	for recipe in _recipes.values():
		if recipe.matches_shapeless(input_stacks, item_tags):
			return recipe
	return null


func find_shaped_match(grid: Array, width: int, height: int, item_tags):
	for recipe in _recipes.values():
		if recipe.matches_shaped(grid, width, height, item_tags):
			return recipe
	return null
