class_name Player
extends CharacterBody3D

enum BallState {
	NONE,
	DRIBBLING,
	HOLDING,
	CHARGING,
}

@export_group("Movement")
@export var walk_speed: float = 5.0
@export var sprint_speed: float = 8.5
@export var ground_acceleration: float = 14.0
@export var ground_deceleration: float = 16.0
@export var air_acceleration: float = 4.0
@export var rotation_speed: float = 12.0

@export_group("Jumping")
@export var jump_velocity: float = 6.5
@export var gravity_multiplier: float = 1.6
@export var coyote_time: float = 0.12
@export var jump_buffer_time: float = 0.12

@export_group("Camera")
@export var mouse_sensitivity: float = 0.0025
@export var min_pitch_degrees: float = -60.0
@export var max_pitch_degrees: float = 45.0
@export var base_fov: float = 75.0
@export var sprint_fov: float = 83.0
@export var fov_lerp_speed: float = 8.0
@export var aim_camera_offset_x: float = 0.65
@export var camera_offset_lerp_speed: float = 10.0

@export_group("Basketball")
@export var dribble_hand_height: float = 0.94
@export var dribble_gravity: float = 16.0
@export var dribble_push_speed: float = 1.6
@export var dribble_sprint_push_speed: float = 3.0
@export var dribble_floor_ray_distance: float = 25.0
@export var dribble_collision_mask: int = 1
@export var dribble_spin_speed: float = 8.0
@export var hand_lerp_speed: float = 16.0
@export var min_throw_speed: float = 5.5
@export var max_throw_speed: float = 18.5
@export var max_charge_time: float = 1.5
@export var base_throw_pitch_degrees: float = 46.0
@export var camera_pitch_influence: float = 0.45
@export var min_throw_pitch_degrees: float = 30.0
@export var max_throw_pitch_degrees: float = 68.0
@export var throw_backspin_speed: float = 10.0

@onready var visual_root: Node3D = $VisualRoot
@onready var left_hand: MeshInstance3D = $VisualRoot/LeftHand
@onready var right_hand: MeshInstance3D = $VisualRoot/RightHand
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var trajectory_arc: TrajectoryArc = $TrajectoryArc

const REST_LEFT_HAND_POS: Vector3 = Vector3(-0.52, 0.92, -0.05)
const REST_RIGHT_HAND_POS: Vector3 = Vector3(0.52, 0.92, -0.05)
const DRIBBLE_LEFT_HAND_POS: Vector3 = Vector3(-0.52, 0.96, -0.18)
const DRIBBLE_BALL_OFFSET_XZ: Vector2 = Vector2(0.52, -0.42)
const HOLD_BALL_BASE_POS: Vector3 = Vector3(0.0, 1.25, -0.58)
const HOLD_BALL_CHARGED_POS: Vector3 = Vector3(0.0, 1.52, -0.46)
const HOLD_HAND_OFFSET: Vector3 = Vector3(0.18, -0.02, 0.04)

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0

var _held_ball: Basketball = null
var _ball_state: BallState = BallState.NONE
var _dribble_ball_y: float = 0.0
var _dribble_ball_vy: float = 0.0
var _dribble_spin_angle: float = 0.0
var _charge_time: float = 0.0
var _charge_ratio: float = 0.0


func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	spring_arm.add_excluded_object(get_rid())
	camera.fov = base_fov


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		_toggle_mouse_capture()
		return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return

	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return

	if event is InputEventMouseMotion:
		_handle_camera_look(event.relative)
		return

	if event.is_action_pressed("hold_ball"):
		if _ball_state == BallState.DRIBBLING and _held_ball != null:
			_enter_holding_state()
		return

	if event.is_action_pressed("throw_ball"):
		if _ball_state == BallState.HOLDING and _held_ball != null:
			_enter_charging_state()
		return

	if event.is_action_released("throw_ball"):
		if _ball_state == BallState.CHARGING and _held_ball != null:
			_release_throw()
		return


func _physics_process(delta: float) -> void:
	_update_timers(delta)
	_apply_gravity(delta)
	_handle_jump()
	_handle_movement(delta)
	move_and_slide()
	_update_ball_and_hands(delta)
	_update_camera_effects(delta)


func can_pick_up_ball() -> bool:
	return _held_ball == null


func pick_up_ball(ball: Basketball) -> void:
	if _held_ball != null:
		return
	_held_ball = ball
	_ball_state = BallState.DRIBBLING
	_dribble_ball_y = ball.global_position.y
	_dribble_ball_vy = -dribble_push_speed
	_dribble_spin_angle = 0.0
	_charge_time = 0.0
	_charge_ratio = 0.0
	_held_ball.on_picked_up()


func _is_movement_locked() -> bool:
	return _ball_state == BallState.HOLDING or _ball_state == BallState.CHARGING


func _enter_holding_state() -> void:
	_ball_state = BallState.HOLDING
	_charge_time = 0.0
	_charge_ratio = 0.0
	_jump_buffer_timer = 0.0
	trajectory_arc.clear_trajectory()


func _enter_charging_state() -> void:
	_ball_state = BallState.CHARGING
	_charge_time = 0.0
	_charge_ratio = 0.0


func _release_throw() -> void:
	if _held_ball == null:
		return

	var release_position: Vector3 = _held_ball.global_position
	var launch_velocity: Vector3 = _compute_throw_velocity(_charge_ratio)
	var launch_spin: Vector3 = _compute_throw_spin()
	var ball_to_throw: Basketball = _held_ball

	_held_ball = null
	_ball_state = BallState.NONE
	_charge_time = 0.0
	_charge_ratio = 0.0
	trajectory_arc.clear_trajectory()

	ball_to_throw.on_thrown(release_position, launch_velocity, launch_spin)


func _toggle_mouse_capture() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if _ball_state == BallState.CHARGING:
			_enter_holding_state()
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _handle_camera_look(mouse_delta: Vector2) -> void:
	camera_pivot.rotate_y(-mouse_delta.x * mouse_sensitivity)

	var new_pitch: float = spring_arm.rotation.x - mouse_delta.y * mouse_sensitivity
	spring_arm.rotation.x = clampf(
		new_pitch,
		deg_to_rad(min_pitch_degrees),
		deg_to_rad(max_pitch_degrees)
	)


func _update_timers(delta: float) -> void:
	if is_on_floor():
		_coyote_timer = coyote_time
	else:
		_coyote_timer = maxf(_coyote_timer - delta, 0.0)

	if not _is_movement_locked() and Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = jump_buffer_time
	else:
		_jump_buffer_timer = maxf(_jump_buffer_timer - delta, 0.0)


func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * gravity_multiplier * delta


func _handle_jump() -> void:
	if _is_movement_locked():
		return

	if _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
		velocity.y = jump_velocity
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0


func _handle_movement(delta: float) -> void:
	if _is_movement_locked():
		var stop_factor: float = clampf(ground_deceleration * 1.5 * delta, 0.0, 1.0)
		velocity.x = lerpf(velocity.x, 0.0, stop_factor)
		velocity.z = lerpf(velocity.z, 0.0, stop_factor)
		visual_root.rotation.y = lerp_angle(
			visual_root.rotation.y,
			camera_pivot.rotation.y,
			clampf(rotation_speed * delta, 0.0, 1.0)
		)
		return

	var input_vector: Vector2 = Input.get_vector(
		"move_left",
		"move_right",
		"move_forward",
		"move_backward"
	)

	var camera_yaw_basis: Basis = Basis(Vector3.UP, camera_pivot.rotation.y)
	var move_direction: Vector3 = (camera_yaw_basis * Vector3(input_vector.x, 0.0, input_vector.y)).normalized()

	var is_sprinting: bool = Input.is_action_pressed("sprint") and move_direction.length_squared() > 0.0
	var target_speed: float = sprint_speed if is_sprinting else walk_speed
	var target_velocity: Vector3 = move_direction * target_speed

	var accel: float
	if is_on_floor():
		accel = ground_acceleration if move_direction.length_squared() > 0.0 else ground_deceleration
	else:
		accel = air_acceleration

	velocity.x = lerpf(velocity.x, target_velocity.x, clampf(accel * delta, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, target_velocity.z, clampf(accel * delta, 0.0, 1.0))

	if move_direction.length_squared() > 0.001:
		var target_yaw: float = atan2(-move_direction.x, -move_direction.z)
		visual_root.rotation.y = lerp_angle(
			visual_root.rotation.y,
			target_yaw,
			clampf(rotation_speed * delta, 0.0, 1.0)
		)


func _update_ball_and_hands(delta: float) -> void:
	var target_left_hand: Vector3 = REST_LEFT_HAND_POS
	var target_right_hand: Vector3 = REST_RIGHT_HAND_POS

	match _ball_state:
		BallState.NONE:
			trajectory_arc.clear_trajectory()

		BallState.DRIBBLING:
			if _held_ball != null:
				var hand_target_y: float = _simulate_dynamic_dribble(delta)
				target_left_hand = DRIBBLE_LEFT_HAND_POS
				target_right_hand = Vector3(
					DRIBBLE_BALL_OFFSET_XZ.x,
					hand_target_y,
					DRIBBLE_BALL_OFFSET_XZ.y
				)

		BallState.HOLDING:
			if _held_ball != null:
				_held_ball.global_position = visual_root.to_global(HOLD_BALL_BASE_POS)
				_held_ball.global_basis = visual_root.global_basis
				target_left_hand = HOLD_BALL_BASE_POS + Vector3(-HOLD_HAND_OFFSET.x, HOLD_HAND_OFFSET.y, HOLD_HAND_OFFSET.z)
				target_right_hand = HOLD_BALL_BASE_POS + HOLD_HAND_OFFSET

		BallState.CHARGING:
			if _held_ball != null:
				_charge_time = minf(_charge_time + delta, max_charge_time)
				_charge_ratio = clampf(_charge_time / max_charge_time, 0.0, 1.0)

				var ball_local_pos: Vector3 = HOLD_BALL_BASE_POS.lerp(HOLD_BALL_CHARGED_POS, _charge_ratio)
				_held_ball.global_position = visual_root.to_global(ball_local_pos)
				_held_ball.global_basis = visual_root.global_basis

				target_left_hand = ball_local_pos + Vector3(-HOLD_HAND_OFFSET.x, HOLD_HAND_OFFSET.y, HOLD_HAND_OFFSET.z)
				target_right_hand = ball_local_pos + HOLD_HAND_OFFSET

				var launch_velocity: Vector3 = _compute_throw_velocity(_charge_ratio)
				var total_linear_damp: float = _held_ball.linear_damp
				if _held_ball.linear_damp_mode == RigidBody3D.DAMP_MODE_COMBINE:
					total_linear_damp += float(ProjectSettings.get_setting("physics/3d/default_linear_damp", 0.1))
				var exclude_rids: Array[RID] = [get_rid(), _held_ball.get_rid()]
				trajectory_arc.update_trajectory(
					_held_ball.global_position,
					launch_velocity,
					_gravity * _held_ball.gravity_scale,
					total_linear_damp,
					_charge_ratio,
					camera.global_position,
					exclude_rids
				)

	var hand_weight: float = clampf(hand_lerp_speed * delta, 0.0, 1.0)
	left_hand.position = left_hand.position.lerp(target_left_hand, hand_weight)
	right_hand.position = right_hand.position.lerp(target_right_hand, hand_weight)


func _simulate_dynamic_dribble(delta: float) -> float:
	var hand_world_pos: Vector3 = visual_root.to_global(
		Vector3(DRIBBLE_BALL_OFFSET_XZ.x, dribble_hand_height, DRIBBLE_BALL_OFFSET_XZ.y)
	)
	var hand_contact_y: float = hand_world_pos.y - _held_ball.ball_radius * 0.6
	var floor_contact_y: float = _sample_dribble_floor_y(hand_world_pos)

	_dribble_ball_vy -= dribble_gravity * delta
	_dribble_ball_y += _dribble_ball_vy * delta

	if _dribble_ball_y <= floor_contact_y:
		_dribble_ball_y = floor_contact_y
		var height_to_hand: float = maxf(hand_contact_y - floor_contact_y, 0.15)
		_dribble_ball_vy = sqrt(2.0 * dribble_gravity * height_to_hand) * 1.08
	elif _dribble_ball_y >= hand_contact_y:
		_dribble_ball_y = hand_contact_y
		var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
		var is_sprinting_now: bool = horizontal_speed > walk_speed + 0.5
		_dribble_ball_vy = -(dribble_sprint_push_speed if is_sprinting_now else dribble_push_speed)

	_dribble_spin_angle += dribble_spin_speed * delta
	_held_ball.global_position = Vector3(hand_world_pos.x, _dribble_ball_y, hand_world_pos.z)
	_held_ball.global_basis = visual_root.global_basis * Basis(Vector3.RIGHT, -_dribble_spin_angle)

	var distance_below_hand: float = maxf(hand_contact_y - _dribble_ball_y, 0.0)
	var hand_proximity: float = clampf(1.0 - distance_below_hand / 0.75, 0.0, 1.0)
	return lerpf(dribble_hand_height - 0.14, dribble_hand_height + 0.10, hand_proximity)


func _sample_dribble_floor_y(hand_world_pos: Vector3) -> float:
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var ray_end: Vector3 = hand_world_pos + Vector3.DOWN * dribble_floor_ray_distance
	var exclude_rids: Array[RID] = [get_rid(), _held_ball.get_rid()]
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		hand_world_pos,
		ray_end,
		dribble_collision_mask,
		exclude_rids
	)
	var hit: Dictionary = space_state.intersect_ray(query)
	if not hit.is_empty():
		return float(hit["position"].y) + _held_ball.ball_radius
	return hand_world_pos.y - 4.0


func _compute_aim_basis() -> Basis:
	var throw_pitch: float = clampf(
		deg_to_rad(base_throw_pitch_degrees) + spring_arm.rotation.x * camera_pitch_influence,
		deg_to_rad(min_throw_pitch_degrees),
		deg_to_rad(max_throw_pitch_degrees)
	)
	return Basis(Vector3.UP, camera_pivot.rotation.y) * Basis(Vector3.RIGHT, throw_pitch)


func _compute_throw_velocity(charge_ratio: float) -> Vector3:
	var aim_basis: Basis = _compute_aim_basis()
	var throw_direction: Vector3 = (-aim_basis.z).normalized()
	var throw_speed: float = lerpf(min_throw_speed, max_throw_speed, clampf(charge_ratio, 0.0, 1.0))
	return throw_direction * throw_speed


func _compute_throw_spin() -> Vector3:
	var aim_basis: Basis = _compute_aim_basis()
	return aim_basis.x * throw_backspin_speed


func _update_camera_effects(delta: float) -> void:
	var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
	var is_actively_sprinting: bool = (
		not _is_movement_locked()
		and Input.is_action_pressed("sprint")
		and horizontal_speed > walk_speed + 0.5
	)
	var target_fov: float = sprint_fov if is_actively_sprinting else base_fov
	camera.fov = lerpf(camera.fov, target_fov, clampf(fov_lerp_speed * delta, 0.0, 1.0))

	var target_offset_x: float = aim_camera_offset_x if _is_movement_locked() else 0.0
	spring_arm.position.x = lerpf(
		spring_arm.position.x,
		target_offset_x,
		clampf(camera_offset_lerp_speed * delta, 0.0, 1.0)
	)
