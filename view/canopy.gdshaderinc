#include "res://view/cloud_shade.gdshaderinc"
uniform sampler2D bough : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool needles;
uniform bool frost;
instance uniform bool remembered = false;
instance uniform float reveal = 0.0;

void vertex() {
	vec2 grove = MODEL_MATRIX[3].xz;
	float gust = sin(dot(grove, vec2(0.39, 0.26)) + TIME * 1.25);
	float sway = gust + sin(VERTEX.z * 3.2 + TIME * 2.2 + grove.x) * 0.22;
	if (!remembered) {
		VERTEX.x += sway * (1.0 - UV.y) * VERTEX.y * 0.012;
	}
}

void fragment() {
	vec4 leaf = texture(bough, UV, -0.5);
	// The original sprays have translucent edges. Preserve their coverage
	// at strategy zoom without letting the coloured cutout fringe show.
	float footprint = max(length(fwidth(UV)), 0.001);
	float far = smoothstep(0.014, 0.13, footprint);
	float threshold = mix(0.47, 0.21, far);
#ifdef FADED
	// Separate the silhouette cutout from translucency. A single sight line
	// often passes through ten or more overlapping sprays.
	if (leaf.a < threshold) {
		discard;
	}
	ALPHA = (1.0 - reveal) * (1.0 - reveal * 0.65);
#else
	ALPHA = leaf.a;
	ALPHA_SCISSOR_THRESHOLD = threshold;
#endif
	float value = dot(leaf.rgb, vec3(0.28, 0.62, 0.10));
	vec3 pigment = needles ? vec3(0.53, 0.92, 0.69) : vec3(0.80, 1.11, 0.39);
	vec3 foliage = mix(leaf.rgb, value * pigment, 0.68);
	ALBEDO = foliage * COLOR.rgb * mix(1.16, 0.60, UV.y);
	if (frost) {
		float snow = smoothstep(0.095, 0.31, value) * smoothstep(0.12, 0.82, 1.0 - UV.y);
		ALBEDO = mix(ALBEDO, vec3(0.54, 0.68, 0.78), snow * 0.72);
	}
	if (remembered) {
		ALBEDO *= vec3(0.25, 0.34, 0.45);
	}
	ALBEDO *= cloud_light(MODEL_MATRIX[3].xz, TIME);
	ROUGHNESS = 0.97;
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
}
