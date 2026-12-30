shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform vec4 fabric : source_color;
uniform vec4 trim : source_color;
uniform vec4 team : source_color;
uniform sampler2D linen : source_color, repeat_enable, filter_linear_mipmap;
uniform float height;
uniform float breadth;
uniform float running = 0.0;
uniform float phase;
uniform int outfit;

void vertex() {
	float t = TIME * 2.4 + phase - UV.y * 3.4;
	t += running * .86 * sin(TIME * 6.0 + phase - UV.y * 4.0);
	float end = UV.y * UV.y * height;
	VERTEX.z -= end * (.025 * sin(t + UV.x * 5.0) + running * .19);
	VERTEX.x += end * .035 * cos(t);
	VERTEX.y += end * (.013 * sin(t*1.6) + running*.055);
}

void fragment() {
	vec2 p = (UV - vec2(.5,.46)) * vec2(breadth, height);
	vec2 edge = min(UV,vec2(1.0)-UV) * vec2(breadth, height);
	float seam = min(edge.x, height*(1.0-UV.y));
	float line = 1.0-smoothstep(.003,.005,abs(seam-.008));
	line = max(line, 1.0-smoothstep(.00035,.0016,abs(seam-.018)));
	if (outfit == 2) {
		float diamonds = abs(fract((p.x+p.y)*42.)-.5)+abs(fract((p.x-p.y)*42.)-.5);
		line = max(line,(1.0-smoothstep(.19,.31,diamonds)) * (1.-smoothstep(.028,.046,seam)));
	}
	p /= min(breadth,height);
	float r = length(p);
	float angle = atan(p.y,p.x+.00001);
	float rays = pow(abs(cos(angle * 4.0)),4.)*.079;
	float sun = (1.-smoothstep(.114+rays,.123+rays,r))*smoothstep(.088,.098,r);
	sun += 1.0-smoothstep(.077,.086,r);
	float disc = 1.0 - smoothstep(.20,.214,r);
	vec3 rgb = mix(fabric.rgb, mix(fabric.rgb,team.rgb,.39)*.58,disc);
	rgb = mix(rgb, trim.rgb, max(line,sun));
	float thread = texture(linen,vec2(p.x,p.y)*2.6).r;
	ALBEDO = rgb * (0.52+thread*.55) * mix(.48,1.0,smoothstep(.0,.32,UV.y));
	if (!FRONT_FACING) { NORMAL = -NORMAL; }
	ROUGHNESS = .87 - max(sun,line)*.25;
}
