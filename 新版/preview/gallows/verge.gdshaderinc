// World-space footprints shared by the ground and grass.
uniform vec4 shelter;
uniform vec4 scavenger_site;

vec2 at_site(vec2 p, vec4 site){
	vec2 d=p-site.xy;
	return vec2(dot(d,site.zw),dot(d,vec2(-site.w,site.z)));
}

float verge_shade(vec2 p){
	vec2 tent=at_site(p,shelter);
	vec2 bones=at_site(p,scavenger_site);
	float hem=length(max(abs(tent)-vec2(1.26,1.1),vec2(0.0)));
	float ribs=length(max(abs(bones-vec2(0.02,-0.05))-vec2(0.48,0.13),vec2(0.0)));
	float skull=length((bones-vec2(-1.34,0.16))*vec2(0.69,1.1));
	float bed=min(ribs,skull);
	float crow=length(bones-vec2(1.06,0.015));
	float hearth=length(tent-vec2(0.76,2.64));
	float under=min(hem,bed);
	return (0.62+0.38*smoothstep(0.0,0.44,under))
		*(0.68+0.32*smoothstep(0.0,0.27,crow))
		*(0.51+0.49*smoothstep(0.31,0.94,hearth));
}
