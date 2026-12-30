shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// The supplied model has a single painted atlas. Read its sRGB colour values
// directly when separating dyes, then convert the result back to linear light.
uniform sampler2D atlas : filter_linear, repeat_disable;
uniform vec4 cloth : source_color;
uniform vec4 shirt : source_color;
uniform vec4 leather : source_color;
uniform vec4 metal : source_color;
uniform vec4 skin : source_color;
uniform vec4 hair_color : source_color;
uniform vec4 eyes : source_color;
uniform vec4 team : source_color;
uniform int outfit = 0;
varying vec3 rest;

void vertex() {
	// Bind positions stay fixed as the worker bends and swings the hammer.
	rest = vec3(CUSTOM0.x - 0.016, CUSTOM0.z, -CUSTOM0.y);
}

vec3 dye(vec3 tint, float light) {
	return pow(tint, vec3(0.45455)) * light;
}

void fragment() {
	vec3 paint = texture(atlas, UV).rgb;
	vec3 rgb = paint;
	float x = abs(rest.x);
	float y = rest.y;
	float z = rest.z;
	float warmth = paint.r - paint.b;
	float value = max(max(paint.r,paint.g),paint.b);
	float red = smoothstep(0.09,0.28,paint.r - paint.g * 1.65) * smoothstep(0.08,0.25,paint.r-paint.b);
	float trim = smoothstep(0.48,0.68,paint.r) * smoothstep(0.28,0.39,warmth)
		* (1.0-smoothstep(.35,.52,paint.b)) * (1.0-red);
	float iron = smoothstep(0.27,0.46,value) * (1.0-smoothstep(0.04,0.17,warmth));
	float polish = 0.0;
	int region = int(round(UV2.x));
	if (region == 1) {
		float flesh = smoothstep(0.41,0.68,paint.r) * smoothstep(0.19,0.35,paint.g);
		vec3 hair = dye(hair_color.rgb, min(paint.r/.43,1.20));
		if (abs(y-.925) < .008 && abs(x-.019)<.012 && z > -.002) { flesh = 1.0; }
		if (y < .845 && z > -.09) { flesh = 1.0; }
		if (y < .909 && y > .893 && x < .012 && z > .008) { flesh = 1.0; }
		vec3 complexion = dye(skin.rgb,paint.r/.94) * mix(vec3(1.0), paint / max(0.01,paint.r) * vec3(1.,1.22,1.42),0.55);
		rgb = mix(hair, complexion, flesh);
		// Irises in the recessed, painted eye sockets. Preserve the eyelid.
		vec2 eye = vec2(x - 0.0192, y - 0.9245);
		float edge = 1.0-smoothstep(0.67,1.0,length(eye/vec2(.0072,.0027)));
		if (z > -0.001 && edge > 0.0) {
			float d = length(eye);
			vec3 iris = mix(dye(eyes.rgb,1.07),vec3(.16,.095,.07),smoothstep(.0024,.00345,d));
			iris *= mix(0.1,1.0,smoothstep(.0011,.00155,d));
			iris += 0.86 * (1.0-smoothstep(.00035,.00085,distance(eye,vec2(.0009,.001))));
			rgb = mix(rgb,mix(iris,vec3(.66,.59,.51),smoothstep(.00318,.0039,d)),edge);
		}
	} else if (region == 2) {
		vec3 enamel = paint;
		if (outfit == 1) { enamel = dye(leather.rgb, value * 1.63); }
		if (outfit == 2) { enamel = dye(cloth.rgb, value * 1.58); }
		if (outfit == 3) { enamel = paint * vec3(.51,.58,.67); }
		// The left pauldron always carries the player's colour.
		if (rest.x > 0.0 && UV2.y < .5) { enamel = dye(team.rgb, value * 1.1); }
		rgb = mix(dye(metal.rgb,paint.r/.85),enamel,iron);
		polish = .55 - (outfit == 1 ? iron * .5 : .0);
	} else if (region == 3) {
		rgb = dye(skin.rgb,paint.r/.94) * vec3(1.,.88,.80);
	} else if (region == 4) {
		rgb = paint;
	} else {
		float sleeves = smoothstep(.39,.54,paint.g) * smoothstep(.27,.44,paint.b) * (1.0-iron);
		trim *= 1.0 - sleeves;
		if (y < .30 || abs(y-.60)<.03) { trim = 0.; }
		float fabric = red;
		float broad = (z > .015 && x < .072 && y > .326 && y < .775) ? 1.0 : 0.0;
		float bib = broad * (1.0-smoothstep(.027,.038,abs(y-.60)));
		// Preserve the leather belt, tool pockets, buckles and the sun badge.
		float panel = broad * (1.0 - bib) * (1.0 - smoothstep(.057,.078,x));
		vec3 hide = dye(leather.rgb,paint.r/.51);
		if (outfit == 1) {
			vec2 stitch = abs(fract(vec2(rest.x+y,rest.x-y)*28.) - 0.5);
			hide *= 1.0 - panel * .23 * (1.0-smoothstep(.016,.09,min(stitch.x,stitch.y)));
		}
		if (outfit == 2) {
			fabric = max(fabric, panel);
		}
		if (outfit == 3 && y > .63) {
			hide = mix(hide,vec3(.28,.335,.415) * paint.r/.49, panel);
			polish = panel * .68;
		}
		rgb = mix(hide, dye(cloth.rgb,paint.r/.63),fabric);
		rgb = mix(rgb,dye(shirt.rgb,paint.r/.90),sleeves);
		rgb = mix(rgb,dye(metal.rgb,paint.r/.85),trim);
		rgb = mix(rgb,paint,iron);
		polish = max(polish,max(iron,trim)*.52);
		if (outfit == 2 || outfit == 3) {
			float band = abs(y - 0.393 - x * .26);
			float braid = 1.0 - smoothstep(.001,.0026,abs(band-.005));
			rgb = mix(rgb,dye(metal.rgb,1.0),braid*fabric);
		}
	}
	ALBEDO = pow(clamp(rgb,vec3(0.0),vec3(1.0)),vec3(2.2));
	METALLIC = polish;
	ROUGHNESS = mix(.76,.38,polish);
}
