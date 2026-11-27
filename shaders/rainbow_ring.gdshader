shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;

uniform float speed = 0.45;
uniform float inner_radius = 0.32;
uniform float outer_radius = 0.48;
uniform float glow_softness = 0.07;
uniform float emission_strength = 2.4;
uniform float alpha_strength = 0.92;

vec3 hsv_to_rgb(vec3 c) {
	vec4 k = vec4(1.0, 2.0 / 3.0, 1.0 / 3.0, 3.0);
	vec3 p = abs(fract(c.xxx + k.xyz) * 6.0 - k.www);
	return c.z * mix(k.xxx, clamp(p - k.xxx, 0.0, 1.0), c.y);
}

void fragment() {
	vec2 centered_uv = UV - vec2(0.5);
	float dist = length(centered_uv);
	float angle = atan(centered_uv.y, centered_uv.x);

	float outer_mask = 1.0 - smoothstep(outer_radius - glow_softness, outer_radius, dist);
	float inner_mask = smoothstep(inner_radius - glow_softness, inner_radius, dist);
	float ring_mask = outer_mask * inner_mask;

	float ring_mid = (inner_radius + outer_radius) * 0.5;
	float core_mask = 1.0 - smoothstep(0.0, (outer_radius - inner_radius) * 0.45, abs(dist - ring_mid));

	float hue = fract(angle / 6.2831853 + TIME * speed);
	vec3 rainbow = hsv_to_rgb(vec3(hue, 0.95, 1.0));
	vec3 final_color = rainbow * (1.0 + core_mask * 0.85) * emission_strength;

	ALBEDO = final_color;
	ALPHA = clamp(ring_mask * alpha_strength, 0.0, 1.0);
}
