class_name TrajectoryArc
extends MeshInstance3D

@export var line_width: float = 0.07
@export var max_simulation_time: float = 4.0
@export var physics_substep: float = 1.0 / 60.0
@export var sample_interval: int = 2
@export var collision_mask: int = 1
@export var landing_ring_inner_radius: float = 0.14
@export var landing_ring_outer_radius: float = 0.24
@export var landing_ring_segments: int = 20
@export var low_power_color: Color = Color(0.45, 0.96, 0.45, 0.65)
@export var mid_power_color: Color = Color(1.0, 0.92, 0.2, 0.72)
@export var high_power_color: Color = Color(1.0, 0.22, 0.18, 0.82)

var _immediate_mesh: ImmediateMesh
var _material: StandardMaterial3D


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_immediate_mesh = ImmediateMesh.new()
	mesh = _immediate_mesh

	_material = StandardMaterial3D.new()
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_material.albedo_color = low_power_color

	visible = false


func update_trajectory(
	start_position: Vector3,
	launch_velocity: Vector3,
	gravity: float,
	linear_damp: float,
	charge_ratio: float,
	camera_position: Vector3,
	exclude_rids: Array[RID]
) -> void:
	var clamped_charge: float = clampf(charge_ratio, 0.0, 1.0)
	_material.albedo_color = _evaluate_power_color(clamped_charge)

	var simulation_result: Dictionary = _simulate_arc(
		start_position,
		launch_velocity,
		gravity,
		linear_damp,
		exclude_rids
	)
	var points: PackedVector3Array = simulation_result["points"]

	_immediate_mesh.clear_surfaces()
	if points.size() < 2:
		visible = false
		return

	_append_ribbon_surface(points, camera_position)

	if simulation_result["has_hit"]:
		_append_landing_ring_surface(
			simulation_result["hit_position"],
			simulation_result["hit_normal"]
		)

	visible = true


func clear_trajectory() -> void:
	visible = false
	if _immediate_mesh != null:
		_immediate_mesh.clear_surfaces()


func _evaluate_power_color(charge_ratio: float) -> Color:
	if charge_ratio < 0.5:
		return low_power_color.lerp(mid_power_color, charge_ratio * 2.0)
	return mid_power_color.lerp(high_power_color, (charge_ratio - 0.5) * 2.0)


func _simulate_arc(
	start_position: Vector3,
	launch_velocity: Vector3,
	gravity: float,
	linear_damp: float,
	exclude_rids: Array[RID]
) -> Dictionary:
	var points: PackedVector3Array = PackedVector3Array()
	points.append(start_position)

	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var current_position: Vector3 = start_position
	var last_sample_position: Vector3 = start_position
	var current_velocity: Vector3 = launch_velocity
	var total_steps: int = int(max_simulation_time / physics_substep)
	var damp_factor: float = maxf(0.0, 1.0 - linear_damp * physics_substep)

	var has_hit: bool = false
	var hit_position: Vector3 = Vector3.ZERO
	var hit_normal: Vector3 = Vector3.UP

	for step_index: int in range(1, total_steps + 1):
		current_velocity.y -= gravity * physics_substep
		current_velocity *= damp_factor
		current_position += current_velocity * physics_substep

		if step_index % sample_interval == 0 or step_index == total_steps:
			var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				last_sample_position,
				current_position,
				collision_mask,
				exclude_rids
			)
			var hit: Dictionary = space_state.intersect_ray(query)
			if not hit.is_empty():
				has_hit = true
				hit_position = hit["position"]
				hit_normal = hit["normal"]
				points.append(hit_position)
				break

			points.append(current_position)
			last_sample_position = current_position

	return {
		"points": points,
		"has_hit": has_hit,
		"hit_position": hit_position,
		"hit_normal": hit_normal,
	}


func _append_ribbon_surface(points: PackedVector3Array, camera_position: Vector3) -> void:
	var half_width: float = line_width * 0.5
	_immediate_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _material)

	var last_index: int = points.size() - 1
	for i: int in range(points.size()):
		var point: Vector3 = points[i]
		var tangent: Vector3
		if i == 0:
			tangent = (points[1] - points[0]).normalized()
		elif i == last_index:
			tangent = (points[last_index] - points[last_index - 1]).normalized()
		else:
			tangent = (points[i + 1] - points[i - 1]).normalized()

		var to_camera: Vector3 = (camera_position - point).normalized()
		var side: Vector3 = tangent.cross(to_camera)
		if side.length_squared() < 0.0001:
			side = Vector3.RIGHT
		else:
			side = side.normalized()

		_immediate_mesh.surface_add_vertex(point - side * half_width)
		_immediate_mesh.surface_add_vertex(point + side * half_width)

	_immediate_mesh.surface_end()


func _append_landing_ring_surface(hit_position: Vector3, hit_normal: Vector3) -> void:
	var normal: Vector3 = hit_normal.normalized()
	var center: Vector3 = hit_position + normal * 0.025
	var up_reference: Vector3 = Vector3.UP if absf(normal.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	var tangent_a: Vector3 = normal.cross(up_reference).normalized()
	var tangent_b: Vector3 = normal.cross(tangent_a).normalized()

	_immediate_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP, _material)
	for i: int in range(landing_ring_segments + 1):
		var angle: float = TAU * float(i) / float(landing_ring_segments)
		var radial_dir: Vector3 = tangent_a * cos(angle) + tangent_b * sin(angle)
		_immediate_mesh.surface_add_vertex(center + radial_dir * landing_ring_inner_radius)
		_immediate_mesh.surface_add_vertex(center + radial_dir * landing_ring_outer_radius)
	_immediate_mesh.surface_end()
