extends Node

const SimulationClockScript = preload("res://scripts/core/simulation_clock.gd")
const WorldScript = preload("res://scripts/core/construct_world.gd")
const BlockStateScript = preload("res://scripts/core/construct_block_state.gd")
const WorldSerializerScript = preload("res://scripts/core/construct_world_serializer.gd")
const ContentScript = preload("res://scripts/content/construct_content.gd")
const BlockWorldRendererScript = preload("res://scripts/rendering/block_world_renderer.gd")
const DebugOverlayScript = preload("res://scripts/ui/debug_overlay.gd")
const OrbitCameraScript = preload("res://scripts/camera/orbit_camera.gd")
const BlockPickerScript = preload("res://scripts/input/block_picker.gd")
const HotbarUIScript = preload("res://scripts/ui/hotbar_ui.gd")

const STARTING_CHUNK_SIZE := 16
const STARTING_CHUNK_CENTER := Vector3(8.0, -0.25, 8.0)
const WORLD_SAVE_PATH := "user://worlds/dev_world.json"
const SAVE_DEBOUNCE_SECONDS := 2.0
const SAVE_RETRY_SECONDS := 0.5

var _clock
var _world
var _renderer
var _debug_overlay
var _camera_rig
var _block_picker
var _hotbar_ui

var _mesh_dirty := false
var _save_timer: Timer


func _ready() -> void:
	_world = WorldScript.new()
	ContentScript.register_defaults(_world)
	var loaded_world := WorldSerializerScript.load_world(_world, WORLD_SAVE_PATH)
	if _world.player_inventory.is_empty():
		ContentScript.populate_starting_inventory(_world.player_inventory, _world.item_registry)
	ContentScript.ensure_debug_items(_world.player_inventory, _world.item_registry)
	if not loaded_world:
		_generate_starting_chunk()
		WorldSerializerScript.save_world(_world, WORLD_SAVE_PATH)

	_clock = SimulationClockScript.new()
	_clock.simulation_tick.connect(_on_simulation_tick)
	add_child(_clock)

	_renderer = BlockWorldRendererScript.new()
	_renderer.name = "BlockWorldRenderer"
	add_child(_renderer)
	_renderer.render_world(_world)
	_world.consume_mesh_rebuild_requests()

	_add_lighting()
	_add_camera()

	_debug_overlay = DebugOverlayScript.new()
	add_child(_debug_overlay)
	_debug_overlay.bind(_clock, _world)

	_hotbar_ui = HotbarUIScript.new()
	add_child(_hotbar_ui)
	_hotbar_ui.bind(_world)

	# Debounced save timer — waits for edits to settle before writing to disk
	_save_timer = Timer.new()
	_save_timer.one_shot = true
	_save_timer.wait_time = SAVE_DEBOUNCE_SECONDS
	_save_timer.timeout.connect(_do_save)
	add_child(_save_timer)

	_add_block_picker()


func _process(_delta: float) -> void:
	if _mesh_dirty:
		_mesh_dirty = false
		var dirty_positions: Array = _world.consume_mesh_rebuild_requests()
		if dirty_positions.is_empty():
			_renderer.render_world(_world)
		else:
			_renderer.render_dirty_positions(_world, dirty_positions)


func _exit_tree() -> void:
	if _renderer != null and _renderer.has_method("clear_caches"):
		_renderer.clear_caches()
	if _world != null:
		_world.clear_blocks()
		_world.clear_world_items()
		_world = null


func _on_simulation_tick(_tick_number: int) -> void:
	_world.tick()
	_debug_overlay.refresh()
	_hotbar_ui.refresh()


func _generate_starting_chunk() -> void:
	for x in range(STARTING_CHUNK_SIZE):
		for z in range(STARTING_CHUNK_SIZE):
			_world.set_block(Vector3i(x, 0, z), BlockStateScript.new("minecraft:grass_block"))
			_world.set_block(Vector3i(x, -1, z), BlockStateScript.new("minecraft:dirt"))
			_world.set_block(Vector3i(x, -2, z), BlockStateScript.new("minecraft:stone"))


func _add_lighting() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.53, 0.67, 0.76)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.8, 0.84, 0.88)
	environment.ambient_light_energy = 0.8

	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_energy = 2.0
	sun.rotation_degrees = Vector3(-45.0, -35.0, 0.0)
	add_child(sun)


func _add_camera() -> void:
	_camera_rig = OrbitCameraScript.new()
	_camera_rig.name = "OrbitCameraRig"
	_camera_rig.target_position = STARTING_CHUNK_CENTER
	_camera_rig.min_zoom = 4.0
	_camera_rig.max_zoom = 48.0
	_camera_rig.zoom_step = 1.0
	_camera_rig.zoom = 19.0
	_camera_rig.distance = 34.0
	add_child(_camera_rig)


func _add_block_picker() -> void:
	_block_picker = BlockPickerScript.new()
	_block_picker.name = "BlockPicker"
	add_child(_block_picker)
	_block_picker.bind(_world, _camera_rig, _debug_overlay)
	_block_picker.world_edited.connect(_on_world_edited)


func _on_world_edited() -> void:
	# Mark mesh dirty — rebuild deferred to next _process frame.
	# Multiple rapid edits in one frame coalesce into a single rebuild.
	_mesh_dirty = true
	# Restart the debounce timer — save only after edits settle.
	_save_timer.start(SAVE_DEBOUNCE_SECONDS)


func _do_save() -> void:
	if _mesh_dirty or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		_save_timer.start(SAVE_RETRY_SECONDS)
		return
	WorldSerializerScript.save_world(_world, WORLD_SAVE_PATH)
