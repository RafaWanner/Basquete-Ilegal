class_name PowerUpBox
extends Node3D

const DEFAULT_POWER_UP_POOL: Array[PowerUpData] = [
	preload("res://resources/powerups/speed_boost.tres"),
	preload("res://resources/powerups/quick_build.tres"),
	preload("res://resources/powerups/pistol.tres"),
]

@export var power_up_pool: Array[PowerUpData] = []
@export var respawn_delay: float = 6.0
@export var base_hover_height: float = 1.05
@export var bob_amplitude: float = 0.24
@export var bob_speed: float = 2.4
@export var rotation_speed: float = 1.6
@export var min_ring_scale: float = 0.78
@export var max_ring_scale: float = 1.22

@onready var box_pivot: Node3D = $BoxPivot
@onready var ground_ring: MeshInstance3D = $GroundRing
@onready var pickup_area: Area3D = $PickupArea

var _elapsed_time: float = 0.0
var _collected: bool = false
var _respawn_timer: float = 0.0
var _pop_in_timer: float = 0.0


func _ready() -> void:
	pickup_area.body_entered.connect(_on_pickup_area_body_entered)
	_update_animation(0.0)


func _process(delta: float) -> void:
	if _collected:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			_respawn_box()
		return

	if _pop_in_timer > 0.0:
		_pop_in_timer = maxf(_pop_in_timer - delta, 0.0)
		var progress: float = 1.0 - (_pop_in_timer / 0.25)
		box_pivot.scale = Vector3.ONE * clampf(progress, 0.05, 1.0)
	else:
		box_pivot.scale = Vector3.ONE

	_update_animation(delta)


func _update_animation(delta: float) -> void:
	_elapsed_time += delta
	var bob_sine: float = sin(_elapsed_time * bob_speed)
	var bob_factor: float = (bob_sine + 1.0) * 0.5

	box_pivot.position.y = base_hover_height + bob_sine * bob_amplitude
	box_pivot.rotate_y(rotation_speed * delta)

	var ring_scale: float = lerpf(min_ring_scale, max_ring_scale, bob_factor)
	ground_ring.scale = Vector3(ring_scale, 1.0, ring_scale)


func _on_pickup_area_body_entered(body: Node3D) -> void:
	if _collected:
		return
	if not body.has_method("apply_power_up"):
		return

	_collected = true
	_respawn_timer = respawn_delay
	box_pivot.visible = false
	ground_ring.visible = false
	pickup_area.set_deferred("monitoring", false)

	var selected_power_up: PowerUpData = _pick_random_power_up()
	body.apply_power_up(selected_power_up)


func _respawn_box() -> void:
	_collected = false
	_pop_in_timer = 0.25
	box_pivot.scale = Vector3.ONE * 0.05
	box_pivot.visible = true
	ground_ring.visible = true
	pickup_area.monitoring = true


func _pick_random_power_up() -> PowerUpData:
	var valid_pool: Array[PowerUpData] = []
	for item: PowerUpData in power_up_pool:
		if item != null:
			valid_pool.append(item)

	if valid_pool.is_empty():
		return DEFAULT_POWER_UP_POOL.pick_random()

	return valid_pool.pick_random()
