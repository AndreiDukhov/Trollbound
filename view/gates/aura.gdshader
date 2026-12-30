shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
instance uniform float magic;
varying float phase;

void vertex() {
	phase = TIME+dot(MODEL_MATRIX[3].xz,vec2(0.64,0.16));
	float width = length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX[3] + vec4(VERTEX.xy*width,0.29*width,0.0));
}

void fragment() {
	vec2 p = UV*2.0-1.0;
	float r = length(p);
	// Scene fog would add its own colour even to black pixels of the billboard.
	if (r >= 1.0) { discard; }
	float pulse = 0.85+0.15*sin(phase*5.7);
	float light = pow(max(0.0,1.0-r),2.3)*pulse;
	float sparks = 0.0;
	for(int i=0;i<8;i++) {
		float k=float(i);
		float age=fract(k*0.451+phase*(0.39+0.014*k));
		float x=0.56*sin(17.5*k + age*(0.5+magic*2.6));
		vec2 pos=vec2(x,0.4-age*1.3);
		sparks += sin(3.14159*age)*(1.0-smoothstep(0.0,0.039,length((p-pos)*vec2(1.0,0.64))));
	}
	vec3 tint = mix(vec3(1.0,0.25,0.016),vec3(0.013,0.57,1.0),magic);
	float intensity = (light*0.62+sparks*1.8)*(1.0-smoothstep(0.86,1.0,r));
	ALBEDO = tint*max(1.0,intensity);
	ALPHA = min(1.0,intensity);
}
