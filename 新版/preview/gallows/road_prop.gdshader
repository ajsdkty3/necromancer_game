shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://preview/gallows/field_light.gdshaderinc"
uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 region;
uniform float reach;
varying vec3 ambient;

void vertex(){
	vec2 p=MODEL_MATRIX[3].xz;
	vec2 r=mat2(vec2(0.8,0.6),vec2(-0.6,0.8))*p;
	ambient=field_light(p.x,facets(r*0.31+1.7));
	// Face both camera pitches. Lift the lower fringe clear of the sloping bank.
	MODELVIEW_MATRIX[0]=vec4(1.,0.,0.,0.);
	MODELVIEW_MATRIX[1]=vec4(0.,1.,0.,0.);
	MODELVIEW_MATRIX[2]=vec4(0.,0.,1.,0.);
	MODELVIEW_MATRIX[3].xyz-=normalize(MODELVIEW_MATRIX[3].xyz)*reach*0.49;
}

void fragment(){
	vec2 uv=(region.xy+UV*region.zw)/vec2(textureSize(sheet,0));
	vec4 s=texture(sheet,uv,-0.22);
	if(s.a<0.45) discard;
	vec3 pigment=mix(s.rgb,vec3(dot(s.rgb,vec3(0.3,0.59,0.11))),0.13);
	ALBEDO=(pigment*vec3(0.85,0.8,0.74)+vec3(0.018,0.013,0.012))*ambient;
}
