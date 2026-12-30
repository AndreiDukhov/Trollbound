shader_type spatial;

uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic;
instance uniform vec4 heraldry : source_color = vec4(0.13,0.22,0.6,1.0);

void fragment() {
	vec3 base = texture(cloth, UV).rgb * COLOR.rgb;
	// Restrict player color to the blue cloth and enamel, retaining brass and highlights.
	float blue = base.b - max(base.r, base.g);
	float dye = smoothstep(0.012, 0.075, blue) * (1.0 - smoothstep(0.26, 0.65, base.g));
	vec3 dyed = (0.12 + heraldry.rgb * 1.55) * base.b;
	ALBEDO = mix(base, dyed, dye * 0.83);
	ROUGHNESS = mix(0.65, 0.46, smoothstep(0.075, 0.43, base.r));
}

