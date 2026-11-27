class_name BasketballCourt
extends Node3D

const COURT_WIDTH: float = 22.0
const COURT_LENGTH: float = 36.0
const HOOP_Z_OFFSET: float = 15.2
const THREE_POINT_RADIUS: float = 8.5
const CENTER_CIRCLE_RADIUS: float = 2.8
const PAINT_WIDTH: float = 6.4
const PAINT_DEPTH: float = 6.2
const LINE_WIDTH: float = 0.14
const LINE_Y: float = 0.022

@onready var north_hoop: BasketballHoop = $NorthHoop
@onready var south_hoop: BasketballHoop = $SouthHoop
@onready var scoreboard: Scoreboard = $Scoreboard
@onready var court_lines_mesh: MeshInstance3D = $CourtMarkings


func _ready() -> void:
	north_hoop.three_point_radius = THREE_POINT_RADIUS
	south_hoop.three_point_radius = THREE_POINT_RADIUS
	north_hoop.basket_scored.connect(_on_basket_scored)
	south_hoop.basket_scored.connect(_on_basket_scored)
	_build_court_lines()


func _on_basket_scored(hoop_side: int, points: int) -> void:
	scoreboard.add_points(hoop_side, points)


func _build_court_lines() -> void:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var half_w: float = COURT_WIDTH * 0.5
	var half_l: float = COURT_LENGTH * 0.5

	# Outer court boundaries
	_add_line_quad(st, Vector2(-half_w, -half_l), Vector2(half_w, -half_l), LINE_WIDTH)
	_add_line_quad(st, Vector2(-half_w, half_l), Vector2(half_w, half_l), LINE_WIDTH)
	_add_line_quad(st, Vector2(-half_w, -half_l), Vector2(-half_w, half_l), LINE_WIDTH)
	_add_line_quad(st, Vector2(half_w, -half_l), Vector2(half_w, half_l), LINE_WIDTH)

	# Half-court line and center circle
	_add_line_quad(st, Vector2(-half_w, 0.0), Vector2(half_w, 0.0), LINE_WIDTH)
	_add_arc(st, Vector2.ZERO, CENTER_CIRCLE_RADIUS, 0.0, TAU, 48, LINE_WIDTH)

	# Paint / key outlines (North and South)
	var half_paint_w: float = PAINT_WIDTH * 0.5
	_add_line_quad(st, Vector2(-half_paint_w, -half_l), Vector2(-half_paint_w, -half_l + PAINT_DEPTH), LINE_WIDTH)
	_add_line_quad(st, Vector2(half_paint_w, -half_l), Vector2(half_paint_w, -half_l + PAINT_DEPTH), LINE_WIDTH)
	_add_line_quad(st, Vector2(-half_paint_w, -half_l + PAINT_DEPTH), Vector2(half_paint_w, -half_l + PAINT_DEPTH), LINE_WIDTH)

	_add_line_quad(st, Vector2(-half_paint_w, half_l), Vector2(-half_paint_w, half_l - PAINT_DEPTH), LINE_WIDTH)
	_add_line_quad(st, Vector2(half_paint_w, half_l), Vector2(half_paint_w, half_l - PAINT_DEPTH), LINE_WIDTH)
	_add_line_quad(st, Vector2(-half_paint_w, half_l - PAINT_DEPTH), Vector2(half_paint_w, half_l - PAINT_DEPTH), LINE_WIDTH)

	# Exact circular 3-point arcs centered under each hoop rim (meeting each baseline cleanly)
	var baseline_offset: float = half_l - HOOP_Z_OFFSET
	var sin_limit: float = clampf(baseline_offset / THREE_POINT_RADIUS, 0.0, 0.99)
	var start_angle_north: float = -asin(sin_limit)
	var end_angle_north: float = PI + asin(sin_limit)
	_add_arc(st, Vector2(0.0, -HOOP_Z_OFFSET), THREE_POINT_RADIUS, start_angle_north, end_angle_north, 48, LINE_WIDTH)

	var start_angle_south: float = PI - asin(sin_limit)
	var end_angle_south: float = TAU + asin(sin_limit)
	_add_arc(st, Vector2(0.0, HOOP_Z_OFFSET), THREE_POINT_RADIUS, start_angle_south, end_angle_south, 48, LINE_WIDTH)

	st.generate_normals()
	var line_material: StandardMaterial3D = StandardMaterial3D.new()
	line_material.albedo_color = Color(0.96, 0.96, 0.98, 1.0)
	line_material.roughness = 0.55
	court_lines_mesh.mesh = st.commit()
	court_lines_mesh.material_override = line_material


func _add_line_quad(st: SurfaceTool, start_xz: Vector2, end_xz: Vector2, width: float) -> void:
	var dir: Vector2 = (end_xz - start_xz).normalized()
	var perp: Vector2 = Vector2(-dir.y, dir.x) * (width * 0.5)

	var a: Vector3 = Vector3(start_xz.x - perp.x, LINE_Y, start_xz.y - perp.y)
	var b: Vector3 = Vector3(start_xz.x + perp.x, LINE_Y, start_xz.y + perp.y)
	var c: Vector3 = Vector3(end_xz.x + perp.x, LINE_Y, end_xz.y + perp.y)
	var d: Vector3 = Vector3(end_xz.x - perp.x, LINE_Y, end_xz.y - perp.y)

	# CW viewed from +Y
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(b)

	st.add_vertex(a)
	st.add_vertex(d)
	st.add_vertex(c)


func _add_arc(
	st: SurfaceTool,
	center_xz: Vector2,
	radius: float,
	start_angle: float,
	end_angle: float,
	segments: int,
	width: float
) -> void:
	var inner_r: float = radius - width * 0.5
	var outer_r: float = radius + width * 0.5
	for i: int in range(segments):
		var t0: float = float(i) / float(segments)
		var t1: float = float(i + 1) / float(segments)
		var a0: float = lerpf(start_angle, end_angle, t0)
		var a1: float = lerpf(start_angle, end_angle, t1)

		var cos0: float = cos(a0)
		var sin0: float = sin(a0)
		var cos1: float = cos(a1)
		var sin1: float = sin(a1)

		var in0: Vector3 = Vector3(center_xz.x + cos0 * inner_r, LINE_Y, center_xz.y + sin0 * inner_r)
		var out0: Vector3 = Vector3(center_xz.x + cos0 * outer_r, LINE_Y, center_xz.y + sin0 * outer_r)
		var in1: Vector3 = Vector3(center_xz.x + cos1 * inner_r, LINE_Y, center_xz.y + sin1 * inner_r)
		var out1: Vector3 = Vector3(center_xz.x + cos1 * outer_r, LINE_Y, center_xz.y + sin1 * outer_r)

		# CW viewed from +Y (sin increases toward +Z, cos increases toward +X)
		st.add_vertex(in0)
		st.add_vertex(out0)
		st.add_vertex(out1)

		st.add_vertex(in0)
		st.add_vertex(out1)
		st.add_vertex(in1)
