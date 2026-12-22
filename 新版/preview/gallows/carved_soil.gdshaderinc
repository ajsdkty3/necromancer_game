#include "res://preview/gallows/verge.gdshaderinc"
#include "res://preview/gallows/field_light.gdshaderinc"
#include "res://preview/gallows/road_light.gdshaderinc"
uniform vec4 road_sites[8];
uniform int road_count = 0;
uniform bool compact_road = false;
uniform bool material_test = false;
uniform bool soft_track = false;
uniform vec4 crate_feet[6];
uniform bool outlaw_road = false;
uniform bool continuous_ground = false;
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
	float bank=material_test ? smoothstep(0.15,0.94,hills+rough) : smoothstep(-2.1,1.25,boundary);
	vec3 earth=mix(vec3(0.245,0.212,0.212),vec3(0.48,0.396,0.305),0.5*hills+0.5*drift);
	// The worn clearing varies from damp to dry clay without yellow turf stains.
	vec3 dry_bank=soft_track ? vec3(0.366,0.309,0.267) : vec3(0.416,0.34,0.199);
	vec3 heath=mix(vec3(0.177,0.146,0.143),dry_bank,chips*0.64+hills*0.36);
	vec3 pigment=mix(earth,heath,bank);
	// The track continues beyond both ends of the playable area.
	float crossroad=p.y+0.32*p.x-0.78*sin(p.x*0.42)-0.24*cos(p.x*0.83);
	float road=1.0-smoothstep(0.95,2.4,abs(crossroad)+1.4*rough+0.62*(hills-0.5));
	float stone=smoothstep(0.57,0.81,facets(vec2(r.x*0.35,r.y*0.96)+4.1)+rough*0.7);
	pigment=mix(pigment,vec3(0.365,0.337,0.312)*(0.76+0.5*chips),stone*0.72);
	vec3 ochre=mix(vec3(0.36,0.282,0.226),vec3(0.566,0.464,0.346),hills);
	pigment=mix(pigment,ochre,road*(soft_track ? 0.26 : 0.88));
	float rut=abs(crossroad+0.073*sin(p.x*2.1)+rough*0.16)-0.69-0.061*sin(p.x*1.26);
	float depth=smoothstep(0.16,0.64,facets(vec2(p.x*0.83,p.y*1.4))+rough);
	float groove=1.0-smoothstep(0.032,0.135,abs(rut)+0.085*rough);
	float ridge=1.0-smoothstep(0.0,0.069,abs(rut-0.147));
	if(soft_track) depth*=0.38;
	pigment*=1.0+depth*(0.16*ridge-0.38*groove);
	float dry=smoothstep(0.48,0.75,drift+rough*0.46+stone*0.27);
	float crack=fracture(r*3.5+rough*0.13);
	pigment*=1.0-dry*(1.0-smoothstep(0.0,0.065,crack))*0.41;
	float blood=stain(p-vec2(-1.8,1.65),rough*1.8)+stain(p-vec2(4.05,-3.15),rough*1.8);
	if(!material_test) pigment=mix(pigment,vec3(0.235,0.114,0.082),blood*0.67);
	pigment*=0.73+0.21*chips+0.26*crumbs+(material_test ? 0.012 : 0.025*fleck(floor(p+extent)));
	pigment*=clamp(0.64+0.68*grain+0.42*wear,0.74,1.32);
	if(compact_road){
		// Broad, worn path with a quieter surface inside the playable grid.
		float path=1.0-smoothstep(0.35,2.95,abs(crossroad)+rough*0.58+0.55*(hills-0.5));
		if(outlaw_road) path*=0.32;
		if(soft_track) path*=0.28;
		vec3 clay=mix(vec3(0.321,0.272,0.232),vec3(0.414,0.342,0.269),path);
		float tile=fleck(floor(p+extent))-0.5;
		clay*=1.0+(material_test ? 0.0 : 0.06*tile)+0.12*(hills-0.5)+0.38*(grain-0.31)+0.10*(crumbs-0.5)+0.15*(wear-0.31);
		float verge=smoothstep(-1.55,0.92,margin+1.16*(hills-0.5)+0.84*rough);
		if(material_test){
			// The trampled clearing follows the track and continues outside the cells.
			float clearing=length((p+vec2(0.0,crossroad*0.18))/vec2(8.6,6.4));
			float scrub=smoothstep(0.46,1.28,clearing+0.42*(hills-0.5)+rough*0.52);
			pigment=mix(clay,mix(heath,pigment,0.64),0.24+0.56*scrub);
		}else if(continuous_ground){
			// The grid changes the wear of the earth, not its exposure.
			float scrub=smoothstep(-2.3,1.6,margin+1.7*(hills-0.5)+rough);
			vec3 verge_soil=mix(heath,pigment,0.55);
			verge_soil=mix(verge_soil,vec3(0.267,0.237,0.218),0.32);
			pigment=mix(clay,verge_soil,scrub*0.68);
		}else{
			pigment=mix(clay,mix(heath,pigment,0.67)*0.88,verge);
		}
	}
	if(continuous_ground){
		float shade=smoothstep(4.0,13.0,length(p)+1.8*(hills-0.5));
		pigment*=road_light(p.x)*(0.71+0.09*drift-0.14*shade);
	}else if(outlaw_road){
		// One diffuse gradient across the field, independent of the road.
		float edge_fade=smoothstep(-0.65,3.1,margin+rough*0.55);
		pigment=mix(pigment,vec3(0.224,0.193,0.177),edge_fade*0.36);
		pigment*=road_light(p.x);
		pigment*=0.97+0.06*drift;
		pigment*=1.0-edge_fade*0.31;
	}else{
		pigment*=field_light(p.x,drift);
	}
	if(!continuous_ground) pigment*=1.0-0.32*smoothstep(1.2,6.0,boundary);
	if(material_test){
		float tooth=texture(dirt,r*1.37).g-0.31;
		float scuff=texture(dirt,p*vec2(0.55,0.21)+0.57).g-0.31;
		pigment*=1.0+0.45*scuff+0.32*tooth+0.12*(crumbs-0.5)-0.10*bank;
		// Flecks of darker, less compacted earth between worn footfalls.
		vec2 drift_uv=vec2(chips-0.5,wear-0.31)*vec2(0.077,0.145)+vec2(rough,tooth)*0.046;
		vec2 gap=abs(fract(p+extent+drift_uv+0.5)-0.5);
		float width=0.042+0.052*rough+0.013*grain;
		vec2 trace=1.0-smoothstep(vec2(0.0),vec2(width)+0.5*fwidth(p),gap);
		vec2 strength=smoothstep(vec2(0.19),vec2(0.72),vec2(chips,1.0-chips)+rough*0.44+scuff);
		float eroded=smoothstep(0.33,0.70,crumbs*0.58+0.42*grain+0.72*scuff);
		trace*=(0.105+0.12*strength)*(1.0-0.73*eroded);
		float fade=1.0-smoothstep(-0.42,0.24,margin+rough*0.65+0.35*(hills-0.5));
		pigment*=1.0-fade*max(trace.x,trace.y);
	}else{
		// A dark cut, a narrow raised edge, and slightly chipped corners.
		vec2 q=fract(p+extent);
		vec2 d=min(q,1.0-q);
		float cut=min(min(d.x,d.y),0.71*(d.x+d.y)-0.025);
		float aa=clamp(fwidth(p.x)+fwidth(p.y),0.003,0.034)*0.5;
		cut+=0.012*(crumbs-0.5)+0.012*(grain-0.3);
		float seam=1.0-smoothstep(0.002,0.011+aa,cut);
		float lip=1.0-smoothstep(0.003,0.013+aa,abs(cut-0.024));
		float intact=0.64+0.36*smoothstep(0.17,0.56,chips+rough);
		if(compact_road) intact=0.83;
		pigment*=1.0+board*intact*(lip*(min(q.x,1.0-q.y)<0.05?0.11:-0.05)-seam*0.44);
	}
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
	if(soft_track && margin> -0.65){
		float bank_shadow=smoothstep(-0.95,3.6,margin+1.65*(drift-0.5)+rough);
		pigment*=mix(vec3(1.0),vec3(0.76,0.78,0.82),bank_shadow);
		pigment*=verge_shade(p);
	}
	if(material_test && margin> -0.65){
		for(int i=0;i<6;i++){
			vec2 axis=crate_feet[i].zw;
			if(dot(axis,axis)<0.1) break;
			vec2 delta=p-crate_feet[i].xy;
			vec2 local=vec2(dot(delta,axis),dot(delta,vec2(-axis.y,axis.x)));
			float gap=length(max(abs(local)-vec2(0.41,0.37),vec2(0.0)));
			pigment*=0.38+0.62*smoothstep(0.0,0.24,gap);
		}
	}
	return pigment;
}
