// Sample a low-pass height field at a fixed physical scale. Mask edges
// so transparent texels don't turn into deep grooves along the silhouette.
float relief_height(vec2 uv,float lod,float fallback){
	vec4 s=textureLod(sheet,uv,lod);
	return mix(fallback,dot(s.rgb,vec3(0.30,0.59,0.11)),smoothstep(0.28,0.86,s.a));
}

vec2 round_form(vec2 slope,vec2 p,vec2 center,vec2 radius){
	vec2 q=(p-center)/radius;
	return mix(slope,q*1.16,1.0-smoothstep(0.78,1.22,length(q)));
}

vec3 relight(vec3 rgb,vec2 uv,vec2 p){
	vec2 step_uv=0.018/(relief_scale*vec2(textureSize(sheet,0)));
	float lod=max(0.0,log2(0.019/relief_scale));
	float y=dot(rgb,vec3(0.30,0.59,0.11));
	float low=relief_height(uv,lod+1.65,y);
	vec2 dx=vec2(step_uv.x,0.0),dy=vec2(0.0,step_uv.y);
	vec2 detail=vec2(relief_height(uv-dx,lod,low)-relief_height(uv+dx,lod,low),
		relief_height(uv+dy,lod,low)-relief_height(uv-dy,lod,low));
	vec2 slope=vec2(p.x*2.6,(p.y-0.21)*1.25);
	float metal=0.0;
	if(fitted){
		slope=round_form(slope,p,vec2(0.012,0.59),vec2(0.145,0.16));
		vec2 shield=p-vec2(-0.194,0.064);
		slope=round_form(slope,shield,vec2(0.0),vec2(0.19,0.20));
		float ring=abs(length(shield)-0.17);
		metal=max(1.0-smoothstep(0.008,0.026,ring),smoothstep(0.22,0.31,p.x));
	}else if(looter){
		slope=round_form(slope,p,vec2(-0.10,0.53),vec2(0.215,0.225));
		metal=(1.0-smoothstep(-0.09,0.02,p.y))*(1.0-smoothstep(-0.23,-0.12,p.x));
	}else{
		slope=round_form(slope,p,vec2(0.024,0.61),vec2(0.18,0.19));
		slope=round_form(slope,p,vec2(0.105,0.35),vec2(0.11,0.105));
	}
	vec3 n=normalize(vec3(slope+clamp(detail*1.45,vec2(-0.42),vec2(0.42)),1.0));
	vec3 light=normalize(vec3(key_side*0.91,0.54,0.46));
	float diffuse=clamp(dot(n,light)*0.88+0.12,0.0,1.0);
	float gloss=pow(max(dot(n,normalize(light+vec3(0,0,1))),0.0),mix(13.0,32.0,metal));
	// Partially flatten baked light while keeping the original paint and cavities.
	rgb*=clamp(pow(0.29/max(low,0.06),0.19),0.82,1.22);
	float occlusion=1.0-0.12*smoothstep(0.06,0.26,low-y);
	// Soft skylight retains facial detail on the side turned away from the key.
	float head=smoothstep(0.29,0.49,p.y);
	vec3 fill=vec3(0.56,0.62,0.72)+vec3(0.15,0.12,0.07)*head*(1.0-diffuse);
	vec3 warm=vec3(1.0,0.84,0.62);
	return rgb*occlusion*(fill+warm*diffuse)+warm*gloss*mix(0.026,0.105,metal);
}
