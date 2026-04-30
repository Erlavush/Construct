class_name ConstructInventory
extends RefCounted

const ItemStackScript = preload("res://scripts/core/construct_item_stack.gd")

var slots: Array = []
var hotbar_size := 9
var selected_hotbar_slot := 0


func _init(slot_count := 36, inventory_hotbar_size := 9) -> void:
	hotbar_size = mini(inventory_hotbar_size, slot_count)
	for _index in range(slot_count):
		slots.append(null)


func get_slot_count() -> int:
	return slots.size()


func is_valid_slot(slot_index: int) -> bool:
	return slot_index >= 0 and slot_index < slots.size()


func get_stack_in_slot(slot_index: int):
	if not is_valid_slot(slot_index):
		return null
	return slots[slot_index]


func set_stack(slot_index: int, stack) -> void:
	if not is_valid_slot(slot_index):
		return
	if stack == null or stack.is_empty():
		slots[slot_index] = null
	else:
		slots[slot_index] = stack.copy()


func clear() -> void:
	for slot_index in range(slots.size()):
		slots[slot_index] = null


func is_empty() -> bool:
	for stack in slots:
		if stack != null and not stack.is_empty():
			return false
	return true


func has_item(item_id: String) -> bool:
	for stack in slots:
		if stack != null and not stack.is_empty() and stack.item_id == item_id:
			return true
	return false


func select_hotbar_slot(slot_index: int) -> void:
	selected_hotbar_slot = clampi(slot_index, 0, maxi(0, hotbar_size - 1))


func get_selected_stack():
	return get_stack_in_slot(selected_hotbar_slot)


func take_one_from_selected():
	var stack = get_selected_stack()
	if stack == null or stack.is_empty():
		return ItemStackScript.new()
	var taken = stack.split(1)
	if stack.is_empty():
		slots[selected_hotbar_slot] = null
	return taken


func add_stack(stack, item_registry):
	if stack == null or stack.is_empty():
		return ItemStackScript.new()

	var remaining = stack.copy()
	for slot_index in range(slots.size()):
		var existing = slots[slot_index]
		if existing == null or not existing.can_stack_with(remaining):
			continue
		var max_stack_size: int = existing.get_max_stack_size(item_registry)
		var space: int = max_stack_size - existing.count
		if space <= 0:
			continue
		var moved: int = mini(space, remaining.count)
		existing.count += moved
		remaining.count -= moved
		if remaining.count <= 0:
			return ItemStackScript.new()

	for slot_index in range(slots.size()):
		if slots[slot_index] != null:
			continue
		var max_stack_size: int = remaining.get_max_stack_size(item_registry)
		var moved: int = mini(max_stack_size, remaining.count)
		slots[slot_index] = remaining.copy(moved)
		remaining.count -= moved
		if remaining.count <= 0:
			return ItemStackScript.new()

	return remaining


func to_data() -> Dictionary:
	var slot_data: Array = []
	for stack in slots:
		if stack == null or stack.is_empty():
			slot_data.append(null)
		else:
			slot_data.append(stack.to_data())
	return {
		"selected_hotbar_slot": selected_hotbar_slot,
		"hotbar_size": hotbar_size,
		"slots": slot_data,
	}


func read(data, item_registry = null) -> void:
	if not (data is Dictionary):
		return
	var raw_slots = data.get("slots", [])
	if raw_slots is Array:
		clear()
		var limit := mini(raw_slots.size(), slots.size())
		for slot_index in range(limit):
			var stack = ItemStackScript.from_data(raw_slots[slot_index])
			if stack.is_empty():
				slots[slot_index] = null
				continue
			if item_registry != null and not item_registry.has_item(stack.item_id):
				slots[slot_index] = null
				continue
			slots[slot_index] = stack
	select_hotbar_slot(int(data.get("selected_hotbar_slot", selected_hotbar_slot)))
