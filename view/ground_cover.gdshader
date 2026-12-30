shader_type spatial;
render_mode cull_disabled, specular_disabled;
#include "res://view/cloud_shade.gdshaderinc"

uniform bool alpine = false;
uniform sampler2D wood : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D hunter_fog : filter_linear, repeat_disable;
uniform sampler2D building_plots : filter_linear, repeat_disable;
uniform bool hunter_fog_enabled = false;
uniform float board_size;
varying vec2 world_xz;

void vertex() {
	world_xz = MODEL_MATRIX[3].xz;
	// All vertices of an occupied clump collapse together, including shadows.
	// Allow a little clearance for steps and the reach of the outer leaves.
	float blocked = textureLod(building_plots, world_xz / board_size, 0.0).r;
	if (UV2.x > 0.5) {
		vec2 reach = MODEL_MATRIX[0].xz * 0.78;
		blocked = max(blocked, textureLod(building_plots, (world_xz + reach) / board_size, 0.0).r);
		blocked = max(blocked, textureLod(building_plots, (world_xz - reach) / board_size, 0.0).r);
	}
	if (blocked > 0.13) {
		VERTEX = vec3(0.0);
	}
	float variation = fract(sin(dot(world_xz, vec2(4.01, 7.12))) * 913.31);
	vec2 wind = vec2(0.94, 0.34);
	float gust = sin(dot(world_xz, vec2(0.39, 0.26)) + TIME * 1.25);
	float flutter = sin(TIME * 2.8 + variation * 21.0 + VERTEX.x * 2.4);
	// Rotate world-space wind back into each clump's local frame.
	vec2 local = vec2(dot(normalize(MODEL_MATRIX[0].xz), wind), dot(normalize(MODEL_MATRIX[2].xz), wind));
	VERTEX.xz += local * (gust * 0.16 + flutter * 0.036) * VERTEX.y * VERTEX.y * (1.0 - UV2.x);
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2)) * mix(vec3(0.66, 0.81, 0.78), vec3(1.12, 1.00, 0.83), variation);
	if (alpine) {
		COLOR.rgb = mix(COLOR.rgb * vec3(0.74, 0.92, 0.95), vec3(0.49, 0.54, 0.57), smoothstep(0.18, 0.62, VERTEX.y) * 0.58);
	}
}

void fragment() {
	vec3 albedo = COLOR.rgb * cloud_light(world_xz, TIME);
	if (UV2.x > 0.5) {
		albedo *= 0.70 + texture(wood, UV).rgb * 1.8;
	}
	if (hunter_fog_enabled) {
		float fog = texture(hunter_fog, world_xz / board_size).a;
		albedo *= mix(vec3(1.0), vec3(0.34, 0.46, 0.63), fog) * (1.0 - 0.7 * fog);
	}
	ALBEDO = albedo;
	ROUGHNESS = 0.97;
	if (!FRONT_FACING && UV2.x < 0.5) {
		NORMAL = -NORMAL;
	}
}
