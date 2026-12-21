shader_type canvas_item;
render_mode unshaded;

uniform vec2 paper_size = vec2(1140.0, 460.0);
uniform float fog_depth = 0.27;

float grain(vec2 p) {
	return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f*f*(3.0-2.0*f);
	return mix(mix(grain(i),grain(i+vec2(1.0,0.0)),f.x),
		mix(grain(i+vec2(0.0,1.0)),grain(i+vec2(1.0,1.0)),f.x),f.y);
}

void fragment() {
	vec2 p = UV * paper_size;
	float broad = noise(p*0.012);
	float fine = noise(p*0.085);
	float fibers = noise(p*vec2(0.51,0.19));
	float edge = min(min(p.x,paper_size.x-p.x),min(p.y,paper_size.y-p.y));
	float worn = smoothstep(0.0,31.0,edge+(fine-0.5)*13.0);
	vec3 paper = mix(vec3(0.55,0.35,0.19),vec3(0.87,0.73,0.49),worn);
	paper += (broad-0.45)*0.11+(fine-0.5)*0.045+(fibers-0.5)*0.028;
	float smoke = noise(vec2(p.x*0.014+TIME*0.16,p.y*0.035)) * 0.7 + broad*0.3;
	float fog = fog_depth > 0.0 ? 1.0-smoothstep(fog_depth*0.54,fog_depth,UV.y+(smoke-0.5)*0.13) : 0.0;
	vec3 haze = mix(vec3(0.37,0.41,0.39),vec3(0.78,0.77,0.65),smoke);
	COLOR = vec4(mix(paper,haze,fog*0.91),1.0);
}
