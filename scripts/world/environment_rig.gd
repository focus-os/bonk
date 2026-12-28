class_name EnvironmentRig
extends RefCounted


static func apply_daylight_preset(
	sun: DirectionalLight3D,
	world_env: WorldEnvironment,
	use_filmic_fallback: bool = false
) -> void:
	if sun != null:
		sun.shadow_enabled = false
		sun.rotation_degrees = Vector3(-45.0, 35.0, 0.0)
		sun.light_color = Color(1.0, 0.90, 0.72)
		sun.light_energy = 1.05 if use_filmic_fallback else 1.25
		if sun.is_inside_tree():
			var root: Node = sun.get_tree().root
			if root != null:
				_remove_secondary_directionals(root, sun)
		elif sun.get_parent() != null:
			_remove_secondary_directionals(sun.get_parent(), sun)

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.24, 0.52, 0.84)
	sky_mat.sky_horizon_color = Color(0.56, 0.76, 0.86)
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color
	sky_mat.ground_bottom_color = Color(0.46, 0.66, 0.78)
	sky_mat.ground_curve = 0.08
	sky_mat.sun_angle_max = 18.0

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.80
	env.ambient_light_color = Color(0.28, 0.50, 0.68)
	env.ambient_light_energy = 0.95
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC if use_filmic_fallback else Environment.TONE_MAPPER_AGX
	env.glow_enabled = false
	env.adjustment_enabled = false
	env.ssao_enabled = false
	env.ssil_enabled = false
	env.ssr_enabled = false
	env.sdfgi_enabled = false
	env.volumetric_fog_enabled = false

	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = sky_mat.sky_horizon_color
	env.fog_density = 1.0
	env.fog_depth_begin = 64.0
	env.fog_depth_end = 200.0
	env.fog_depth_curve = 1.6
	env.fog_aerial_perspective = 0.0
	env.fog_sky_affect = 0.0

	if world_env != null:
		world_env.environment = env


static func _remove_secondary_directionals(node: Node, keep: DirectionalLight3D) -> void:
	for child: Node in node.get_children():
		if child is DirectionalLight3D and child != keep:
			node.remove_child(child)
			child.queue_free()
			continue
		_remove_secondary_directionals(child, keep)
