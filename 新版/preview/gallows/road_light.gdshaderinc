// Zero disables the grade in the other material previews.
uniform float road_half_width = 0.0;
uniform float key_side = 0.0;
uniform bool dusty_paint = false;

// Fixed miniature finish. Keep status tints separate from the paint.
vec3 worn_paint(vec3 color){
	float luma=dot(color,vec3(0.299,0.587,0.114));
	vec3 earth=OUTPUT_IS_SRGB ? vec3(0.32,0.269,0.225) : vec3(0.083,0.059,0.041);
	vec3 muted=mix(color,vec3(luma),0.08);
	float shine=smoothstep(0.34,0.88,luma);
	return mix(muted,earth,0.115)*(1.0-0.08*shine);
}

// World-space axis parallel to camera right in both road views.
vec2 key_axis(){
	return vec2(0.902,0.433)*key_side;
}

vec3 road_light(float x){
	float side=smoothstep(-road_half_width,road_half_width,x);
	return mix(vec3(0.76,0.78,0.88),vec3(0.90,0.85,0.81),side);
}

vec3 road_paint(vec3 color, vec3 light){
	float value=dot(color,vec3(0.299,0.587,0.114));
	// Cool reflected sky in recesses; roll off the painted highlights.
	vec3 bounce=vec3(0.009,0.011,0.016)*(1.0-smoothstep(0.04,0.32,value));
	return mix(color,vec3(value),0.19)*light/(1.0+0.13*value)+bounce;
}
