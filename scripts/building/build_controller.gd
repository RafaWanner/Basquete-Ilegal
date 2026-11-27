class_name BuildController
extends Node3D

signal build_state_changed(
	is_unlocked: bool,
	is_active: bool,
	selected_piece: int,
	remaining_builds: int,
	max_builds: int
)
signal builds_exhausted()

@export var max_build_range: float = 11.0
@export var default_air_build_distance: float = 6.0
@export var build_collision_mask: int = 1
@export var valid_ghost_color: Color = Color(0.24, 0.74, 1.0, 0.42)
@export var invalid_ghost_color: Color = Color(1.0, 0.24, 0.24, 0.48)

var is_unlocked: bool = false
var is_build_mode_active: bool = false
var selected_piece: BuildStructure.PieceType = BuildStructure.PieceType.WALL
var remaining_builds: int = 0
var max_build_charges: int = 3

var _structure_lifetime: float = 12.0
var _ghost_root: Node3D
var _ghost_material: StandardMaterial3D
var _ghost_visuals: Dictionary = {}

var _ghost_position: Vector3 = Vector3.ZERO
var _ghost_yaw: float = 0.0
var _current_slot_key: String = ""
var _is_current_placement_valid: bool = false


func _ready() -> void:
	_setup_ghost_preview()


func unlock(max_builds: int, structure_lifetime: float) -> void:
	is_unlocked = true
	is_build_mode_active = false
	max_build_charges = maxi(max_builds, 1)
	remaining_builds = max_build_charges
	_structure_lifetime = maxf(structure_lifetime, 1.0)
	_ghost_root.visible = false
	_emit_state()


func lock() -> void:
	is_unlocked = false
	is_build_mode_active = false
	remaining_builds = 0
	_ghost_root.visible = false
	_emit_state()


func toggle_build_mode() -> bool:
	if not is_unlocked or remaining_builds <= 0:
		return false

	is_build_mode_active = not is_build_mode_active
	_ghost_root.visible = is_build_mode_active
	_update_visible_ghost_mesh()
	_emit_state()
	return is_build_mode_active


func select_piece(piece_type: BuildStructure.PieceType) -> void:
	if not is_unlocked:
		return

	selected_piece = piece_type
	_update_visible_ghost_mesh()
	_emit_state()


func update_preview(camera: Camera3D, camera_yaw: float, exclude_rids: Array[RID]) -> void:
	if not is_unlocked or not is_build_mode_active or remaining_builds <= 0:
		_ghost_root.visible = false
		return

	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var ray_origin: Vector3 = camera.global_position
	var ray_dir: Vector3 = -camera.global_transform.basis.z
	var ray_end: Vector3 = ray_origin + ray_dir * max_build_range

	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		ray_origin,
		ray_end,
		build_collision_mask,
		exclude_rids
	)
	var hit: Dictionary = space_state.intersect_ray(query)

	var aim_point: Vector3
	if not hit.is_empty():
		aim_point = hit["position"] + hit["normal"] * 0.25
	else:
		aim_point = ray_origin + ray_dir * default_air_build_distance

	var cx: int = roundi(aim_point.x / BuildStructure.GRID_XZ)
	var cy: int = maxi(floori((aim_point.y + 0.05) / BuildStructure.GRID_Y), 0)
	var cz: int = roundi(aim_point.z / BuildStructure.GRID_XZ)
	var cell_origin: Vector3 = Vector3(
		float(cx) * BuildStructure.GRID_XZ,
		float(cy) * BuildStructure.GRID_Y,
		float(cz) * BuildStructure.GRID_XZ
	)

	var facing_steps: int = roundi(camera_yaw / (PI * 0.5))
	var snapped_yaw: float = float(facing_steps) * (PI * 0.5)

	if selected_piece == BuildStructure.PieceType.WALL:
		var edge_offset: Vector3 = Basis(Vector3.UP, snapped_yaw) * Vector3(0.0, 0.0, -BuildStructure.GRID_XZ * 0.5)
		_ghost_position = cell_origin + edge_offset
		_ghost_yaw = snapped_yaw
		var ex2: int = roundi(_ghost_position.x * 2.0 / BuildStructure.GRID_XZ)
		var ez2: int = roundi(_ghost_position.z * 2.0 / BuildStructure.GRID_XZ)
		var axis: int = posmod(facing_steps, 2)
		_current_slot_key = "wall:%d,%d,%d:%d" % [ex2, cy, ez2, axis]
	else:
		_ghost_position = cell_origin
		_ghost_yaw = snapped_yaw
		_current_slot_key = "cell:%d,%d,%d" % [cx, cy, cz]

	_is_current_placement_valid = not BuildStructure.is_slot_occupied(_current_slot_key)

	_ghost_root.global_position = _ghost_position
	_ghost_root.rotation = Vector3(0.0, _ghost_yaw, 0.0)
	_ghost_material.albedo_color = valid_ghost_color if _is_current_placement_valid else invalid_ghost_color
	_ghost_root.visible = true


func try_confirm_build() -> bool:
	if not is_unlocked or not is_build_mode_active or remaining_builds <= 0:
		return false
	if not _is_current_placement_valid or _current_slot_key == "":
		return false

	var parent_scene: Node = get_tree().current_scene
	if parent_scene == null:
		return false

	var structure: BuildStructure = BuildStructure.new()
	parent_scene.add_child(structure)
	structure.global_position = _ghost_position
	structure.rotation = Vector3(0.0, _ghost_yaw, 0.0)
	structure.setup(selected_piece, _current_slot_key, _structure_lifetime)

	remaining_builds -= 1
	_is_current_placement_valid = false
	_emit_state()

	if remaining_builds <= 0:
		is_build_mode_active = false
		_ghost_root.visible = false
		builds_exhausted.emit()

	return true


func _setup_ghost_preview() -> void:
	_ghost_root = Node3D.new()
	_ghost_root.name = "BuildGhostPreview"
	_ghost_root.top_level = true
	_ghost_root.visible = false
	add_child(_ghost_root)

	_ghost_material = StandardMaterial3D.new()
	_ghost_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ghost_material.albedo_color = valid_ghost_color

	var piece_types: Array[BuildStructure.PieceType] = [
		BuildStructure.PieceType.WALL,
		BuildStructure.PieceType.RAMP,
		BuildStructure.PieceType.PYRAMID,
	]
	for p_type: BuildStructure.PieceType in piece_types:
		var visual: Node3D = BuildStructure.create_piece_visual(p_type, _ghost_material)
		for child: Node in visual.get_children():
			if child is GeometryInstance3D:
				(child as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		visual.visible = (p_type == selected_piece)
		_ghost_root.add_child(visual)
		_ghost_visuals[p_type] = visual


func _update_visible_ghost_mesh() -> void:
	for p_type: BuildStructure.PieceType in _ghost_visuals:
		var visual: Node3D = _ghost_visuals[p_type]
		visual.visible = (p_type == selected_piece)


func _emit_state() -> void:
	build_state_changed.emit(
		is_unlocked,
		is_build_mode_active,
		int(selected_piece),
		remaining_builds,
		max_build_charges
	)
