shader_type spatial;
render_mode unshaded, cull_disabled;
#include "res://preview/gallows/field_light.gdshaderinc"
#include "res://preview/gallows/road_light.gdshaderinc"

uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 region;
uniform bool trim_base;
uniform bool round_shield;
uniform bool fitted = false;
uniform bool summoned;
uniform vec3 tint : source_color = vec3(1.0);
uniform float fade = 0.0;
uniform bool flat_paint = false;
uniform float seat_depth = 0.0;
varying vec2 local;
varying vec3 ambient;

void vertex(){
	local=VERTEX.xy;
	vec2 p=MODEL_MATRIX[3].xz;
	vec2 r=mat2(vec2(0.8,0.6),vec2(-0.6,0.8))*p;
	ambient=field_light(p.x,facets(r*0.31+1.7));
	if(road_half_width>0.0) ambient=road_light(p.x);
	// Lift the sprite along its own sightline without sliding it across the disk.
	MODELVIEW_MATRIX[3].xyz-=normalize(MODELVIEW_MATRIX[3].xyz)*0.36;
}

void fragment(){
	vec2 pixel=region.xy+UV*region.zw;
	vec2 uv=pixel/vec2(textureSize(sheet,0));
	vec4 texel=texture(sheet,uv,dusty_paint ? -0.08 : -0.28);
	if(dusty_paint && seat_depth>0.0){
		// The cloak atlas has no mip chain. Filter inside the silhouette only.
		vec2 dx=dFdx(uv)*0.27;
		vec2 dy=dFdy(uv)*0.27;
		vec4 taps=texture(sheet,uv+dx+dy)+texture(sheet,uv+dx-dy)
			+texture(sheet,uv-dx+dy)+texture(sheet,uv-dx-dy);
		texel.rgb=mix(texel.rgb,taps.rgb*0.25,0.65*smoothstep(3.6,4.0,taps.a));
	}
	float grit=texture(grain,local*0.85).g;
	if(texel.a<0.48) discard;
	// The bottom arc of the guard's shield sits in front of the belt.
	bool rim=round_shield && length((pixel-vec2(539.0,544.0))/vec2(85.0,91.0))<1.0;
	float contact=1.0;
	if(seat_depth>0.0){
		// Seat the torso inside the rim, leaving the sleeves and blade free.
		float x=local.x/0.30;
		float gap=local.y+0.114-seat_depth*(1.0-sqrt(max(0.0,1.0-x*x)));
		float dx=pixel.x-135.0;
		bool blade=dx>=0.0 && dx<155.0 && pixel.y>858.0-1.46*dx+0.004*dx*dx
			&& pixel.y<864.0-0.34*dx-0.0019*dx*dx && texel.b>texel.r*0.61;
		if(!blade && pixel.y>550.0){
			float sleeve=region.x>0.0 ? 720.0 : (x<0.0 ? 696.0 : 674.0);
			float cuff=(sleeve-pixel.y)*0.0012-3.8*pow(max(abs(local.x)-0.20,0.0),2.0);
			float seam=max(cuff,min(gap,0.30-abs(local.x)));
			if(seam<0.0) discard;
			contact=mix(0.53,1.0,smoothstep(0.0,0.037,seam));
		}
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
	// Follow the tilted crossguard. Keep the rust in the recesses and
	// cool the exposed facets without tinting the grip, shield or bones.
	if(round_shield && pixel.x>740.0 && pixel.y<487.0+0.31*(pixel.x-740.0)){
		float value=dot(texel.rgb,vec3(0.299,0.587,0.114));
		vec3 iron=value*vec3(1.03,1.04,1.07);
		texel.rgb=mix(texel.rgb,iron,0.19+0.26*smoothstep(0.05,0.32,value));
	}
	vec3 rgb=texel.rgb;
	float luma=dot(rgb,vec3(0.299,0.587,0.114));
	if(summoned && rgb.b>rgb.r) rgb=mix(rgb,vec3(luma)*0.74,0.84);
	rgb=mix(rgb,vec3(luma),0.12);
	float key=clamp(0.52+local.y*0.56-local.x*0.42,0.0,1.0);
	float foot=smoothstep(-0.115,0.055,local.y);
	if(dusty_paint){
		ALBEDO=worn_paint(texel.rgb)*tint;
	}else if(flat_paint){
		ALBEDO=texel.rgb*tint;
	}else if(road_half_width>0.0){
		vec3 diffuse=mix(vec3(0.82,0.85,0.91),vec3(1.04,1.01,0.96),key);
		rgb*=diffuse;
		rgb*=mix(0.76,1.0,foot);
		float lift=1.0+0.13*smoothstep(0.18,0.63,luma);
		ALBEDO=road_paint(rgb,ambient)*lift*tint;
	}else{
		vec3 light=mix(vec3(0.74,0.76,0.80),vec3(1.03,0.98,0.91),key);
		rgb*=mix(0.72,1.0,foot)*mix(vec3(1.0),ambient,0.78)*light;
		rgb*=clamp(0.90+grit*0.30,0.93,1.10);
		ALBEDO=(rgb+vec3(0.012,0.01,0.011))*tint;
	}
	ALBEDO*=contact;
}
