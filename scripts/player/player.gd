class_name Player
extends CharacterBody3D

signal power_up_started(power_up_name: String, duration: float)
signal power_up_updated(time_remaining: float, duration: float)
signal power_up_ended()
signal build_state_changed(
	is_unlocked: bool,
	is_active: bool,
	selected_piece: int,
	remaining_builds: int,
	max_builds: int
)
signal weapon_state_changed(has_weapon: bool, ammo_remaining: int)

const SCENE_PATH: String = "res://scenes/player/player.tscn"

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
@export var dribble_base_frequency: float = 2.2
@export var dribble_sprint_frequency: float = 2.8
@export var dribble_floor_follow_speed: float = 24.0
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
@export var flat_throw_pitch_offset_degrees: float = 20.0
@export var min_flat_throw_pitch_degrees: float = -20.0
@export var max_flat_throw_pitch_degrees: float = 32.0
@export var flat_throw_speed_multiplier: float = 1.25
@export var throw_backspin_speed: float = 10.0

@export_group("Flash Step")
@export var max_flash_steps: int = 3
@export var flash_step_distance: float = 2.0
@export var flash_step_duration: float = 0.11
@export var flash_step_diagonal_window: float = 0.045
@export var flash_step_vertical_speed: float = 12.0
@export var flash_step_vertical_end_velocity: float = 3.2
@export var after_image_interval: float = 0.03
@export var after_image_lifetime: float = 0.22
@export var after_image_tint: Color = Color(0.55, 0.78, 1.0, 0.26)

@export_group("Weapon & Respawn")
@export var gun_range: float = 85.0
@export var gun_ball_launch_speed: float = 32.0
@export var gun_target_assist_radius: float = 0.28
@export var respawn_delay: float = 1.8

@onready var visual_root: Node3D = $VisualRoot
@onready var body_mesh: MeshInstance3D = $VisualRoot/BodyMesh
@onready var visor_mesh: MeshInstance3D = $VisualRoot/VisorMesh
@onready var left_hand: MeshInstance3D = $VisualRoot/LeftHand
@onready var pistol_visual: Node3D = $VisualRoot/LeftHand/PistolVisual
@onready var pistol_muzzle: Marker3D = $VisualRoot/LeftHand/PistolVisual/MuzzlePoint
@onready var right_hand: MeshInstance3D = $VisualRoot/RightHand
@onready var power_up_aura: Node3D = $PowerUpAura
@onready var aura_shell: MeshInstance3D = $PowerUpAura/AuraShell
@onready var aura_particles: GPUParticles3D = $PowerUpAura/AuraParticles
@onready var aura_light: OmniLight3D = $PowerUpAura/AuraLight
@onready var camera_pivot: Node3D = $CameraPivot
@onready var spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var trajectory_arc: TrajectoryArc = $TrajectoryArc
@onready var build_controller: BuildController = $BuildController

const REST_LEFT_HAND_POS: Vector3 = Vector3(-0.52, 0.92, -0.05)
const PISTOL_LEFT_HAND_POS: Vector3 = Vector3(-0.46, 1.24, -0.46)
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
var _dribble_phase: float = 0.5
var _smoothed_dribble_floor_y: float = 0.0
var _has_smoothed_dribble_floor: bool = false
var _dribble_spin_angle: float = 0.0
var _charge_time: float = 0.0
var _charge_ratio: float = 0.0

var _active_power_up: PowerUpData = null
var _power_up_time_remaining: float = 0.0
var _power_up_duration: float = 0.0
var _speed_multiplier: float = 1.0
var _pistol_ammo: int = 0
var _pending_pistol_shot: bool = false
var _spawn_transform: Transform3D
var _is_dying: bool = false

var _flash_steps_remaining: int = 0
var _flash_step_timer: float = 0.0
var _flash_step_velocity: Vector3 = Vector3.ZERO
var _flash_step_is_vertical: bool = false
var _flash_step_input_window: float = 0.0
var _pending_flash_input: Vector2 = Vector2.ZERO
var _after_image_timer: float = 0.0


func _ready() -> void:
	_spawn_transform = global_transform
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	floor_max_angle = deg_to_rad(62.0)
	spring_arm.add_excluded_object(get_rid())
	camera.fov = base_fov
	_set_aura_active(false)
	pistol_visual.visible = false
	build_controller.build_state_changed.connect(_on_build_state_changed)
	build_controller.builds_exhausted.connect(_on_builds_exhausted)


func set_spawn_transform(target_transform: Transform3D) -> void:
	_spawn_transform = target_transform


func on_entered_kill_zone() -> void:
	if _is_dying:
		return
	_is_dying = true

	if _held_ball != null:
		var ball: Basketball = _held_ball
		_held_ball = null
		ball.on_entered_kill_zone()

	trajectory_arc.clear_trajectory()
	_clear_power_up_effects()
	power_up_ended.emit()

	var manager: Node = get_tree().get_first_node_in_group("respawn_manager")
	if manager != null and manager.has_method("schedule_respawn"):
		var path: String = scene_file_path if not scene_file_path.is_empty() else SCENE_PATH
		manager.schedule_respawn(path, _spawn_transform, respawn_delay, {}, true)

	queue_free()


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

	if event.is_action_pressed("toggle_build_mode") and not event.is_echo():
		if build_controller.is_unlocked:
			var now_active: bool = build_controller.toggle_build_mode()
			if now_active and _ball_state == BallState.CHARGING:
				_enter_holding_state(false)
		return

	if event.is_action_pressed("select_build_1") and not event.is_echo():
		if build_controller.is_unlocked:
			build_controller.select_piece(BuildStructure.PieceType.WALL)
		return

	if event.is_action_pressed("select_build_2") and not event.is_echo():
		if build_controller.is_unlocked:
			build_controller.select_piece(BuildStructure.PieceType.RAMP)
		return

	if event.is_action_pressed("select_build_3") and not event.is_echo():
		if build_controller.is_unlocked:
			build_controller.select_piece(BuildStructure.PieceType.PYRAMID)
		return

	if event.is_action_pressed("hold_ball"):
		if _ball_state == BallState.DRIBBLING and _held_ball != null:
			_enter_holding_state()
		return

	if event.is_action_pressed("throw_ball"):
		if build_controller.is_build_mode_active:
			build_controller.try_confirm_build()
			return
		if _pistol_ammo > 0 and not _is_movement_locked():
			_pending_pistol_shot = true
			return
		if _ball_state == BallState.HOLDING and _held_ball != null:
			_enter_charging_state()
		return

	if event.is_action_released("throw_ball"):
		if _ball_state == BallState.CHARGING and _held_ball != null:
			_release_throw()
		return

	if _is_movement_locked() and not event.is_echo():
		_handle_flash_step_input(event)


func _physics_process(delta: float) -> void:
	_update_power_up(delta)
	_update_pending_flash_step(delta)
	_update_timers(delta)
	_apply_gravity(delta)
	_handle_jump()
	_handle_movement(delta)
	move_and_slide()
	if _pending_pistol_shot:
		_pending_pistol_shot = false
		_fire_pistol()
	_update_ball_and_hands(delta)
	_update_build_preview()
	_update_camera_effects(delta)


func apply_power_up(power_up: PowerUpData) -> void:
	if power_up == null:
		return

	_clear_power_up_effects()
	_active_power_up = power_up
	_power_up_duration = maxf(power_up.duration, 0.1)
	_power_up_time_remaining = _power_up_duration

	match power_up.type:
		PowerUpData.PowerUpType.SPEED_BOOST:
			_speed_multiplier = maxf(power_up.speed_multiplier, 1.0)
			_set_aura_active(true, power_up.aura_color)
		PowerUpData.PowerUpType.QUICK_BUILD:
			build_controller.unlock(power_up.max_builds, power_up.structure_lifetime)
		PowerUpData.PowerUpType.PISTOL:
			_pistol_ammo = maxi(power_up.ammo_count, 1)
			pistol_visual.visible = true
			weapon_state_changed.emit(true, _pistol_ammo)

	power_up_started.emit(power_up.display_name, _power_up_duration)


func can_pick_up_ball() -> bool:
	return _held_ball == null


func pick_up_ball(ball: Basketball) -> void:
	if _held_ball != null:
		return
	_held_ball = ball
	_ball_state = BallState.DRIBBLING
	_dribble_phase = 0.5
	_has_smoothed_dribble_floor = false
	_dribble_spin_angle = 0.0
	_charge_time = 0.0
	_charge_ratio = 0.0
	_held_ball.on_picked_up()


func _is_movement_locked() -> bool:
	return _ball_state == BallState.HOLDING or _ball_state == BallState.CHARGING


func _enter_holding_state(reset_flash_steps: bool = true) -> void:
	_ball_state = BallState.HOLDING
	_charge_time = 0.0
	_charge_ratio = 0.0
	_jump_buffer_timer = 0.0
	if reset_flash_steps:
		_flash_steps_remaining = max_flash_steps
		_cancel_flash_step()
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
	_flash_steps_remaining = 0
	_cancel_flash_step()
	trajectory_arc.clear_trajectory()

	ball_to_throw.on_thrown(release_position, launch_velocity, launch_spin, self, global_position)


func _toggle_mouse_capture() -> void:
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if _ball_state == BallState.CHARGING:
			_enter_holding_state(false)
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
	if _flash_step_timer > 0.0:
		return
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
		visual_root.rotation.y = lerp_angle(
			visual_root.rotation.y,
			camera_pivot.rotation.y,
			clampf(rotation_speed * delta, 0.0, 1.0)
		)
		if _flash_step_timer > 0.0:
			_process_flash_step(delta)
			return

		var stop_factor: float = clampf(ground_deceleration * 1.5 * delta, 0.0, 1.0)
		velocity.x = lerpf(velocity.x, 0.0, stop_factor)
		velocity.z = lerpf(velocity.z, 0.0, stop_factor)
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
	var effective_walk_speed: float = walk_speed * _speed_multiplier
	var effective_sprint_speed: float = sprint_speed * _speed_multiplier
	var target_speed: float = effective_sprint_speed if is_sprinting else effective_walk_speed
	var target_velocity: Vector3 = move_direction * target_speed

	var accel: float
	if is_on_floor():
		accel = ground_acceleration if move_direction.length_squared() > 0.0 else ground_deceleration
	else:
		accel = air_acceleration

	velocity.x = lerpf(velocity.x, target_velocity.x, clampf(accel * delta, 0.0, 1.0))
	velocity.z = lerpf(velocity.z, target_velocity.z, clampf(accel * delta, 0.0, 1.0))

	if _pistol_ammo > 0:
		visual_root.rotation.y = lerp_angle(
			visual_root.rotation.y,
			camera_pivot.rotation.y,
			clampf(rotation_speed * delta, 0.0, 1.0)
		)
	elif move_direction.length_squared() > 0.001:
		var target_yaw: float = atan2(-move_direction.x, -move_direction.z)
		visual_root.rotation.y = lerp_angle(
			visual_root.rotation.y,
			target_yaw,
			clampf(rotation_speed * delta, 0.0, 1.0)
		)


func _update_ball_and_hands(delta: float) -> void:
	var target_left_hand: Vector3 = PISTOL_LEFT_HAND_POS if _pistol_ammo > 0 else REST_LEFT_HAND_POS
	var target_right_hand: Vector3 = REST_RIGHT_HAND_POS

	match _ball_state:
		BallState.NONE:
			trajectory_arc.clear_trajectory()

		BallState.DRIBBLING:
			if _held_ball != null:
				var hand_target_y: float = _simulate_dynamic_dribble(delta)
				target_left_hand = PISTOL_LEFT_HAND_POS if _pistol_ammo > 0 else DRIBBLE_LEFT_HAND_POS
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
	var raw_floor_y: float = _sample_dribble_floor_y(hand_world_pos)

	if not _has_smoothed_dribble_floor:
		_smoothed_dribble_floor_y = raw_floor_y
		_has_smoothed_dribble_floor = true
	else:
		_smoothed_dribble_floor_y = lerpf(
			_smoothed_dribble_floor_y,
			raw_floor_y,
			clampf(dribble_floor_follow_speed * delta, 0.0, 1.0)
		)

	var floor_contact_y: float = maxf(_smoothed_dribble_floor_y, raw_floor_y)
	var top_contact_y: float = maxf(hand_contact_y, floor_contact_y + 0.1)

	var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
	var is_sprinting_now: bool = horizontal_speed > walk_speed + 0.5
	var frequency: float = dribble_sprint_frequency if is_sprinting_now else dribble_base_frequency
	_dribble_phase = fposmod(_dribble_phase + frequency * delta, 1.0)

	var bounce_ratio: float = 4.0 * _dribble_phase * (1.0 - _dribble_phase)
	var ball_y: float = lerpf(floor_contact_y, top_contact_y, bounce_ratio)

	var bounce_height: float = maxf(top_contact_y - floor_contact_y, 0.2)
	_dribble_spin_angle += dribble_spin_speed * maxf(bounce_height, 0.75) * delta
	_held_ball.global_position = Vector3(hand_world_pos.x, ball_y, hand_world_pos.z)
	_held_ball.global_basis = visual_root.global_basis * Basis(Vector3.RIGHT, -_dribble_spin_angle)

	var hand_curve: float = bounce_ratio * bounce_ratio
	return lerpf(dribble_hand_height - 0.12, dribble_hand_height + 0.08, hand_curve)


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


func _is_flat_throw_active() -> bool:
	return Input.is_action_pressed("sprint")


func _compute_aim_basis() -> Basis:
	var throw_pitch: float
	if _is_flat_throw_active():
		throw_pitch = clampf(
			spring_arm.rotation.x + deg_to_rad(flat_throw_pitch_offset_degrees),
			deg_to_rad(min_flat_throw_pitch_degrees),
			deg_to_rad(max_flat_throw_pitch_degrees)
		)
	else:
		throw_pitch = clampf(
			deg_to_rad(base_throw_pitch_degrees) + spring_arm.rotation.x * camera_pitch_influence,
			deg_to_rad(min_throw_pitch_degrees),
			deg_to_rad(max_throw_pitch_degrees)
		)
	return Basis(Vector3.UP, camera_pivot.rotation.y) * Basis(Vector3.RIGHT, throw_pitch)


func _compute_throw_velocity(charge_ratio: float) -> Vector3:
	var aim_basis: Basis = _compute_aim_basis()
	var throw_direction: Vector3 = (-aim_basis.z).normalized()
	var throw_speed: float = lerpf(min_throw_speed, max_throw_speed, clampf(charge_ratio, 0.0, 1.0))
	if _is_flat_throw_active():
		throw_speed *= flat_throw_speed_multiplier
	return throw_direction * throw_speed


func _compute_throw_spin() -> Vector3:
	var aim_basis: Basis = _compute_aim_basis()
	return aim_basis.x * throw_backspin_speed


func _handle_flash_step_input(event: InputEvent) -> void:
	if event.is_action_pressed("jump"):
		_flash_step_input_window = 0.0
		_pending_flash_input = Vector2.ZERO
		_try_start_flash_step(Vector3.UP, true)
		return

	var pressed_dir: Vector2 = Vector2.ZERO
	if event.is_action_pressed("move_forward"):
		pressed_dir = Vector2(0.0, -1.0)
	elif event.is_action_pressed("move_backward"):
		pressed_dir = Vector2(0.0, 1.0)
	elif event.is_action_pressed("move_left"):
		pressed_dir = Vector2(-1.0, 0.0)
	elif event.is_action_pressed("move_right"):
		pressed_dir = Vector2(1.0, 0.0)

	if pressed_dir == Vector2.ZERO:
		return
	if _flash_steps_remaining <= 0 or _flash_step_timer > 0.0:
		return

	var held_input: Vector2 = Input.get_vector(
		"move_left",
		"move_right",
		"move_forward",
		"move_backward"
	)

	if pressed_dir.x != 0.0:
		_pending_flash_input.x = pressed_dir.x
	elif _pending_flash_input.x == 0.0 and absf(held_input.x) > 0.5:
		_pending_flash_input.x = signf(held_input.x)

	if pressed_dir.y != 0.0:
		_pending_flash_input.y = pressed_dir.y
	elif _pending_flash_input.y == 0.0 and absf(held_input.y) > 0.5:
		_pending_flash_input.y = signf(held_input.y)

	if _pending_flash_input.x != 0.0 and _pending_flash_input.y != 0.0:
		_execute_pending_horizontal_flash_step()
	elif _flash_step_input_window <= 0.0:
		_flash_step_input_window = flash_step_diagonal_window


func _update_pending_flash_step(delta: float) -> void:
	if _flash_step_input_window <= 0.0:
		return
	if not _is_movement_locked():
		_flash_step_input_window = 0.0
		_pending_flash_input = Vector2.ZERO
		return

	_flash_step_input_window -= delta
	if _flash_step_input_window <= 0.0:
		_execute_pending_horizontal_flash_step()


func _execute_pending_horizontal_flash_step() -> void:
	var local_direction: Vector3 = Vector3(_pending_flash_input.x, 0.0, _pending_flash_input.y)
	_pending_flash_input = Vector2.ZERO
	_flash_step_input_window = 0.0
	if local_direction.length_squared() > 0.001:
		_try_start_flash_step(local_direction.normalized(), false)


func _try_start_flash_step(local_direction: Vector3, is_vertical: bool) -> void:
	if _flash_steps_remaining <= 0 or _flash_step_timer > 0.0:
		return

	_flash_steps_remaining -= 1
	_flash_step_timer = flash_step_duration
	_flash_step_is_vertical = is_vertical
	_after_image_timer = 0.0

	if is_vertical:
		_flash_step_velocity = Vector3(0.0, flash_step_vertical_speed, 0.0)
	else:
		var camera_yaw_basis: Basis = Basis(Vector3.UP, camera_pivot.rotation.y)
		var world_direction: Vector3 = (camera_yaw_basis * local_direction).normalized()
		var step_speed: float = flash_step_distance / maxf(flash_step_duration, 0.01)
		_flash_step_velocity = world_direction * step_speed

	_spawn_after_image()


func _process_flash_step(delta: float) -> void:
	_flash_step_timer = maxf(_flash_step_timer - delta, 0.0)
	_after_image_timer += delta
	if _after_image_timer >= after_image_interval:
		_after_image_timer = 0.0
		_spawn_after_image()

	velocity = _flash_step_velocity

	if _flash_step_timer <= 0.0:
		if _flash_step_is_vertical:
			velocity = Vector3(0.0, flash_step_vertical_end_velocity, 0.0)
		else:
			velocity.x = 0.0
			velocity.z = 0.0
		_flash_step_velocity = Vector3.ZERO
		_flash_step_is_vertical = false


func _cancel_flash_step() -> void:
	_flash_step_timer = 0.0
	_flash_step_velocity = Vector3.ZERO
	_flash_step_is_vertical = false
	_flash_step_input_window = 0.0
	_pending_flash_input = Vector2.ZERO
	_after_image_timer = 0.0


func _spawn_after_image() -> void:
	var parent_scene: Node = get_tree().current_scene
	if parent_scene == null:
		return

	var tint: Color = after_image_tint
	if _active_power_up != null:
		tint = Color(_active_power_up.aura_color.r, _active_power_up.aura_color.g, _active_power_up.aura_color.b, after_image_tint.a)

	var ghost: AfterImage = AfterImage.new()
	parent_scene.add_child(ghost)
	var meshes: Array[MeshInstance3D] = [body_mesh, visor_mesh, left_hand, right_hand]
	ghost.setup(meshes, tint, after_image_lifetime)


func _update_power_up(delta: float) -> void:
	if _active_power_up == null:
		return

	_power_up_time_remaining = maxf(_power_up_time_remaining - delta, 0.0)
	power_up_updated.emit(_power_up_time_remaining, _power_up_duration)

	if _power_up_time_remaining <= 0.0:
		_clear_power_up_effects()
		power_up_ended.emit()


func _clear_power_up_effects() -> void:
	_active_power_up = null
	_power_up_time_remaining = 0.0
	_power_up_duration = 0.0
	_speed_multiplier = 1.0
	_pistol_ammo = 0
	_pending_pistol_shot = false
	pistol_visual.visible = false
	weapon_state_changed.emit(false, 0)
	_set_aura_active(false)
	build_controller.lock()


func _fire_pistol() -> void:
	if _pistol_ammo <= 0:
		return

	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var ray_origin: Vector3 = camera.global_position
	var ray_dir: Vector3 = (-camera.global_transform.basis.z).normalized()
	var ray_end: Vector3 = ray_origin + ray_dir * gun_range

	var exclude_rids: Array[RID] = [get_rid()]
	if _held_ball != null:
		exclude_rids.append(_held_ball.get_rid())

	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		ray_origin,
		ray_end,
		1,
		exclude_rids
	)
	var hit: Dictionary = space_state.intersect_ray(query)

	var impact_point: Vector3 = ray_end
	var max_hit_dist: float = gun_range
	var hit_target: Node = null

	if not hit.is_empty():
		impact_point = hit["position"]
		max_hit_dist = ray_origin.distance_to(impact_point)
		hit_target = hit["collider"]

	if hit_target == null or not hit_target.has_method("on_shot"):
		var assisted: Dictionary = _find_assisted_shot_target(ray_origin, ray_dir, max_hit_dist)
		if not assisted.is_empty():
			hit_target = assisted["target"]
			impact_point = assisted["point"]

	var parent_scene: Node = get_tree().current_scene
	if parent_scene != null:
		var tracer: ShotTracer = ShotTracer.new()
		parent_scene.add_child(tracer)
		tracer.setup(pistol_muzzle.global_position, impact_point)

	if hit_target != null and hit_target.has_method("on_shot"):
		if hit_target is Basketball:
			(hit_target as Basketball).on_shot(ray_dir, gun_ball_launch_speed, self)
		else:
			hit_target.on_shot(impact_point, ray_dir)

	_pistol_ammo -= 1
	if _pistol_ammo <= 0:
		_clear_power_up_effects()
		power_up_ended.emit()
	else:
		weapon_state_changed.emit(true, _pistol_ammo)


func _find_assisted_shot_target(ray_origin: Vector3, ray_dir: Vector3, max_dist: float) -> Dictionary:
	var best_dist: float = max_dist
	var best_target: Node = null
	var best_point: Vector3 = Vector3.ZERO

	var candidates: Array[Node] = []
	candidates.append_array(get_tree().get_nodes_in_group("npc"))
	candidates.append_array(get_tree().get_nodes_in_group("basketball"))

	for candidate: Node in candidates:
		if not (candidate is Node3D) or not is_instance_valid(candidate):
			continue
		if candidate == _held_ball:
			continue
		if candidate is Basketball and (candidate as Basketball).is_held:
			continue

		var target_center: Vector3
		var target_radius: float
		if candidate is Basketball:
			target_center = (candidate as Node3D).global_position
			target_radius = (candidate as Basketball).ball_radius + gun_target_assist_radius
		else:
			target_center = (candidate as Node3D).global_position + Vector3(0.0, 0.95, 0.0)
			target_radius = 0.5 + gun_target_assist_radius

		var to_target: Vector3 = target_center - ray_origin
		var proj: float = to_target.dot(ray_dir)
		if proj <= 0.2 or proj >= best_dist:
			continue

		var closest_point: Vector3 = ray_origin + ray_dir * proj
		if closest_point.distance_to(target_center) <= target_radius:
			best_dist = proj
			best_target = candidate
			best_point = target_center

	if best_target == null:
		return {}
	return {
		"target": best_target,
		"point": best_point,
	}


func _update_build_preview() -> void:
	if not build_controller.is_build_mode_active:
		return
	var exclude_rids: Array[RID] = [get_rid()]
	if _held_ball != null:
		exclude_rids.append(_held_ball.get_rid())
	build_controller.update_preview(camera, camera_pivot.rotation.y, exclude_rids)


func _on_build_state_changed(
	is_unlocked: bool,
	is_active: bool,
	selected_piece: int,
	remaining_builds: int,
	max_builds: int
) -> void:
	build_state_changed.emit(is_unlocked, is_active, selected_piece, remaining_builds, max_builds)


func _on_builds_exhausted() -> void:
	if _active_power_up != null and _active_power_up.type == PowerUpData.PowerUpType.QUICK_BUILD:
		_clear_power_up_effects()
		power_up_ended.emit()


func _set_aura_active(active: bool, color: Color = Color(1.0, 0.84, 0.14, 1.0)) -> void:
	power_up_aura.visible = active
	aura_particles.emitting = active
	aura_light.light_color = color
	if aura_shell.mesh != null:
		var mat: Material = aura_shell.mesh.surface_get_material(0)
		if mat is ShaderMaterial:
			(mat as ShaderMaterial).set_shader_parameter("aura_color", color)


func _update_camera_effects(delta: float) -> void:
	var horizontal_speed: float = Vector2(velocity.x, velocity.z).length()
	var is_actively_sprinting: bool = (
		not _is_movement_locked()
		and Input.is_action_pressed("sprint")
		and horizontal_speed > walk_speed * _speed_multiplier + 0.5
	)
	var is_speed_boosted: bool = _speed_multiplier > 1.01 and horizontal_speed > 0.5 and not _is_movement_locked()
	var target_fov: float = base_fov
	if is_actively_sprinting and is_speed_boosted:
		target_fov = sprint_fov + 5.0
	elif is_actively_sprinting or is_speed_boosted:
		target_fov = sprint_fov
	camera.fov = lerpf(camera.fov, target_fov, clampf(fov_lerp_speed * delta, 0.0, 1.0))

	var should_offset_camera: bool = _is_movement_locked() or _pistol_ammo > 0
	var target_offset_x: float = aim_camera_offset_x if should_offset_camera else 0.0
	spring_arm.position.x = lerpf(
		spring_arm.position.x,
		target_offset_x,
		clampf(camera_offset_lerp_speed * delta, 0.0, 1.0)
	)
