class_name ConstructDebugOverlay
extends CanvasLayer

var _clock
var _world
var _panel: PanelContainer
var _label: Label
var _mini_label: Label
var _has_selected_block := false
var _selected_block_pos := Vector3i.ZERO
var _selected_block_state
var _selected_block_normal := Vector3i.ZERO
var _placement_target_pos := Vector3i.ZERO
var _placement_block_id := "minecraft:grass_block"
var _edit_status := "ready"
var _expanded := false


func _ready() -> void:
	# Mini HUD — always visible, top-right corner, compact
	_mini_label = Label.new()
	_mini_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_mini_label.add_theme_color_override("font_color", Color(0.85, 0.9, 0.85, 0.7))
	_mini_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	_mini_label.add_theme_constant_override("shadow_offset_x", 1)
	_mini_label.add_theme_constant_override("shadow_offset_y", 1)
	_mini_label.add_theme_font_size_override("font_size", 13)
	_mini_label.anchor_left = 1.0
	_mini_label.anchor_right = 1.0
	_mini_label.offset_left = -220
	_mini_label.offset_right = -8
	_mini_label.offset_top = 8
	add_child(_mini_label)

	# Expanded panel — toggled with F3
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.08, 0.12, 0.75)
	style.corner_radius_top_left = 0
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 0
	style.corner_radius_bottom_right = 6
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 8
	style.content_margin_bottom = 8

	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", style)
	_panel.position = Vector2(0, 0)
	_panel.visible = false
	add_child(_panel)

	_label = Label.new()
	_label.add_theme_color_override("font_color", Color(0.82, 0.88, 0.82))
	_label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	_label.add_theme_constant_override("shadow_offset_x", 1)
	_label.add_theme_constant_override("shadow_offset_y", 1)
	_label.add_theme_font_size_override("font_size", 13)
	_panel.add_child(_label)

	refresh()


func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F3:
			_expanded = not _expanded
			_panel.visible = _expanded
			_mini_label.visible = not _expanded
			refresh()


func bind(clock, world) -> void:
	_clock = clock
	_world = world
	refresh()


func set_selected_block(block_pos: Vector3i, block_state, block_normal := Vector3i.ZERO, target_pos := Vector3i.ZERO) -> void:
	_has_selected_block = true
	_selected_block_pos = block_pos
	_selected_block_state = block_state
	_selected_block_normal = block_normal
	_placement_target_pos = target_pos
	refresh()


func clear_selected_block() -> void:
	_has_selected_block = false
	_selected_block_state = null
	_selected_block_normal = Vector3i.ZERO
	_placement_target_pos = Vector3i.ZERO
	refresh()


func set_placement_block(block_id: String) -> void:
	_placement_block_id = block_id
	refresh()


func set_edit_status(status: String) -> void:
	_edit_status = status
	refresh()


func refresh() -> void:
	if _clock == null or _world == null:
		return
	if _mini_label != null and _mini_label.visible:
		_refresh_mini()
	if _label != null and _panel != null and _panel.visible:
		_refresh_expanded()


func _refresh_mini() -> void:
	var slot_name := _placement_block_id.get_slice(":", 1)
	var lines: Array[String] = [
		"Tick %d | %s" % [_clock.tick_number, slot_name],
		"F3 debug",
	]
	_mini_label.text = "\n".join(lines)


func _refresh_expanded() -> void:
	var selected_text := "none"
	var selected_be_text := ""
	var placement_target_text := ""
	if _has_selected_block and _selected_block_state != null:
		selected_text = "%d,%d,%d %s" % [
			_selected_block_pos.x,
			_selected_block_pos.y,
			_selected_block_pos.z,
			_selected_block_state.get_debug_text(),
		]
		placement_target_text = "Place → %d,%d,%d" % [
			_placement_target_pos.x,
			_placement_target_pos.y,
			_placement_target_pos.z,
		]
		var selected_block_entity = _world.get_block_entity(_selected_block_pos)
		if selected_block_entity != null:
			selected_be_text = "Entity: %s" % selected_block_entity.get_debug_text()

	var lines: Array[String] = [
		"── Construct ──────────────────",
		"Tick: %d  Day: %d/%d" % [_clock.tick_number, _clock.get_day_time(), _clock.DAY_LENGTH_TICKS],
		"Blocks: %d  Entities: %d" % [
			_world.get_block_count(),
			_world.get_block_entity_count(),
		],
		"",
		"── Selection ──────────────────",
		"Cursor: %s" % selected_text,
	]
	if not placement_target_text.is_empty():
		lines.append(placement_target_text)
	if not selected_be_text.is_empty():
		lines.append(selected_be_text)
	lines.append("Placing: %s" % _placement_block_id)
	lines.append("Status: %s" % _edit_status)

	lines.append("")
	lines.append("── Hotbar ─────────────────────")
	lines.append(_get_hotbar_text_compact())

	var network_count := int(_world.get_kinetic_network_count())
	if network_count > 0:
		lines.append("")
		lines.append("── Kinetics ───────────────────")
		lines.append("Networks: %d" % network_count)
		lines.append(_world.get_kinetic_network_debug_text())

	lines.append("")
	lines.append("── Registry ───────────────────")
	lines.append("Blocks: %d  Items: %d  BE types: %d" % [
		_world.block_registry.get_registered_ids().size(),
		_world.item_registry.get_registered_ids().size(),
		_world.block_entity_registry.get_registered_ids().size(),
	])
	lines.append("Drops: %d" % _world.get_world_item_count())

	lines.append("")
	lines.append("── Controls ───────────────────")
	lines.append("LMB Break  MMB/F Place  RMB Orbit")
	lines.append("1-9 Hotbar  F3 Toggle debug")

	_label.text = "\n".join(lines)


func _get_hotbar_text() -> String:
	if _world == null or _world.player_inventory == null:
		return "none"

	var parts: Array[String] = []
	for slot_index in range(_world.player_inventory.hotbar_size):
		var stack = _world.player_inventory.get_stack_in_slot(slot_index)
		var label := "%d:" % (slot_index + 1)
		if stack == null or stack.is_empty():
			label += "empty"
		else:
			label += "%s x%d" % [stack.item_id.get_slice(":", 1), stack.count]
		if slot_index == _world.player_inventory.selected_hotbar_slot:
			label = "[%s]" % label
		parts.append(label)

	return " ".join(parts)


func _get_hotbar_text_compact() -> String:
	if _world == null or _world.player_inventory == null:
		return "none"

	var parts: Array[String] = []
	for slot_index in range(_world.player_inventory.hotbar_size):
		var stack = _world.player_inventory.get_stack_in_slot(slot_index)
		var short_name := "·"
		if stack != null and not stack.is_empty():
			short_name = "%s×%d" % [stack.item_id.get_slice(":", 1), stack.count]
		if slot_index == _world.player_inventory.selected_hotbar_slot:
			short_name = "▸%s◂" % short_name
		parts.append("%d:%s" % [slot_index + 1, short_name])

	# Split into two rows for readability
	var half := ceili(parts.size() / 2.0)
	var row1 := "  ".join(parts.slice(0, half))
	var row2 := "  ".join(parts.slice(half))
	return row1 + "\n" + row2
