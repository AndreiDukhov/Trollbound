shader_type spatial;

uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform vec2 axle;
uniform int tier;
instance uniform vec2 motion; // Simulation seconds and workshop activity.
varying float height;

void vertex() {
	height = VERTEX.y;
	float t = motion.x;
	float power = motion.y;
	// UV2 encodes the boom and the hoist. Negative weights mark loose fabric.
	if (UV2.x > 0.0) {
		float phase = t * 0.785398;
		float turn = sin(phase) * (tier == 1 ? 0.35 : 0.46);
		float angle = UV2.x * turn;
		float c = cos(angle);
		float s = sin(angle);
		mat2 swivel = mat2(vec2(c, s), vec2(-s, c));
		if (UV2.y > 0.0) {
			// Lower at each end of the swing, with enough slack to keep the hook below the pulley.
			float travel = tier == 3 ? 0.055 : 0.064;
			float drop = (0.5 - 0.5 * cos(2.0 * phase - 0.36)) * (travel + 0.032 * power);
			VERTEX.y += UV2.y * (0.012 - drop);
			VERTEX.z += UV2.y * (0.009 * sin(phase - 0.25) + 0.004 * sin(phase * 5.0));
		}
		VERTEX.xz = axle + swivel * (VERTEX.xz - axle);
		NORMAL.xz = swivel * NORMAL.xz;
	} else if (UV2.x < 0.0) {
		float gust = 3.1 * t - VERTEX.x * 26.0 + VERTEX.y * 8.0;
		VERTEX.z -= UV2.x * (0.032 * sin(gust) + 0.011 * sin(1.8 * gust));
		VERTEX.y -= UV2.x * 0.009 * sin(gust - 0.8);
	} else if (UV2.y < 0.0) {
		VERTEX.z -= UV2.y * (0.008 + 0.007 * sin(t * 3.1 + VERTEX.x * 17.0));
	}
}

void fragment() {
	vec3 base = texture(albedo_map, UV).rgb;
	ALBEDO = base;
	ROUGHNESS = 0.74 - 0.25 * smoothstep(0.18, 0.62, base.r);
	float warm = smoothstep(0.70, 0.98, base.r) * smoothstep(0.23, 0.62, base.g)
		* (1.0 - smoothstep(0.18, 0.50, base.b));
	float pulse = 0.80 + 0.20 * sin(motion.x * 4.0 - height * 21.0);
	EMISSION = vec3(1.0, 0.44, 0.05) * warm * pulse * (0.56 + motion.y * 1.34);
	if (tier == 3) {
		float crystal = smoothstep(0.12, 0.55, base.b - base.r) * smoothstep(0.10, 0.45, base.g);
		EMISSION += vec3(0.07, 0.65, 1.0) * crystal * pulse * (0.72 + motion.y * 1.80);
	}
}
