#include "res://preview/gallows/field_light.gdshaderinc"
uniform vec4 road_sites[8];
uniform int road_count = 0;
// Squared distance gap between adjoining pieces of cracked clay.
float fracture(vec2 p){
	vec2 cell=floor(p);
	vec2 f=fract(p);
	float first=4.0,second=4.0;
	for(int y=-1;y<=1;y++){
		for(int x=-1;x<=1;x++){
			vec2 o=vec2(float(x),float(y));
			vec2 d=o+0.12+0.76*vec2(fleck(cell+o),fleck(cell+o+7.3))-f;
			float s=dot(d,d);
			second=min(second,max(first,s));
			first=min(first,s);
		}
	}
	return second-first;
}

float stain(vec2 p,float breakup){
	return 1.0-smoothstep(0.24,0.65,length(p*vec2(0.78,1.53))+breakup);
}

vec3 carved_soil(vec2 p,float margin,float board){
	vec2 r=mat2(vec2(0.8,0.6),vec2(-0.6,0.8))*p;
	float hills=facets(p*0.73);
	float chips=facets(r*3.3+5.7);
	float crumbs=facets(p*10.7);
	float grain=texture(dirt,r*0.63).g;
	float wear=texture(dirt,p*0.27+0.31).g;
	float drift=facets(r*0.31+1.7);
	float rough=0.55*(chips-0.5)+0.37*(crumbs-0.5)+0.26*(grain-0.31);
	float boundary=margin+3.2*(hills-0.5)+2.3*rough;
	float bank=smoothstep(-2.1,1.25,boundary);
	vec3 earth=mix(vec3(0.245,0.212,0.212),vec3(0.48,0.396,0.305),0.5*hills+0.5*drift);
	vec3 heath=mix(vec3(0.177,0.146,0.143),vec3(0.416,0.34,0.199),chips*0.64+hills*0.36);
	vec3 pigment=mix(earth,heath,bank);
	// The track continues beyond both ends of the playable area.
	float crossroad=p.y+0.32*p.x-0.78*sin(p.x*0.42)-0.24*cos(p.x*0.83);
	float road=1.0-smoothstep(0.95,2.4,abs(crossroad)+1.4*rough+0.62*(hills-0.5));
	float stone=smoothstep(0.57,0.81,facets(vec2(r.x*0.35,r.y*0.96)+4.1)+rough*0.7);
	pigment=mix(pigment,vec3(0.365,0.337,0.312)*(0.76+0.5*chips),stone*0.72);
	vec3 ochre=mix(vec3(0.36,0.282,0.226),vec3(0.566,0.464,0.346),hills);
	pigment=mix(pigment,ochre,road*0.88);
	float rut=abs(crossroad+0.073*sin(p.x*2.1)+rough*0.16)-0.69-0.061*sin(p.x*1.26);
	float depth=smoothstep(0.16,0.64,facets(vec2(p.x*0.83,p.y*1.4))+rough);
	float groove=1.0-smoothstep(0.032,0.135,abs(rut)+0.085*rough);
	float ridge=1.0-smoothstep(0.0,0.069,abs(rut-0.147));
	pigment*=1.0+depth*(0.16*ridge-0.38*groove);
	float dry=smoothstep(0.48,0.75,drift+rough*0.46+stone*0.27);
	float crack=fracture(r*3.5+rough*0.13);
	pigment*=1.0-dry*(1.0-smoothstep(0.0,0.065,crack))*0.41;
	float blood=stain(p-vec2(-1.8,1.65),rough*1.8)+stain(p-vec2(4.05,-3.15),rough*1.8);
	pigment=mix(pigment,vec3(0.235,0.114,0.082),blood*0.67);
	pigment*=0.73+0.21*chips+0.26*crumbs+0.025*fleck(floor(p+extent));
	pigment*=clamp(0.64+0.68*grain+0.42*wear,0.74,1.32);
	pigment*=field_light(p.x,drift);
	pigment*=1.0-0.32*smoothstep(1.2,6.0,boundary);
	// A dark cut, a narrow raised edge, and slightly chipped corners.
	vec2 q=fract(p+extent);
	vec2 d=min(q,1.0-q);
	float cut=min(min(d.x,d.y),0.71*(d.x+d.y)-0.025);
	float aa=clamp(fwidth(p.x)+fwidth(p.y),0.003,0.034)*0.5;
	cut+=0.012*(crumbs-0.5)+0.012*(grain-0.3);
	float seam=1.0-smoothstep(0.002,0.011+aa,cut);
	float lip=1.0-smoothstep(0.003,0.013+aa,abs(cut-0.024));
	float intact=0.64+0.36*smoothstep(0.17,0.56,chips+rough);
	pigment*=1.0+board*intact*(lip*(min(q.x,1.0-q.y)<0.05?0.11:-0.05)-seam*0.44);
	for(int i=0;i<8;i++){
		float shade=smoothstep(0.0,max(0.001,contacts[i].z),distance(p,contacts[i].xy));
		pigment*=0.55+0.45*shade;
	}
	for(int i=0;i<road_count;i++){
		vec2 d=p-road_sites[i].xy;
		vec2 local=vec2(dot(d,vec2(0.902,0.433)),dot(d,vec2(-0.433,0.902)));
		float dist=length(local/road_sites[i].zw);
		pigment*=mix(0.38,1.0,smoothstep(0.12,1.0,dist+0.2*rough));
	}
	return pigment;
}
