shader_type spatial;
render_mode cull_disabled;
uniform sampler2D figures : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 region;
uniform float waist;
uniform float root_blend = 0.0;
uniform bool twilight = false;
uniform bool flat_paint = false;
uniform bool mounted = false;
uniform bool ruin = false;
uniform bool black_cloth = false;
uniform bool low_view = false;
uniform bool flipped = false;
uniform bool trim_base = false;
uniform float fade = 0.0;
uniform vec3 tint : source_color = vec3(1.0);
// Sample broad sculpted forms separately from the fine dry-brush texture.
float relief(vec2 uv, float lod){
	vec4 c=textureLod(figures,uv,lod);
	return c.a*(0.36+dot(c.rgb,vec3(0.25,0.60,0.15)));
}
vec2 slope(vec2 uv,vec2 step_uv,float lod){
	return vec2(relief(uv-vec2(step_uv.x,0.0),lod)-relief(uv+vec2(step_uv.x,0.0),lod),
		relief(uv+vec2(0.0,step_uv.y),lod)-relief(uv-vec2(0.0,step_uv.y),lod));
}
void vertex(){
	float bend = sqrt(max(0.0,0.071-VERTEX.x*VERTEX.x))*smoothstep(0.22,1.0,UV.y);
	if (!mounted) VERTEX.z += bend*0.95;
	if (!mounted) VERTEX.y -= bend*0.31;
}
void fragment(){
	if (fade>0.0 && fract(52.982*fract(dot(FRAGCOORD.xy,vec2(0.06711,0.00583))))<fade) discard;
	vec2 pixel=UV*region.zw;
	if (ruin && pixel.x>579.0 && pixel.y<426.0) discard;
	if (flipped) pixel.x=region.z-pixel.x;
	vec2 local=pixel-vec2(waist,region.w);
	vec2 texel=1.0/vec2(textureSize(figures,0));
	vec2 uv=(region.xy+pixel)*texel;
	vec4 paint=texture(figures,uv,-0.35);
	if (black_cloth) {
		// Isolate indigo paint so bone, timber and steel retain their colour.
		float value=dot(paint.rgb,vec3(0.25,0.6,0.15));
		float blue=(paint.b-paint.r)/max(value,0.04);
		float cloth=smoothstep(0.025,0.20,blue);
		float charcoal=value*mix(0.48,0.89,smoothstep(0.20,0.62,value));
		paint.rgb=mix(paint.rgb,vec3(1.05,1.0,0.96)*charcoal,cloth);
	}
	if (paint.a<0.48) discard;
	// Only older artwork has a painted plinth to remove.
	if (trim_base && local.y > -0.0017*min(local.x*local.x,14400.0)) discard;
	if (root_blend>0.0) {
		float soil=smoothstep(root_blend,root_blend+0.145,UV.y);
		if(soil>fract(52.982*fract(dot(FRAGCOORD.xy,vec2(0.06711,0.00583))))) discard;
		paint.rgb*=1.0-0.4*soil;
	}
	if (mounted) {
		// Keep the painted relief facing the softbox when the camera drops.
		if (low_view) NORMAL=normalize(NORMAL+vec3(0.0,0.30,0.0));
		// A narrow key light catches only the upper, light-facing silhouette.
		vec2 reach=max(texel*region.zw*0.006,fwidth(uv)*0.85);
		float rim=max(0.0,paint.a-texture(figures,uv-reach,0.6).a);
		rim*=1.0-smoothstep(0.58,0.78,UV.y);
		ALBEDO=(paint.rgb*1.07+vec3(0.19,0.18,0.16)*rim)*tint;
		ROUGHNESS=0.74;
		SPECULAR=0.10;
	} else {
	float scale=region.w/400.0;
	float lod=log2(scale);
	vec2 gradient=slope(uv,texel*scale*10.0,lod+3.5)*0.74
		+slope(uv,texel*scale*3.0,lod+1.8)*0.38;
	vec2 roundness=(pixel-vec2(waist,region.w*0.53))/region.zw;
	gradient+=roundness*vec2(0.86,-0.56);
	if(flipped) gradient.x=-gradient.x;
	NORMAL=normalize(NORMAL+vec3(gradient,0.0));
	float crest=dot(paint.rgb-textureLod(figures,uv,lod+3.2).rgb,vec3(0.25,0.60,0.15));
	float raised=smoothstep(-0.10,0.16,crest);
	float seat=smoothstep(0.0,0.16,1.0-UV.y);
	ALBEDO=(paint.rgb*mix(0.90,1.0,raised)+max(crest,0.0)*vec3(0.08,0.069,0.055))*tint*mix(0.42,0.90,seat);
	ROUGHNESS=mix(0.70,0.41,raised);
	SPECULAR=mix(0.12,0.45,raised)*seat;
	if(twilight){
		if(flat_paint){
			EMISSION=ALBEDO;
			ALBEDO=vec3(0.0);
			SPECULAR=0.0;
		}else{
			// Sample the same diagonal as the clearing, independent of faction.
			float exposure=smoothstep(-11.0,11.0,dot(MODEL_MATRIX[3].xz,vec2(0.85,-0.53)));
			ALBEDO*=mix(vec3(0.84,0.83,0.91),vec3(1.08,1.06,0.98),exposure);
		}
	}
	}
}
