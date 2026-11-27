class_name Scoreboard
extends Node3D

@onready var home_score_label: Label3D = $BoardBody/HomeScoreLabel
@onready var away_score_label: Label3D = $BoardBody/AwayScoreLabel
@onready var last_shot_label: Label3D = $BoardBody/LastShotLabel

var home_score: int = 0
var away_score: int = 0
var _shot_flash_timer: float = 0.0


func _ready() -> void:
	_refresh_display()
	last_shot_label.text = ""


func _process(delta: float) -> void:
	if _shot_flash_timer <= 0.0:
		return

	_shot_flash_timer = maxf(_shot_flash_timer - delta, 0.0)
	if _shot_flash_timer <= 0.0:
		last_shot_label.text = ""


func add_points(side: int, points: int) -> void:
	if side == 0:
		home_score += points
	else:
		away_score += points

	_refresh_display()
	last_shot_label.text = "+%d PTS!" % points
	last_shot_label.modulate = Color(0.35, 1.0, 0.45, 1.0) if points >= 3 else Color(1.0, 0.9, 0.25, 1.0)
	_shot_flash_timer = 2.4


func _refresh_display() -> void:
	home_score_label.text = "%02d" % home_score
	away_score_label.text = "%02d" % away_score
