class_name BuildStructure
extends StaticBody3D

enum PieceType {
	WALL,
	RAMP,
	PYRAMID,
}

const GRID_XZ: float = 3.2
const GRID_Y: float = 2.6
const WALL_THICKNESS: float = 0.22
const RAMP_THICKNESS: float = 0.18
const PYRAMID_WALL_INSET: float = 0.14
const PYRAMID_APEX_INSET: float = 0.20

const FRESH_COLOR: Color = Color(0.84, 0.56, 0.24, 1.0)
const FADED_COLOR: Color = Color(0.62, 0.62, 0.64, 1.0)

static var _occupied_slots: Dictionary = {}

var piece_type: PieceType = PieceType.WALL
var slot_key: String = ""

var _total_lifetime: float = 12.0
var _remaining_lifetime: float = 12.0
var _material: StandardMaterial3D
var _is_destroying: bool = false


static func is_slot_occupied(key: String) -> bool:
	if not _occupied_slots.has(key):
		return false
	var occupant: Variant = _occupied_slots[key]
	if is_instance_valid(occupant):
		return true
	_occupied_slots.erase(key)
	return false


static func create_piece_visual(target_type: PieceType, material: Material) -> Node3D:
	var holder: Node3D = Node3D.new()
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()

	match target_type:
		PieceType.WALL:
			var box: BoxMesh = BoxMesh.new()
			box.size = Vector3(GRID_XZ, GRID_Y, WALL_THICKNESS)
			box.material = material
			mesh_instance.mesh = box
			mesh_instance.position = Vector3(0.0, GRID_Y * 0.5, 0.0)

		PieceType.RAMP:
			var ramp_length: float = sqrt(GRID_XZ * GRID_XZ + GRID_Y * GRID_Y)
			var ramp_angle: float = atan2(GRID_Y, GRID_XZ)
			var ramp_box: BoxMesh = BoxMesh.new()
			ramp_box.size = Vector3(GRID_XZ, RAMP_THICKNESS, ramp_length)
			ramp_box.material = material
			mesh_instance.mesh = ramp_box
			mesh_instance.position = Vector3(0.0, GRID_Y * 0.5, 0.0)
			mesh_instance.rotation.x = ramp_angle

		PieceType.PYRAMID:
			var pyramid_mesh: ArrayMesh = build_hollow_pyramid_mesh()
			mesh_instance.mesh = pyramid_mesh
			mesh_instance.material_override = material

	holder.add_child(mesh_instance)
	return holder


static func build_hollow_pyramid_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half: float = GRID_XZ * 0.5
	var inner_half: float = half - PYRAMID_WALL_INSET

	var outer_corners: Array[Vector3] = [
		Vector3(-half, 0.0, half),
		Vector3(half, 0.0, half),
		Vector3(half, 0.0, -half),
		Vector3(-half, 0.0, -half),
	]
	var inner_corners: Array[Vector3] = [
		Vector3(-inner_half, 0.0, inner_half),
		Vector3(inner_half, 0.0, inner_half),
		Vector3(inner_half, 0.0, -inner_half),
		Vector3(-inner_half, 0.0, -inner_half),
	]
	var outer_apex: Vector3 = Vector3(0.0, GRID_Y, 0.0)
	var inner_apex: Vector3 = Vector3(0.0, GRID_Y - PYRAMID_APEX_INSET, 0.0)

	for i: int in range(4):
		var next_i: int = (i + 1) % 4
		var a_out: Vector3 = outer_corners[i]
		var b_out: Vector3 = outer_corners[next_i]
		var a_in: Vector3 = inner_corners[i]
		var b_in: Vector3 = inner_corners[next_i]

		# Outer sloped face (CW viewed from outside)
		st.add_vertex(a_out)
		st.add_vertex(outer_apex)
		st.add_vertex(b_out)

		# Inner sloped face (CW viewed from inside)
		st.add_vertex(b_in)
		st.add_vertex(inner_apex)
		st.add_vertex(a_in)

		# Narrow bottom rim (leaves interior hollow with no base)
		st.add_vertex(a_out)
		st.add_vertex(b_out)
		st.add_vertex(b_in)

		st.add_vertex(a_out)
		st.add_vertex(b_in)
		st.add_vertex(a_in)

	st.generate_normals()
	return st.commit()


func setup(target_type: PieceType, key: String, lifetime: float) -> void:
	piece_type = target_type
	slot_key = key
	_total_lifetime = maxf(lifetime, 1.0)
	_remaining_lifetime = _total_lifetime
	_occupied_slots[slot_key] = self

	_material = StandardMaterial3D.new()
	_material.albedo_color = FRESH_COLOR
	_material.roughness = 0.72

	var visual: Node3D = create_piece_visual(piece_type, _material)
	add_child(visual)

	_add_collision_shape()


func _process(delta: float) -> void:
	_remaining_lifetime -= delta
	if _remaining_lifetime <= 0.0:
		queue_free()
		return

	var elapsed_ratio: float = 1.0 - clampf(_remaining_lifetime / _total_lifetime, 0.0, 1.0)
	var faded_color: Color = FRESH_COLOR.lerp(FADED_COLOR, elapsed_ratio)

	if elapsed_ratio > 0.7:
		var alpha_progress: float = (elapsed_ratio - 0.7) / 0.3
		faded_color.a = lerpf(1.0, 0.28, alpha_progress)
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	else:
		faded_color.a = 1.0

	_material.albedo_color = faded_color


func destroy_on_ball_impact() -> void:
	if _is_destroying:
		return
	_is_destroying = true
	queue_free()


func _exit_tree() -> void:
	if slot_key != "" and _occupied_slots.get(slot_key) == self:
		_occupied_slots.erase(slot_key)


func _add_collision_shape() -> void:
	var collision: CollisionShape3D = CollisionShape3D.new()

	match piece_type:
		PieceType.WALL:
			var box_shape: BoxShape3D = BoxShape3D.new()
			box_shape.size = Vector3(GRID_XZ, GRID_Y, WALL_THICKNESS)
			collision.shape = box_shape
			collision.position = Vector3(0.0, GRID_Y * 0.5, 0.0)

		PieceType.RAMP:
			var ramp_length: float = sqrt(GRID_XZ * GRID_XZ + GRID_Y * GRID_Y)
			var ramp_angle: float = atan2(GRID_Y, GRID_XZ)
			var ramp_shape: BoxShape3D = BoxShape3D.new()
			ramp_shape.size = Vector3(GRID_XZ, RAMP_THICKNESS, ramp_length)
			collision.shape = ramp_shape
			collision.position = Vector3(0.0, GRID_Y * 0.5, 0.0)
			collision.rotation.x = ramp_angle

		PieceType.PYRAMID:
			var pyramid_mesh: ArrayMesh = build_hollow_pyramid_mesh()
			collision.shape = pyramid_mesh.create_trimesh_shape()

	add_child(collision)
