class_name BasketballHoop
extends Node3D

signal basket_scored(hoop_side: int, points: int)

@export var hoop_side: int = 0
@export var rim_radius: float = 0.905
@export var rim_tube_radius: float = 0.055
@export var rim_collision_segments: int = 12
@export var three_point_radius: float = 8.5
@export var top_gate_window: float = 1.25
@export var score_cooldown: float = 0.65

@onready var rim_body: StaticBody3D = $RimBody
@onready var top_entry_area: Area3D = $TopEntryArea
@onready var score_area: Area3D = $ScoreArea
@onready var confetti_particles: GPUParticles3D = $ConfettiParticles
@onready var score_popup_label: Label3D = $ScorePopupLabel

var _ball_top_entry_times: Dictionary = {}
var _cooldown_timer: float = 0.0
var _popup_timer: float = 0.0
var _popup_base_y: float = 5.45


func _ready() -> void:
	_build_hollow_rim_collision()
	top_entry_area.body_entered.connect(_on_top_entry_body_entered)
	score_area.body_entered.connect(_on_score_area_body_entered)
	_popup_base_y = score_popup_label.position.y
	score_popup_label.visible = false


func _process(delta: float) -> void:
	if _cooldown_timer > 0.0:
		_cooldown_timer = maxf(_cooldown_timer - delta, 0.0)

	if _popup_timer > 0.0:
		_popup_timer = maxf(_popup_timer - delta, 0.0)
		var progress: float = 1.0 - (_popup_timer / 1.6)
		score_popup_label.position.y = _popup_base_y + progress * 0.9
		score_popup_label.modulate.a = clampf(1.0 - maxf(progress - 0.55, 0.0) / 0.45, 0.0, 1.0)
		if _popup_timer <= 0.0:
			score_popup_label.visible = false


func _build_hollow_rim_collision() -> void:
	var segment_angle: float = TAU / float(rim_collision_segments)
	var chord_length: float = 2.0 * rim_radius * sin(segment_angle * 0.5) * 1.05
	var thickness: float = rim_tube_radius * 2.0

	for i: int in range(rim_collision_segments):
		var angle: float = segment_angle * float(i)
		var segment: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(chord_length, thickness, thickness)
		segment.shape = box
		segment.position = Vector3(cos(angle) * rim_radius, 0.0, sin(angle) * rim_radius)
		segment.rotation.y = -angle + PI * 0.5
		rim_body.add_child(segment)


func _on_top_entry_body_entered(body: Node3D) -> void:
	if not (body is Basketball):
		return
	var ball: Basketball = body as Basketball
	if ball.is_held:
		return
	_ball_top_entry_times[ball.get_instance_id()] = Time.get_ticks_msec() / 1000.0


func _on_score_area_body_entered(body: Node3D) -> void:
	if _cooldown_timer > 0.0:
		return
	if not (body is Basketball):
		return

	var ball: Basketball = body as Basketball
	if ball.is_held:
		return
	if ball.linear_velocity.y >= -0.25:
		return

	var ball_id: int = ball.get_instance_id()
	var now: float = Time.get_ticks_msec() / 1000.0
	var last_top_time: float = float(_ball_top_entry_times.get(ball_id, -999.0))
	if now - last_top_time > top_gate_window:
		return

	_ball_top_entry_times.erase(ball_id)
	_cooldown_timer = score_cooldown

	var points: int = _evaluate_shot_points(ball)
	_trigger_score_feedback(points)
	basket_scored.emit(hoop_side, points)


func _evaluate_shot_points(ball: Basketball) -> int:
	var rim_world_pos: Vector3 = rim_body.global_position
	var shot_origin: Vector3 = ball.last_throw_origin
	var horizontal_distance: float = Vector2(
		shot_origin.x - rim_world_pos.x,
		shot_origin.z - rim_world_pos.z
	).length()
	return 3 if horizontal_distance > three_point_radius else 2


func _trigger_score_feedback(points: int) -> void:
	confetti_particles.restart()
	confetti_particles.emitting = true

	score_popup_label.text = "+%d" % points
	score_popup_label.modulate = Color(0.35, 1.0, 0.45, 1.0) if points >= 3 else Color(1.0, 0.9, 0.25, 1.0)
	score_popup_label.position.y = _popup_base_y
	score_popup_label.visible = true
	_popup_timer = 1.6
