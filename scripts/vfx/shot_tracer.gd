class_name ShotTracer
extends MeshInstance3D

var _material: StandardMaterial3D
var _lifetime: float = 0.14
var _elapsed: float = 0.0


func setup(start_position: Vector3, end_position: Vector3, thickness: float = 0.035) -> void:
	var segment: Vector3 = end_position - start_position
	var length: float = segment.length()
	if length < 0.05:
		queue_free()
		return

	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_material = StandardMaterial3D.new()
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.albedo_color = Color(2.4, 2.0, 0.85, 0.95)

	var beam: BoxMesh = BoxMesh.new()
	beam.size = Vector3(thickness, thickness, length)
	beam.material = _material
	mesh = beam

	var midpoint: Vector3 = (start_position + end_position) * 0.5
	global_position = midpoint
	var dir: Vector3 = segment / length
	var up_ref: Vector3 = Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	look_at(end_position, up_ref)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _lifetime:
		queue_free()
		return

	var progress: float = _elapsed / _lifetime
	_material.albedo_color.a = lerpf(0.95, 0.0, progress)
