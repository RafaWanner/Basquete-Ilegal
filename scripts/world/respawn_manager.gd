class_name RespawnManager
extends Node

@export var fallback_camera_path: NodePath

var _fallback_camera: Camera3D = null


func _ready() -> void:
	add_to_group("respawn_manager")
	if not fallback_camera_path.is_empty():
		_fallback_camera = get_node_or_null(fallback_camera_path) as Camera3D


func schedule_respawn(
	scene_path: String,
	spawn_transform: Transform3D,
	delay: float,
	extra_properties: Dictionary = {},
	is_player: bool = false
) -> void:
	if scene_path.is_empty():
		return

	if is_player and _fallback_camera != null:
		_fallback_camera.current = true

	var wait_time: float = maxf(delay, 0.1)
	var timer: SceneTreeTimer = get_tree().create_timer(wait_time)
	timer.timeout.connect(_spawn_entity.bind(scene_path, spawn_transform, extra_properties, is_player))


func _spawn_entity(
	scene_path: String,
	spawn_transform: Transform3D,
	extra_properties: Dictionary,
	is_player: bool
) -> void:
	var packed_scene: PackedScene = load(scene_path) as PackedScene
	if packed_scene == null:
		return

	var parent_scene: Node = get_tree().current_scene
	if parent_scene == null:
		return

	var instance: Node3D = packed_scene.instantiate() as Node3D
	if instance == null:
		return

	for key: String in extra_properties:
		instance.set(key, extra_properties[key])

	parent_scene.add_child(instance)
	instance.global_transform = spawn_transform
	if instance.has_method("set_spawn_transform"):
		instance.set_spawn_transform(spawn_transform)

	if is_player and _fallback_camera != null:
		_fallback_camera.current = false
