shader_type spatial;
render_mode unshaded;

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform float center_x;
uniform vec3 tint : source_color = vec3(1.0);
uniform float fade = 0.0;
varying vec2 pixel;

void vertex(){
	// Project the photographed rim and lid together so their filigree meets.
	vec2 p = VERTEX.xz / 0.38;
	pixel = vec2(center_x + 320.0*p.x, 305.0 + 149.0*p.y + (0.5-VERTEX.y/0.15)*126.0);
}

void fragment(){
	if(fade>0.0 && fract(52.982*fract(dot(FRAGCOORD.xy,vec2(0.06711,0.00583))))<fade) discard;
	vec2 sample_at = pixel;
	// Fit the tall rose window into the exposed strip in front of the bust.
	if(center_x > 1500.0){
		float front = smoothstep(280.0,374.0,pixel.y)*(1.0-smoothstep(374.0,455.0,pixel.y));
		sample_at.y -= 74.0*front*(1.0-smoothstep(75.0,180.0,abs(pixel.x-center_x)));
	}
	ALBEDO = texture(atlas,sample_at/vec2(textureSize(atlas,0)),-0.35).rgb*tint;
}
