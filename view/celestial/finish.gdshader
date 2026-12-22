shader_type spatial;

uniform sampler2D timber : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rock : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D iron : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
instance uniform vec3 joint;
instance uniform vec3 focus;

varying vec3 local;
varying vec3 axis;
varying float phase;

mat2 spin(float a) {
	float c = cos(a);
	float s = sin(a);
	return mat2(vec2(c,s),vec2(-s,c));
}

void vertex() {
	local = VERTEX;
	axis = NORMAL;
	phase = TIME + dot(MODEL_MATRIX[3].xz, vec2(0.22,0.31));
	int part = int(UV.y + 0.5);
	if (part == 1 || part == 2) {
		if (part == 2) {
			mat2 altitude = spin(0.12*cos(phase*0.81));
			VERTEX.yz = joint.yz + altitude*(VERTEX.yz - joint.yz);
			NORMAL.yz = altitude*NORMAL.yz;
		}
		mat2 azimuth = spin(0.52+0.84*sin(phase*0.52));
		VERTEX.xz = azimuth*VERTEX.xz;
		NORMAL.xz = azimuth*NORMAL.xz;
	} else if (part == 3 || part == 4 || part == 6) {
		mat2 orbit = spin(phase*(part == 3 ? 0.85 : (part == 4 ? -0.57 : 0.69)));
		VERTEX.xz = focus.xz + orbit*(VERTEX.xz-focus.xz);
		NORMAL.xz = orbit*NORMAL.xz;
	}
	if (part == 5 || part == 6) {
		VERTEX.y += 0.044*sin(phase*2.7);
	} else if (part == 7) {
		mat2 sway = spin(0.16*sin(phase*2.2)+0.04*sin(phase*3.7));
		VERTEX.xy = joint.xy+sway*(VERTEX.xy-joint.xy);
		NORMAL.xy = sway*NORMAL.xy;
	}
}

void fragment() {
	vec3 n = abs(axis);
	vec2 uv = n.y>max(n.x,n.z) ? local.xz : vec2(n.x>n.z ? local.z : local.x,-local.y);
	int kind = int(UV.x + 0.5);
	vec3 col = COLOR.rgb;
	ROUGHNESS = 0.74;
	if (kind == 0) {
		col *= clamp(texture(rock,uv*0.94).r*2.35,0.42,1.12);
	} else if (kind == 1) {
		col *= clamp(texture(timber,uv*vec2(2.4,0.78)).r*3.15,0.26,1.49);
	} else if (kind == 2 || kind == 3) {
		col *= clamp(0.49+texture(iron,uv*1.6).r*2.55,0.5,1.29);
		ROUGHNESS = kind==2 ? 0.33 : 0.52;
		METALLIC = kind==2 ? 0.46 : 0.21;
	} else if (kind == 4) {
		col *= 0.88+0.18*texture(noise_map,uv*3.0).r;
	} else if (kind == 5) {
		EMISSION = col * (1.0+0.19*sin(phase*4.2 + local.x*10.0)+0.10*cos(phase*9.5));
	} else {
		float cloud = texture(noise_map,(local.xy+local.zy)*1.8-vec2(0.12,0.54)*phase).r;
		float sparkle = 0.5+0.5*sin(phase*3.1-19.0*local.y+cloud*5.0);
		float edge = pow(clamp(1.0-abs(dot(NORMAL,VIEW)),0.0,1.0),2.0);
		EMISSION = col*(0.22+0.86*pow(sparkle,3.0)) + edge*(col+vec3(0.32));
		ROUGHNESS = 0.14;
		col *= 0.30;
	}
	ALBEDO = col * smoothstep(-0.74,0.45,local.y);
}
