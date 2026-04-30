extends Node3D

@export var target_position := Vector3(0.5, 0.5, 0.5)
@export var min_zoom := 0.75
@export var max_zoom := 48.0
@export var zoom_step := 0.35
@export var mouse_rotation_speed := 0.01
@export var keyboard_rotation_speed := 1.6
@export var smoothing_speed := 12.0

var yaw := deg_to_rad(45.0)
var pitch := deg_to_rad(34.0)
var zoom := 3.2
var distance := 12.0

var _target_yaw := yaw
var _target_pitch := pitch
var _target_zoom := zoom
var _camera: Camera3D


func _ready() -> void:
	_target_yaw = yaw
	_target_pitch = pitch
	_target_zoom = zoom

	_camera = Camera3D.new()
	_camera.name = "OrbitCamera"
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.current = true
	add_child(_camera)
	_apply_camera_transform(1.0)


func get_camera() -> Camera3D:
	return _camera


func _process(delta: float) -> void:
	_handle_keyboard_input(delta)
	_apply_camera_transform(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		var rotating := (motion.button_mask & MOUSE_BUTTON_MASK_RIGHT) != 0
		if rotating:
			_target_yaw -= motion.relative.x * mouse_rotation_speed
			_target_pitch += motion.relative.y * mouse_rotation_speed
			_target_pitch = clampf(_target_pitch, deg_to_rad(12.0), deg_to_rad(80.0))
			get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if not button.pressed:
			return

		match button.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				_zoom_by(-zoom_step)
				get_viewport().set_input_as_handled()
			MOUSE_BUTTON_WHEEL_DOWN:
				_zoom_by(zoom_step)
				get_viewport().set_input_as_handled()


func _handle_keyboard_input(delta: float) -> void:
	var rotation_delta := keyboard_rotation_speed * delta

	if Input.is_key_pressed(KEY_LEFT):
		_target_yaw += rotation_delta
	if Input.is_key_pressed(KEY_RIGHT):
		_target_yaw -= rotation_delta
	if Input.is_key_pressed(KEY_UP):
		_target_pitch += rotation_delta
	if Input.is_key_pressed(KEY_DOWN):
		_target_pitch -= rotation_delta

	_target_pitch = clampf(_target_pitch, deg_to_rad(12.0), deg_to_rad(80.0))

	if Input.is_key_pressed(KEY_Q):
		_zoom_by(-zoom_step * delta * 6.0)
	if Input.is_key_pressed(KEY_E):
		_zoom_by(zoom_step * delta * 6.0)


func _zoom_by(amount: float) -> void:
	_target_zoom = clampf(_target_zoom + amount, min_zoom, max_zoom)


func _apply_camera_transform(delta: float) -> void:
	var weight := 1.0 - exp(-smoothing_speed * delta)
	yaw = lerp_angle(yaw, _target_yaw, weight)
	pitch = lerpf(pitch, _target_pitch, weight)
	zoom = lerpf(zoom, _target_zoom, weight)

	var horizontal_radius := cos(pitch) * distance
	var offset := Vector3(
		sin(yaw) * horizontal_radius,
		sin(pitch) * distance,
		cos(yaw) * horizontal_radius
	)

	_camera.size = zoom
	_camera.position = target_position + offset
	_camera.look_at(target_position, Vector3.UP)
