shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform sampler2D hunter_fog : filter_linear, repeat_disable;
uniform sampler2D building_plots : filter_linear, repeat_disable;
uniform bool hunter_fog_enabled;
uniform float board_size;
varying float pulse;

void vertex() {
	pulse = 0.0;
	vec2 ground = MODEL_MATRIX[3].xz;
	float seed = dot(ground, vec2(5.71, 2.43)) + UV2.y * 8.82;
	float phase = TIME * (0.95 + 0.27 * sin(seed)) + seed;
	vec3 drift = vec3(sin(phase) * 0.54, 0.52 + 0.22 * sin(phase * 1.53), sin(2.0 * phase) * 0.32);
	if (UV2.x < 0.5) {
		float flap = sin(TIME * 31.0 + seed) * 0.80 + 0.38;
		VERTEX.y = abs(VERTEX.x) * sin(flap);
		VERTEX.x *= cos(flap);
		vec2 facing = normalize(vec2(cos(phase), 1.19 * cos(2.0 * phase)));
		VERTEX.xz = mat2(vec2(-facing.y, facing.x), -facing) * VERTEX.xz;
		if (sin(seed) < 0.06) {
			COLOR.rgb = COLOR.bgr;
		}
	} else {
		drift.y += 0.15 * sin(phase * 0.47);
		pulse = smoothstep(-0.74, 0.79, sin(phase * 2.95));
	}
	VERTEX += drift;
	vec2 uv = (ground + (mat3(MODEL_MATRIX) * drift).xz) / board_size;
	if ((hunter_fog_enabled && textureLod(hunter_fog, uv, 0.0).a > 0.18)
			|| textureLod(building_plots, uv, 0.0).r > 0.1) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	if (UV2.x > 0.5) {
		float r = length(UV - 0.5) * 2.0;
		float core = 1.0 - smoothstep(0.07, 0.29, r);
		ALBEDO = vec3(1.0, 0.71, 0.13) + core * vec3(1.8, 1.35, 0.33);
		ALPHA = pulse * min(1.0, core + 0.38 * pow(max(1.0 - r, 0.0), 2.0));
	} else {
		ALBEDO = pow(COLOR.rgb, vec3(2.2));
		ALPHA = 1.0;
	}
}
