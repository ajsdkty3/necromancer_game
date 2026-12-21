// Small planes of colour beneath a dry brushed grain. All distances in tiles.
float fleck(vec2 p){
	vec3 v=fract(p.xyx*vec3(0.1031,0.1030,0.0973));
	v+=dot(v,v.yzx+33.33);
	return fract((v.x+v.y)*v.z);
}

float facets(vec2 p){
	p.x+=p.y*0.47;
	vec2 cell=floor(p);
	vec2 q=fract(p);
	float diagonal=step(q.x,q.y);
	float a=fleck(cell), b=fleck(cell+1.0);
	float c=fleck(cell+vec2(1.0-diagonal,diagonal));
	return mix(a*(1.0-max(q.x,q.y))+b*min(q.x,q.y)+c*abs(q.x-q.y),c,0.32);
}

vec3 field_light(float x,float drift){
	return mix(vec3(0.91,0.934,0.98),vec3(1.06,1.024,0.98),smoothstep(-10.0,10.0,x))*(0.9+0.2*drift);
}
