class_name BloodExplosion
extends Node3D

var _lifetime: float = 2.0


func trigger(world_position: Vector3) -> void:
	global_position = world_position

	var particles: GPUParticles3D = GPUParticles3D.new()
	particles.amount = 110
	particles.lifetime = 1.6
	particles.one_shot = true
	particles.explosiveness = 0.96
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var process_mat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	process_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process_mat.emission_sphere_radius = 0.35
	process_mat.direction = Vector3(0.0, 0.6, 0.0)
	process_mat.spread = 180.0
	process_mat.initial_velocity_min = 4.5
	process_mat.initial_velocity_max = 12.5
	process_mat.gravity = Vector3(0.0, -18.0, 0.0)
	process_mat.damping_min = 0.4
	process_mat.damping_max = 1.4
	process_mat.scale_min = 0.6
	process_mat.scale_max = 1.6

	var gradient: Gradient = Gradient.new()
	gradient.colors = PackedColorArray([
		Color(0.88, 0.04, 0.04, 1.0),
		Color(0.62, 0.02, 0.02, 1.0),
		Color(0.38, 0.01, 0.01, 0.85),
	])
	gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	var color_tex: GradientTexture1D = GradientTexture1D.new()
	color_tex.gradient = gradient
	process_mat.color_initial_ramp = color_tex

	particles.process_material = process_mat

	var mesh_mat: StandardMaterial3D = StandardMaterial3D.new()
	mesh_mat.vertex_color_use_as_albedo = true
	mesh_mat.roughness = 0.35

	var droplet_mesh: SphereMesh = SphereMesh.new()
	droplet_mesh.radius = 0.085
	droplet_mesh.height = 0.17
	droplet_mesh.radial_segments = 8
	droplet_mesh.rings = 4
	droplet_mesh.material = mesh_mat
	particles.draw_pass_1 = droplet_mesh

	add_child(particles)
	particles.emitting = true


func _process(delta: float) -> void:
	_lifetime -= delta
	if _lifetime <= 0.0:
		queue_free()
