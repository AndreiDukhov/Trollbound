shader_type spatial;
render_mode unshaded, cull_disabled;
instance uniform float beat;

void vertex() {
	float reach = max(0.0, abs(VERTEX.x) - 0.04);
	float angle = 0.10 + beat * 0.86;
	VERTEX.y += reach * sin(angle);
	VERTEX.x -= sign(VERTEX.x) * reach * (1.0 - cos(angle));
}

void fragment() {
	ALBEDO = pow(COLOR.rgb, vec3(2.2));
}
