shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

uniform vec4 aura_color : source_color = vec4(1.0, 0.84, 0.14, 1.0);
uniform vec4 core_color : source_color = vec4(1.0, 0.98, 0.72, 1.0);
uniform float flame_speed = 4.2;
uniform float flame_displacement = 0.09;
uniform float fresnel_power = 2.1;
uniform float emission_strength = 2.6;
uniform float alpha_strength = 0.85;

varying vec3 local_pos;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash(i);
	float b = hash(i + vec2(1.0, 0.0));
	float c = hash(i + vec2(0.0, 1.0));
	float d = hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void vertex() {
	local_pos = VERTEX;
	float height_factor = clamp((VERTEX.y + 1.0) * 0.5, 0.0, 1.0);
	float wave_a = sin(VERTEX.y * 7.5 - TIME * flame_speed * 2.2 + VERTEX.x * 5.0);
	float wave_b = cos(VERTEX.z * 6.5 - TIME * flame_speed * 1.8 + VERTEX.y * 5.0);
	float flare = (wave_a * 0.5 + wave_b * 0.5) * flame_displacement * (0.35 + height_factor * 0.85);
	VERTEX += NORMAL * flare;
	VERTEX.y += abs(wave_a) * 0.06 * height_factor;
}

void fragment() {
	float fresnel = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), fresnel_power);

	float angle = atan(local_pos.z, local_pos.x);
	vec2 noise_uv_a = vec2(angle * 2.5, local_pos.y * 2.4 - TIME * flame_speed);
	vec2 noise_uv_b = vec2(angle * 5.0 + 1.7, local_pos.y * 4.2 - TIME * flame_speed * 1.45);
	float n1 = value_noise(noise_uv_a);
	float n2 = value_noise(noise_uv_b);
	float flame_pattern = n1 * 0.65 + n2 * 0.35;

	float height_norm = clamp((local_pos.y + 1.05) / 2.1, 0.0, 1.0);
	float top_fade = 1.0 - smoothstep(0.75, 1.0, height_norm);
	float bottom_fade = smoothstep(0.0, 0.12, height_norm);

	float intensity = (fresnel * 1.15 + 0.18) * smoothstep(0.22, 0.82, flame_pattern) * top_fade * bottom_fade;
	vec3 color = mix(aura_color.rgb, core_color.rgb, clamp(fresnel * flame_pattern * 1.4, 0.0, 1.0));

	ALBEDO = color * emission_strength;
	ALPHA = clamp(intensity * alpha_strength, 0.0, 1.0);
}
