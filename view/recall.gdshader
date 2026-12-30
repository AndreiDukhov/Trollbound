shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back, shadows_disabled;

uniform float progress : hint_range(0, 1);
varying vec3 sphere_pos;

void vertex() {
	sphere_pos = normalize(VERTEX);
}

void fragment() {
	vec3 p = normalize(sphere_pos);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.1);
	float phase = progress * 6.2831853;
	float swirl = sin(phase * 2.0 + p.x * 4.0 + p.z * 3.0);
	float waves = 0.5 + 0.5 * cos(phase * 4.0 - p.y * 16.0 + 1.2 * swirl);
	float bands = pow(waves, 18.0);
	float pulse = smoothstep(0.82, 1.0, progress);
	vec3 hue = mix(vec3(0.23, 0.12, 0.96), vec3(0.24, 0.92, 1.0), 0.5 + 0.5 * p.y);
	ALBEDO = hue * (1.0 + rim + pulse) + vec3(0.55 * pulse);
	ALPHA = clamp(0.075 + 0.85 * rim + 0.34 * bands + pulse * 0.32, 0.0, 1.0);
}
