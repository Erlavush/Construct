class_name ConstructContent
extends RefCounted

const BlockDefinitionScript = preload("res://scripts/core/construct_block_definition.gd")
const ItemDefinitionScript = preload("res://scripts/core/construct_item_definition.gd")
const ItemStackScript = preload("res://scripts/core/construct_item_stack.gd")
const DebugTickerBlockEntityScript = preload("res://scripts/core/construct_debug_ticker_block_entity.gd")
const KineticBlockEntityScript = preload("res://scripts/core/construct_kinetic_block_entity.gd")

const GRASS_TEXTURE := "res://assets/textures/blocks/grass_block.png"
const DIRT_TEXTURE := "res://assets/textures/blocks/dirt.png"
const STONE_TEXTURE := "res://assets/textures/blocks/stone.png"
const CREATE_TEST_BLOCKS := [
	{
		"id": "create:shaft",
		"name": "Shaft",
		"default_properties": {"axis": "y"},
		"state_properties": {"axis": ["x", "y", "z"]},
		"block_entity_type": "create:kinetic",
		"placement_metadata": {"axis_from_placement_face": true},
	},
	{
		"id": "create:cogwheel",
		"name": "Cogwheel",
		"default_properties": {"axis": "y"},
		"state_properties": {"axis": ["x", "y", "z"]},
		"block_entity_type": "create:kinetic",
		"placement_metadata": {"axis_from_placement_face": true},
	},
	{
		"id": "create:large_cogwheel",
		"name": "Large Cogwheel",
		"default_properties": {"axis": "y"},
		"state_properties": {"axis": ["x", "y", "z"]},
		"block_entity_type": "create:kinetic",
		"placement_metadata": {"axis_from_placement_face": true},
	},
	{
		"id": "create:gearbox",
		"name": "Gearbox",
		"default_properties": {"axis": "y"},
		"state_properties": {"axis": ["x", "y", "z"]},
		"block_entity_type": "create:kinetic",
		"placement_metadata": {"axis_from_placement_face": true},
	},
	{
		"id": "create:creative_motor",
		"name": "Creative Motor",
		"default_properties": {"facing": "south"},
		"state_properties": {"facing": ["down", "east", "north", "south", "up", "west"]},
		"block_entity_type": "create:kinetic",
		"placement_metadata": {"facing_from_placement_face": true},
	},
	{"id": "create:depot", "name": "Depot"},
	{
		"id": "create:mechanical_press",
		"name": "Mechanical Press",
		"default_properties": {"facing": "north"},
		"state_properties": {"facing": ["east", "north", "south", "west"]},
		"block_entity_type": "create:kinetic",
		"placement_metadata": {"horizontal_facing_from_placement_face": true},
	},
	{
		"id": "create:millstone",
		"name": "Millstone",
		"block_entity_type": "create:kinetic",
	},
]


static func register_defaults(world) -> void:
	_register_block_entity_types(world)
	_register_block_items(world)
	_register_blocks(world)
	_register_tags(world)


static func populate_starting_inventory(inventory, _item_registry) -> void:
	if inventory == null:
		return
	inventory.clear()
	inventory.set_stack(0, ItemStackScript.new("minecraft:grass_block", 64))
	inventory.set_stack(1, ItemStackScript.new("minecraft:dirt", 64))
	inventory.set_stack(2, ItemStackScript.new("minecraft:stone", 64))
	inventory.set_stack(3, ItemStackScript.new("construct:debug_ticker", 16))
	var slot_index := 4
	for create_block in CREATE_TEST_BLOCKS:
		inventory.set_stack(slot_index, ItemStackScript.new(str(create_block["id"]), 16))
		slot_index += 1
	inventory.select_hotbar_slot(0)


static func ensure_debug_items(inventory, item_registry) -> void:
	if inventory == null or item_registry == null:
		return
	if inventory.has_item("construct:debug_ticker"):
		pass
	else:
		inventory.add_stack(ItemStackScript.new("construct:debug_ticker", 16), item_registry)
	for create_block in CREATE_TEST_BLOCKS:
		var item_id := str(create_block["id"])
		if not inventory.has_item(item_id):
			inventory.add_stack(ItemStackScript.new(item_id, 16), item_registry)


static func _register_block_entity_types(world) -> void:
	world.block_entity_registry.register("construct:debug_ticker", DebugTickerBlockEntityScript)
	world.block_entity_registry.register("create:kinetic", KineticBlockEntityScript)


static func _register_block_items(world) -> void:
	world.item_registry.register(ItemDefinitionScript.new(
		"minecraft:grass_block",
		"Grass Block",
		64,
		{"place_block_id": "minecraft:grass_block"}
	))
	world.item_registry.register(ItemDefinitionScript.new(
		"minecraft:dirt",
		"Dirt",
		64,
		{"place_block_id": "minecraft:dirt"}
	))
	world.item_registry.register(ItemDefinitionScript.new(
		"minecraft:stone",
		"Stone",
		64,
		{"place_block_id": "minecraft:stone"}
	))
	world.item_registry.register(ItemDefinitionScript.new(
		"construct:debug_ticker",
		"Debug Ticker",
		64,
		{"place_block_id": "construct:debug_ticker"}
	))
	for create_block in CREATE_TEST_BLOCKS:
		world.item_registry.register(ItemDefinitionScript.new(
			str(create_block["id"]),
			str(create_block["name"]),
			64,
			{"place_block_id": str(create_block["id"])}
		))


static func _register_blocks(world) -> void:
	world.block_registry.register(BlockDefinitionScript.new(
		"minecraft:grass_block",
		"Grass Block",
		"minecraft_grass_block",
		true,
		{
			"top": GRASS_TEXTURE,
			"side": GRASS_TEXTURE,
			"bottom": GRASS_TEXTURE,
		},
		{
			"drops": [{"item_id": "minecraft:grass_block", "count": 1}],
			"item_id": "minecraft:grass_block",
			"tool_requirements": {"preferred_tool": "shovel"},
		}
	))
	world.block_registry.register(BlockDefinitionScript.new(
		"minecraft:dirt",
		"Dirt",
		"minecraft_dirt",
		true,
		{"all": DIRT_TEXTURE},
		{
			"drops": [{"item_id": "minecraft:dirt", "count": 1}],
			"item_id": "minecraft:dirt",
			"tool_requirements": {"preferred_tool": "shovel"},
		}
	))
	world.block_registry.register(BlockDefinitionScript.new(
		"minecraft:stone",
		"Stone",
		"minecraft_stone",
		true,
		{"all": STONE_TEXTURE},
		{
			"drops": [{"item_id": "minecraft:stone", "count": 1}],
			"item_id": "minecraft:stone",
			"tool_requirements": {"preferred_tool": "pickaxe"},
		}
	))
	world.block_registry.register(BlockDefinitionScript.new(
		"construct:debug_ticker",
		"Debug Ticker",
		"construct_debug_ticker",
		true,
		{"all": STONE_TEXTURE},
		{
			"drops": [{"item_id": "construct:debug_ticker", "count": 1}],
			"item_id": "construct:debug_ticker",
			"block_entity_type": "construct:debug_ticker",
			"placement_metadata": {"debug_only": true},
		}
	))
	for create_block in CREATE_TEST_BLOCKS:
		var block_id := str(create_block["id"])
		var placement_metadata := {"private_test_asset": true}
		var raw_placement_metadata = create_block.get("placement_metadata", {})
		if raw_placement_metadata is Dictionary:
			for metadata_key in raw_placement_metadata.keys():
				placement_metadata[metadata_key] = raw_placement_metadata[metadata_key]
		world.block_registry.register(BlockDefinitionScript.new(
			block_id,
			str(create_block["name"]),
			block_id.replace(":", "_"),
			true,
			{"all": STONE_TEXTURE},
			{
				"default_properties": create_block.get("default_properties", {}),
				"state_properties": create_block.get("state_properties", {}),
				"drops": [{"item_id": block_id, "count": 1}],
				"item_id": block_id,
				"tool_requirements": {"preferred_tool": "pickaxe"},
				"block_entity_type": str(create_block.get("block_entity_type", "")),
				"placement_metadata": placement_metadata,
			}
		))


static func _register_tags(world) -> void:
	world.block_tags.add_many("minecraft:mineable/shovel", [
		"minecraft:grass_block",
		"minecraft:dirt",
	])
	world.block_tags.add("minecraft:mineable/pickaxe", "minecraft:stone")
	for create_block in CREATE_TEST_BLOCKS:
		world.block_tags.add("minecraft:mineable/pickaxe", str(create_block["id"]))
	world.block_tags.add("minecraft:dirt", "minecraft:grass_block")
	world.block_tags.add("minecraft:dirt", "minecraft:dirt")
	world.block_tags.add("c:stones", "minecraft:stone")
	world.item_tags.add("minecraft:dirt", "minecraft:grass_block")
	world.item_tags.add("minecraft:dirt", "minecraft:dirt")
	world.item_tags.add("c:stones", "minecraft:stone")
