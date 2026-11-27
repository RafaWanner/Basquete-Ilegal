class_name PatrolNPC
extends CharacterBody3D

const SCENE_PATH: String = "res://scenes/npc/patrol_npc.tscn"

@export var patrol_axis: Vector3 = Vector3.RIGHT
@export var patrol_half_distance: float = 6.0
@export var move_speed: float = 3.6
@export var rotation_speed: float = 10.0
@export var respawn_delay: float = 3.0

@onready var visual_root: Node3D = $VisualRoot

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _spawn_transform: Transform3D
var _patrol_center: Vector3
var _patrol_dir: Vector3 = Vector3.RIGHT
var _travel_sign: float = 1.0
var _is_dying: bool = false


func _ready() -> void:
	add_to_group("npc")
	_spawn_transform = global_transform
	_patrol_center = global_position
	var flat_axis: Vector3 = Vector3(patrol_axis.x, 0.0, patrol_axis.z)
	_patrol_dir = flat_axis.normalized() if flat_axis.length_squared() > 0.001 else Vector3.RIGHT


func set_spawn_transform(target_transform: Transform3D) -> void:
	_spawn_transform = target_transform
	_patrol_center = target_transform.origin


func _physics_process(delta: float) -> void:
	if _is_dying:
		return

	if not is_on_floor():
		velocity.y -= _gravity * 1.6 * delta

	var offset_along_axis: float = (global_position - _patrol_center).dot(_patrol_dir)
	if offset_along_axis >= patrol_half_distance and _travel_sign > 0.0:
		_travel_sign = -1.0
	elif offset_along_axis <= -patrol_half_distance and _travel_sign < 0.0:
		_travel_sign = 1.0

	var move_dir: Vector3 = _patrol_dir * _travel_sign
	velocity.x = move_dir.x * move_speed
	velocity.z = move_dir.z * move_speed

	move_and_slide()

	if is_on_wall():
		_travel_sign = -_travel_sign

	var target_yaw: float = atan2(-move_dir.x, -move_dir.z)
	visual_root.rotation.y = lerp_angle(
		visual_root.rotation.y,
		target_yaw,
		clampf(rotation_speed * delta, 0.0, 1.0)
	)


func on_shot(_hit_position: Vector3, _shot_direction: Vector3) -> void:
	if _is_dying:
		return
	_is_dying = true

	var parent_scene: Node = get_tree().current_scene
	if parent_scene != null:
		var explosion: BloodExplosion = BloodExplosion.new()
		parent_scene.add_child(explosion)
		explosion.trigger(global_position + Vector3(0.0, 1.0, 0.0))

	_schedule_respawn(respawn_delay)
	queue_free()


func on_entered_kill_zone() -> void:
	if _is_dying:
		return
	_is_dying = true
	_schedule_respawn(respawn_delay)
	queue_free()


func _schedule_respawn(delay: float) -> void:
	var manager: Node = get_tree().get_first_node_in_group("respawn_manager")
	if manager == null or not manager.has_method("schedule_respawn"):
		return

	var path: String = scene_file_path if not scene_file_path.is_empty() else SCENE_PATH
	var extra_props: Dictionary = {
		"patrol_axis": patrol_axis,
		"patrol_half_distance": patrol_half_distance,
		"move_speed": move_speed,
		"respawn_delay": respawn_delay,
	}
	manager.schedule_respawn(path, _spawn_transform, delay, extra_props, false)
