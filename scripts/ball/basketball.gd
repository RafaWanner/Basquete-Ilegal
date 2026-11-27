class_name Basketball
extends RigidBody3D

@export var ball_radius: float = 0.14
@export var pickup_cooldown_duration: float = 0.35

@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var pickup_area: Area3D = $PickupArea

var is_held: bool = false
var last_throw_origin: Vector3 = Vector3.ZERO
var _can_break_structure: bool = false
var _last_thrower: Node = null
var _pickup_cooldown: float = 0.0


func _ready() -> void:
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	body_entered.connect(_on_body_entered)
	pickup_area.body_entered.connect(_on_pickup_area_body_entered)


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
