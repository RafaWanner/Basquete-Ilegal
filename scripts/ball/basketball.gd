class_name Basketball
extends RigidBody3D

const SCENE_PATH: String = "res://scenes/ball/basketball.tscn"

@export var ball_radius: float = 0.14
@export var pickup_cooldown_duration: float = 0.35
@export var respawn_delay: float = 2.0

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var pickup_area: Area3D = $PickupArea

var is_held: bool = false
var last_throw_origin: Vector3 = Vector3.ZERO
var _can_break_structure: bool = false
var _last_thrower: Node = null
var _pickup_cooldown: float = 0.0
var _spawn_transform: Transform3D
var _is_dying: bool = false


func _ready() -> void:
	add_to_group("basketball")
	_spawn_transform = global_transform
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_body_entered)
	pickup_area.body_entered.connect(_on_pickup_area_body_entered)


func set_spawn_transform(target_transform: Transform3D) -> void:
	_spawn_transform = target_transform


func _physics_process(delta: float) -> void:
	if is_held:
		return

	if _pickup_cooldown > 0.0:
		_pickup_cooldown = maxf(_pickup_cooldown - delta, 0.0)
		return

	for body: Node3D in pickup_area.get_overlapping_bodies():
		if _try_give_to_body(body):
			break


func on_picked_up() -> void:
	is_held = true
	_can_break_structure = false
	_last_thrower = null
	_pickup_cooldown = 0.0
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	freeze = true
	collision_shape.set_deferred("disabled", true)
	pickup_area.set_deferred("monitoring", false)


func on_thrown(
	start_position: Vector3,
	launch_velocity: Vector3,
	launch_spin: Vector3,
	thrower: Node = null,
	throw_origin: Vector3 = Vector3.INF
) -> void:
	is_held = false
	_can_break_structure = true
	_last_thrower = thrower
	last_throw_origin = start_position if throw_origin == Vector3.INF else throw_origin
	_pickup_cooldown = pickup_cooldown_duration
	global_position = start_position
	collision_shape.disabled = false
	freeze = false
	linear_velocity = launch_velocity
	angular_velocity = launch_spin
	pickup_area.monitoring = true


func on_shot(shot_direction: Vector3, launch_speed: float = 32.0, shooter: Node = null) -> void:
	if is_held or _is_dying:
		return

	var flat_or_aimed_dir: Vector3 = (shot_direction.normalized() + Vector3.UP * 0.24).normalized()
	_can_break_structure = true
	_last_thrower = shooter
	last_throw_origin = global_position
	_pickup_cooldown = pickup_cooldown_duration
	freeze = false
	linear_velocity = flat_or_aimed_dir * launch_speed
	angular_velocity = Vector3.UP.cross(flat_or_aimed_dir).normalized() * 14.0


func on_entered_kill_zone() -> void:
	if _is_dying:
		return
	_is_dying = true

	var manager: Node = get_tree().get_first_node_in_group("respawn_manager")
	if manager != null and manager.has_method("schedule_respawn"):
		var path: String = scene_file_path if not scene_file_path.is_empty() else SCENE_PATH
		manager.schedule_respawn(path, _spawn_transform, respawn_delay, {}, false)

	queue_free()


func _on_body_entered(body: Node) -> void:
	if is_held or not _can_break_structure:
		return
	if body == _last_thrower and _pickup_cooldown > 0.0:
		return

	_can_break_structure = false
	if body.has_method("destroy_on_ball_impact"):
		body.destroy_on_ball_impact()


func _on_pickup_area_body_entered(body: Node3D) -> void:
	if is_held or _pickup_cooldown > 0.0:
		return
	_try_give_to_body(body)


func _try_give_to_body(body: Node3D) -> bool:
	if body == self:
		return false
	if body.has_method("can_pick_up_ball") and body.can_pick_up_ball():
		body.pick_up_ball(self)
		return true
	return false
