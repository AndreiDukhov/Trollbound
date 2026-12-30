// Same world-space penumbra on the ground, rocks, grass and foliage.
// A layer of high cloud moves slowly across the whole map.
float cloud_light(vec2 world, float time) {
	vec2 p = world * 0.145 - vec2(0.081, 0.046) * time;
	float soft = sin(p.x + sin(p.y * 1.26)) * 0.53 + cos(p.y - p.x * 0.36) * 0.38;
	float edge = sin(dot(p, vec2(1.7, 2.8)) + sin(p.x * 2.7)) * 0.13;
	return 1.0 - 0.24 * smoothstep(0.19, 0.83, soft + edge);
}
