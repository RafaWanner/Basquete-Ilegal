class_name AfterImage
extends Node3D

var _material: StandardMaterial3D
var _lifetime: float = 0.22
var _elapsed: float = 0.0
var _initial_alpha: float = 0.26


func setup(
	source_meshes: Array[MeshInstance3D],
	tint: Color,
	lifetime: float
) -> void:
	_lifetime = maxf(lifetime, 0.05)
	_initial_alpha = tint.a

	_material = StandardMaterial3D.new()
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.cull_mode = BaseMaterial3D.CULL_BACK
	_material.no_depth_test = false
	_material.albedo_color = tint

	for source: MeshInstance3D in source_meshes:
		if source == null or source.mesh == null:
			continue
		var ghost_part: MeshInstance3D = MeshInstance3D.new()
		ghost_part.mesh = source.mesh
		ghost_part.material_override = _material
		ghost_part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ghost_part)
		ghost_part.global_transform = source.global_transform


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= _lifetime:
		queue_free()
		return

	var progress: float = _elapsed / _lifetime
	var alpha: float = lerpf(_initial_alpha, 0.0, progress)
	_material.albedo_color.a = alpha
