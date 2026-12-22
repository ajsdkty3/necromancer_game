shader_type spatial;
render_mode unshaded;
#include "res://preview/gallows/road_light.gdshaderinc"

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
// Zero selects the skeleton guard. The three rat reliefs use a separate atlas.
uniform int rat_tier = 0;
uniform vec3 tint : source_color = vec3(1.0);
uniform float fade = 0.0;
varying vec2 disk;
varying float height;
varying float lid;

void vertex(){
	disk = VERTEX.xz / 0.38;
	height = VERTEX.y / 0.179 + 0.5;
	lid = NORMAL.y;
	// Raised boss and a small bevel at the foot. Keep the lid and wall joined.
	float boss = smoothstep(0.91,1.0,disk.y);
	VERTEX.z += 0.018*boss*sin(3.14159*height);
	VERTEX.xz *= 1.0 - 0.026*(1.0-smoothstep(0.0,0.07,height));
}

void fragment(){
	if(fade>0.0 && fract(52.982*fract(dot(FRAGCOORD.xy,vec2(0.06711,0.00583))))<fade) discard;
	vec2 size = vec2(textureSize(atlas,0));
	vec3 color;
	if(rat_tier>0){
		float cx=rat_tier==1 ? 358.0 : (rat_tier==2 ? 1035.0 : 1717.0);
		float crest=1.0-smoothstep(0.24,0.62,abs(disk.x));
		float y=302.0+151.0*disk.y;
		if(rat_tier==3) y-=14.0*crest*max(disk.y,0.0);
		if(lid>0.5){
			// Compress only the tall tracery into the exposed strip in front of the belt.
			float rise=rat_tier==3 ? 103.0 : (rat_tier==2 ? 34.0 : 0.0);
			y-=rise*crest*min(clamp(disk.y/0.73,0.0,1.0),(1.0-disk.y)/0.27);
		} else {
			y=mix(436.0+159.0*disk.y,y,height);
		}
		color=texture(atlas,vec2(cx+318.0*disk.x,y)/size,-0.28).rgb;
		if(lid>0.5) color*=mix(0.27,1.0,smoothstep(0.62,0.88,length(disk)));
	} else if(lid > 0.5){
		float r = length(disk);
		float crest = 1.0-smoothstep(0.14,0.36,abs(disk.x));
		vec2 uv = (vec2(359.0,300.0)+disk*vec2(320.0,157.0-6.0*crest))/size;
		color = texture(atlas,uv).rgb;
		float seat = smoothstep(0.65,0.92,r);
		float arch = smoothstep(0.55,0.63,disk.y-abs(disk.x)*0.95);
		color *= mix(0.22,0.91,max(seat,arch));
		// Worn brass inset with a recessed inner edge.
		float band = 1.0-smoothstep(0.005,0.019,abs(r-0.826));
		float shine = 1.0-smoothstep(0.0,0.009,abs(r-0.835));
		color += vec3(0.23,0.15,0.10)*(band+shine)*(1.0-arch);
	} else {
		// Unwrap the front separately from the curved arcade so the skull keeps its aspect.
		float front = 1.0-smoothstep(0.14,0.36,abs(disk.x));
		float bottom = 426.0+157.0*disk.y;
		float y = bottom-height*mix(126.0,132.0,front);
		color = texture(atlas,vec2(359.0+320.0*disk.x,y)/size,-0.18).rgb;
		color *= mix(vec3(0.91,0.83,0.78),vec3(1.03,0.98,0.92),front);
	}
	if(road_half_width>0.0){
		if(key_side!=0.0){
			float facing=lid>0.5 ? 0.56 : key_side*disk.x;
			color*=mix(vec3(0.60,0.69,0.85),vec3(1.34,1.16,0.94),0.5+0.5*facing);
		}
		color=road_paint(color,road_light(MODEL_MATRIX[3].x));
		color*=mix(0.66,1.0,smoothstep(0.0,0.65,height));
	}
	if(dusty_paint){
		float foot=1.0-smoothstep(0.0,0.45,height);
		color=worn_paint(color);
		color*=mix(vec3(1.0),vec3(1.06,0.99,0.91),foot);
	}
	ALBEDO = color*tint;
}
