shader_type spatial;

uniform sampler2D timber : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D iron : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
instance uniform vec4 team : source_color = vec4(1.0);
instance uniform float foundation;

varying vec3 local;
varying vec3 axis;
varying float phase;

void vertex() {
	local = VERTEX;
	axis = NORMAL;
	phase = TIME + dot(MODEL_MATRIX[3].xz, vec2(0.35,0.17));
	// Sink the bottom course into the slope without moving the hinges.
	VERTEX.y -= foundation * (1.0-smoothstep(0.038,0.085,VERTEX.y));
	if (UV.y > 0.0) {
		float wave = phase*3.1 - UV.y*6.6;
		VERTEX.z += UV.y * (0.105*sin(wave) + 0.034*cos(wave*2.0));
		VERTEX.y += UV.y * 0.04*sin(wave + 0.8);
	}
}

void fragment() {
	vec3 n = abs(axis);
	vec2 uv = n.y>max(n.x,n.z) ? local.xz : vec2(n.x>n.z ? local.z : local.x,-local.y);
	int kind = int(UV.x + 0.5);
	vec3 col = COLOR.rgb;
	float grain = 1.0;
	ROUGHNESS = 0.74;
	if (kind == 1) {
		grain = clamp(texture(timber,uv*vec2(1.57,0.55)).r * 3.8,0.26,1.58);
	} else if (kind == 0) {
		grain = clamp(texture(rock,uv*0.49).r * 2.9,0.42,1.6);
	} else if (kind == 2 || kind == 3) {
		grain = clamp(0.63+texture(iron,uv*0.85).r*2.4,0.59,1.45);
		ROUGHNESS = kind==2 ? 0.39 : 0.57;
		METALLIC = kind==2 ? 0.48 : 0.25;
	} else if (kind==4 || kind==7) {
		if (col.b > col.r) {
			col = mix(col, team.rgb * 0.43, 0.29);
			col *= 0.93+0.12*cos(local.x*33.0);
		}
	} else if (kind == 5) {
		EMISSION = vec3(1.0,0.39,0.045)*(1.08+0.22*sin(phase*5.6+local.x*4.3)+0.13*cos(phase*11.4));
	} else {
		float cloud = texture(noise_map,vec2(local.x+local.z,local.y)*1.24-vec2(0.09,0.45)*phase).r;
		float sparkle = 0.5+0.5*sin(phase*3.7 - 12.0*local.y + 4.0*local.x + cloud*5.0);
		float edge = pow(1.0-abs(dot(NORMAL,VIEW)),2.0);
		float surge = pow(sparkle,4.0);
		vec3 blue = mix(vec3(0.002,0.135,0.74),vec3(0.1,0.84,1.8),cloud+0.26*edge);
		EMISSION = blue * (0.35+0.90*surge+0.38*edge) + vec3(0.3,0.82,1.0)*edge*surge;
		if (kind == 8) EMISSION *= 1.35;
		ROUGHNESS = 0.16;
		col *= 0.43;
	}
	ALBEDO = col * grain * smoothstep(-0.88,0.49,local.y);
}
