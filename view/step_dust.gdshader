shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

// Keep the wisps facing the camera as the view zooms in and out.
void vertex() {
	vec4 origin = MODELVIEW_MATRIX[3];
	origin.xy += VERTEX.xy * length(MODEL_MATRIX[0].xyz);
	POSITION = PROJECTION_MATRIX * origin;
}

void fragment() {
	vec2 p = (UV - vec2(0.5, 0.56)) * vec2(2.1, 2.45);
	float phase = dot(MODEL_MATRIX[3].xz, vec2(13.7, 5.79));
	vec2 curl = sin(p.yx * 4.5 + phase) * 0.084;
	float edge = length(p + curl);
	float cloud = exp(-4.5 * edge * edge) * (1.0 - smoothstep(0.68, 0.97, edge));
	float wisp = exp(-9.0 * dot(p + vec2(0.33, 0.08), p + vec2(0.33, 0.08)));
	ALPHA = COLOR.a * (0.54 * cloud + 0.22 * wisp);
	ALBEDO = COLOR.rgb;
}
