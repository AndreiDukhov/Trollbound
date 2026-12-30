shader_type spatial;

uniform sampler2D steel : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D leather : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D timber : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D mail : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D mail_relief : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 pos;

void vertex() {
	pos = VERTEX;
}

void fragment() {
	// Vertex colours hold the dye. UV encodes metalness (negative for inlays),
	// the integral material index and fractional roughness for each facet.
	vec2 p = pos.xy + vec2(0.61, -0.49) * pos.z;
	float grain = texture(steel, p * 3.2).r;
	vec2 scratches = texture(relief, p * 3.2).rg * 2.0 - 1.0;
	vec3 dye = COLOR.rgb;
	float detail = 0.19;
	if (UV.y > 3.0) {
		vec2 link = vec2(pos.x + 0.21 * pos.z, pos.y) * 4.1;
		grain = texture(mail, link).r * 0.64;
		scratches = texture(mail_relief, link).rg * 2.0 - 1.0;
		detail = 0.76;
	} else if (UV.y > 2.0) {
		grain = texture(timber, p * vec2(4.5, 1.6)).r;
		detail = 0.38;
	} else if (UV.y > 1.0) {
		grain = texture(leather, p * 4.0).r * 0.82;
		detail = 0.31;
	}
	vec3 n = normalize(mat3(VIEW_MATRIX) * MODEL_NORMAL_MATRIX * vec3(1.0, 0.0, 0.0));
	vec3 m = normalize(mat3(VIEW_MATRIX) * MODEL_NORMAL_MATRIX * vec3(0.0, 1.0, 0.0));
	NORMAL = normalize(NORMAL + (n * scratches.x + m * scratches.y) * detail);
	vec3 base = dye * clamp(0.42 + 3.35 * grain, 0.46, 1.73);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	METALLIC = max(UV.x, 0.0);
	ROUGHNESS = clamp(fract(UV.y) + 0.46 * (grain - 0.18), 0.16, 0.94);
	// Broad, broken reflections keep the bevels legible on a distant camera.
	float band = dot(reflect(-VIEW, NORMAL), vec3(0.42, 0.82, -0.39)) + pos.y * 1.45;
	float glint = exp(-24.0 * pow(abs(band - 0.54), 2.0)) + 0.77 * exp(-68.0 * pow(abs(band + 0.48), 2.0));
	ALBEDO = base * mix(1.0, 0.62 + 0.72 * glint, smoothstep(0.0, 0.38, METALLIC));
	EMISSION = (base + vec3(0.058)) * METALLIC * (0.08 + 0.35 * rim + 0.81 * glint);
	if (UV.x < 0.0) {
		float pulse = 0.96 + 0.21 * sin(TIME * 3.6 - pos.y * 18.0);
		ALBEDO *= 0.22;
		EMISSION = -UV.x * dye * pulse * (0.78 + 0.95 * grain);
	}
}
