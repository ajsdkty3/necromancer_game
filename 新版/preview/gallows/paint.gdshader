shader_type spatial;
render_mode cull_disabled;
uniform vec3 tint : source_color = vec3(1.0);

varying vec3 local;
float grain(vec3 p){
	p=fract(p*0.1031);
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}
void vertex(){
	local=VERTEX;
}
void fragment(){
	float flakes=grain(floor(local*135.0));
	float patina=grain(floor(local*54.0));
	float wear=smoothstep(0.85,1.0,flakes)*UV.x;
	float incidence=1.0-abs(dot(VIEW,NORMAL));
	vec3 pigment=COLOR.rgb;
	pigment*=0.60+0.43*flakes+0.24*patina;
	pigment=mix(pigment,vec3(0.43,0.24,0.10),wear*0.53);
	pigment+=vec3(0.14,0.117,0.09)*pow(incidence,2.0);
	float low=smoothstep(0.02,0.64,local.y);
	float tarnish=smoothstep(0.62,0.90,patina)*UV.x;
	pigment=mix(pigment,vec3(0.19,0.095,0.044),0.36*tarnish);
	ALBEDO=pigment*tint*(0.86+low*0.24);
	ROUGHNESS=0.87-UV.x*0.46+0.09*flakes;
	METALLIC=UV.x*0.71;
}
