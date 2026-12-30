shader_type spatial;

uniform sampler2D steel : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
instance uniform float strike_charge : hint_range(0.0, 1.0) = 0.0;
varying vec3 local_position;

void vertex() {
	local_position = VERTEX;
}

void fragment() {
	// UV stores the metal finish. Negative metalness marks powered inlays.
	vec2 grain_uv = local_position.xy + vec2(0.69, 0.38) * local_position.z;
	vec2 texcoord = grain_uv * vec2(2.2, 1.3);
	float grain = texture(steel, texcoord).r;
	vec2 scratches = texture(relief, texcoord).rg * 2.0 - 1.0;
	NORMAL = normalize(NORMAL + (mat3(VIEW_MATRIX * MODEL_MATRIX) * vec3(scratches, 0.0)) * 0.23);
	vec3 base = COLOR.rgb * clamp(0.35 + 3.2 * grain, 0.45, 1.75);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	METALLIC = max(UV.x, 0.0);
	ROUGHNESS = clamp(UV.y + 0.32 * (grain - 0.18), 0.14, 0.95);
	// Broad reflections keep the facets readable at RTS camera distance.
	vec3 reflected = reflect(-VIEW, NORMAL);
	float band = dot(reflected, normalize(vec3(0.39, 0.81, -0.44))) + local_position.y * 1.6;
	float glint = exp(-24.0 * pow(abs(band - 0.54), 2.0)) + 0.72 * exp(-68.0 * pow(abs(band + 0.48), 2.0));
	float polish = smoothstep(0.0, 0.34, METALLIC);
	ALBEDO = base * mix(1.0, 0.55 + 0.85 * glint, polish);
	EMISSION = (base + vec3(0.11)) * METALLIC * (0.09 + 0.31 * rim + 0.83 * glint);
	if (UV.x < 0.0) {
		float pulse = 1.0 + 0.17 * sin(TIME * 3.6 - local_position.y * 19.0);
		ALBEDO *= 0.24;
		EMISSION = -UV.x * COLOR.rgb * (pulse + strike_charge * 2.8) * (0.79 + 0.84 * grain);
	}
}
