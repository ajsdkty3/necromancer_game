shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://preview/gallows/field_light.gdshaderinc"

uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 region;
uniform bool trim_base;
uniform bool round_shield;
uniform bool fitted = false;
uniform bool looter = false;
uniform bool summoned;
uniform vec3 tint : source_color = vec3(1.0);
uniform float fade = 0.0;
varying vec2 local;
varying vec3 ambient;

void vertex(){
	local=VERTEX.xy;
	vec2 p=MODEL_MATRIX[3].xz;
	vec2 r=mat2(vec2(0.8,0.6),vec2(-0.6,0.8))*p;
	ambient=field_light(p.x,facets(r*0.31+1.7));
	// Lift the sprite along its own sightline without sliding it across the disk.
	MODELVIEW_MATRIX[3].xyz-=normalize(MODELVIEW_MATRIX[3].xyz)*0.36;
}

void fragment(){
	vec2 pixel=region.xy+UV*region.zw;
	vec2 uv=pixel/vec2(textureSize(sheet,0));
	vec4 texel=texture(sheet,uv,-0.28);
	float grit=texture(grain,local*0.85).g;
	if(texel.a<0.48) discard;
	// The bottom arc of the guard's shield sits in front of the belt.
	bool rim=round_shield && length((pixel-vec2(539.0,544.0))/vec2(85.0,91.0))<1.0;
	if(looter){
		// Keep the sleeve and the projecting chipped blade outside the waist ellipse.
		float dx=(pixel.x-580.0)/296.0;
		float hem=824.0+169.0*sqrt(max(0.0,1.0-dx*dx));
		if(pixel.x>870.0) hem=793.0;
		if(pixel.x<284.0) hem=830.0+0.66*(pixel.x-240.0);
		bool blade=pixel.x<422.0 && pixel.x>239.0 && pixel.y>873.0
			&& pixel.y>1016.0-1.48*(pixel.x-240.0)+0.004*(pixel.x-240.0)*(pixel.x-240.0)
			&& pixel.y<1019.0-0.22*(pixel.x-240.0)-0.0017*(pixel.x-240.0)*(pixel.x-240.0)
			&& texel.b>0.22 && texel.b>texel.r*0.56;
		if(pixel.y>hem && !blade) discard;
	} else if(fitted){
		// Follow the shield, spine and torn hem separately, excluding the old black disk.
		float x=pixel.x;
		float edge=609.0+21.0*smoothstep(648.0,667.0,x)-26.0*smoothstep(667.0,739.0,x);
		if(x>737.0) edge=min(581.0-0.30*(x-737.0),574.0-1.38*(x-760.0));
		if(x>790.0) edge=523.0;
		bool shield=length((pixel-vec2(539.0,544.0))/vec2(86.0,92.0))<1.0;
		if(!shield && (pixel.y>edge || (x<575.0 && pixel.y>530.0))) discard;
	} else if(trim_base && !rim && local.y < -0.114+1.08*local.x*local.x) discard;
	if(summoned && local.y < -0.148+0.68*local.x*local.x) discard;
	if(fade>0.0 && fract(52.982*fract(dot(FRAGCOORD.xy,vec2(0.06711,0.00583))))<fade) discard;
	vec3 rgb=texel.rgb;
	float luma=dot(rgb,vec3(0.299,0.587,0.114));
	if(summoned && rgb.b>rgb.r) rgb=mix(rgb,vec3(luma)*0.74,0.84);
	rgb=mix(rgb,vec3(luma),0.12);
	float key=clamp(0.52+local.y*0.56-local.x*0.42,0.0,1.0);
	vec3 light=mix(vec3(0.74,0.76,0.80),vec3(1.03,0.98,0.91),key);
	float foot=smoothstep(-0.115,0.055,local.y);
	rgb*=mix(0.72,1.0,foot)*mix(vec3(1.0),ambient,0.78)*light;
	rgb*=clamp(0.90+grit*0.30,0.93,1.10);
	ALBEDO=(rgb+vec3(0.012,0.01,0.011))*tint;
}
