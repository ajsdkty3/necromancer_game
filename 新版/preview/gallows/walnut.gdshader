shader_type spatial;
varying vec2 p;
void vertex(){
	p=vec2(VERTEX.x+VERTEX.z,VERTEX.z-VERTEX.x)*0.7071;
}
float hash(vec2 a){
	vec3 b=fract(a.xyx*vec3(0.1031,0.1030,0.0973));
	b+=dot(b,b.yzx+33.33);
	return fract((b.x+b.y)*b.z);
}
float noise(vec2 a){
	vec2 i=floor(a),f=smoothstep(vec2(0.),vec2(1.),fract(a));
	return mix(mix(hash(i),hash(i+vec2(1,0)),f.x),
		mix(hash(i+vec2(0,1)),hash(i+1.),f.x),f.y);
}
void fragment(){
	float v=p.y+0.22*noise(p*vec2(0.18,0.6))+0.035*sin(p.x*0.91);
	float grain=noise(vec2(p.x*0.5,v*26.0))*0.25+noise(vec2(p.x*0.12,v*4.0))*0.45+noise(p*0.3)*0.3;
	float edge=(abs(p.x)+abs(p.y))*0.7071;
	float contact=smoothstep(7.98,8.68,edge);
	ALBEDO=mix(vec3(0.075,0.056,0.052),vec3(0.17,0.135,0.115),grain)*mix(0.23,1.,contact);
	ROUGHNESS=0.64;
	SPECULAR=0.16;
}
