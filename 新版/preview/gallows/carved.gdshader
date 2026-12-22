shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://preview/gallows/road_light.gdshaderinc"

uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float fade = 0.0;
uniform bool scenery = false;
uniform bool muted_verge = false;
uniform vec2 field_extent = vec2(12.5,7.5);
uniform vec3 pigment : source_color = vec3(1.0);
varying vec3 local;
varying vec3 face;
varying float verge;

void vertex(){
	local=VERTEX;
	face=NORMAL;
	vec2 edge=abs((MODEL_MATRIX*vec4(VERTEX,1.0)).xz)-field_extent;
	verge=muted_verge?smoothstep(-0.15,0.42,max(edge.x,edge.y)):0.0;
}

void fragment(){
	if(fade>0.0 && fract(52.982*fract(dot(FRAGCOORD.xy,vec2(0.06711,0.00583))))<fade) discard;
	vec3 n=normalize(face);
	vec3 weight=n*n;
	float wear=dot(weight,vec3(texture(grain,local.zy*0.85).g,
		texture(grain,local.xz*0.85).g,texture(grain,local.xy*0.85).g));
	// Fixed paint values in model space, independent of the battlefield sun.
	vec3 key=scenery?vec3(-0.62,0.84,0.2):vec3(-0.46,0.84,0.44);
	float value=0.46+0.63*max(0.0,dot(n,normalize(key)));
	float glint=pow(max(0.0,dot(n,normalize(vec3(-0.28,0.74,0.61)))),14.0);
	float grit=texture(grain,local.xy*0.31+local.z*vec2(0.23,-0.18)).g;
	vec3 paint=COLOR.rgb*pigment*value*clamp(0.36+1.25*wear+0.8*grit,0.57,1.48);
	float flecks=glint*(scenery?0.045:0.09+UV.x*0.34)+0.21*smoothstep(0.46,0.64,grit);
	paint+=vec3(1.0,0.88,0.72)*flecks*(1.0-0.93*verge);
	if(muted_verge){
		// Keep carved facets readable up close, compress highlights at board scale.
		float wide=smoothstep(0.003,0.016,length(fwidth(local)));
		float luma=dot(paint,vec3(0.299,0.587,0.114));
		vec3 earth=vec3(1.12,0.98,0.81);
		vec3 matte=mix(paint,earth*luma,0.24+0.22*wide);
		matte=matte/(1.0+luma*(0.56+0.72*wide))+earth*(0.011+0.024*wide);
		paint=mix(paint,matte,verge);
	}
	if(!scenery && UV.y>0.5) paint=mix(paint,COLOR.rgb*(0.33+0.68*value),0.86);
	if(road_half_width>0.0){
		paint=road_paint(paint,road_light(local.x))*(1.0+0.19*smoothstep(0.04,0.24,paint.g));
	}
	// Values above the metallic range mark the knight's luminous inlays.
	ALBEDO=mix(paint,COLOR.rgb,scenery?0.0:clamp(UV.x-1.0,0.0,1.0))*tint;
}
