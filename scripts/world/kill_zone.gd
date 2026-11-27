class_name KillZone
extends Area3D


func _ready() -> void:
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body == null or not is_instance_valid(body):
		return

	if body.has_method("on_entered_kill_zone"):
		body.on_entered_kill_zone()
	else:
		body.queue_free()
