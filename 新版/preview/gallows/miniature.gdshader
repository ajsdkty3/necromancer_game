shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 pigment : source_color = vec3(1.0);
uniform int layer = 0; // props, trees, grass, loose stone
#include "res://preview/gallows/verge.gdshaderinc"
uniform bool windswept = false;
varying vec3 pos;
varying vec3 face;

// Shared wind front in board coordinates. Short ripples ride slower gusts.
float wind(vec2 p,float t){
	float along=dot(p,vec2(0.91,0.41));
	float gust=0.5+0.5*sin(1.37*t-0.92*along+0.53*sin(p.y*1.7-0.61*t));
	return 0.09+gust*(0.56+0.24*sin(3.8*t-2.6*along)+0.11*sin(6.1*t+3.2*p.y-5.0*p.x));
}

void vertex(){
	pos=VERTEX;
	face=NORMAL;
	if(layer==2){
		float breeze=wind(UV,TIME);
		float bend=breeze*UV2.x;
		if(windswept){
			float front=sin(.86*TIME-dot(UV,vec2(.64,.32))+.54*sin(UV.y*1.16));
			float gust=smoothstep(.46,.97,front)*smoothstep(.25,.81,breeze);
			bend*=.30+1.62*gust;
			if(UV2.x<0.0){
				// Lift only the loose leaves caught by this gust.
				float seed=fract(sin(dot(UV,vec2(14.32,39.16)))*438.1);
				float lift=gust*smoothstep(.25,.81,seed);
				float a=lift*(1.7+sin(6.2*TIME+seed*9.));
				vec2 local=VERTEX.xz-UV;
				VERTEX.xz=UV+mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*local;
				VERTEX+=lift*vec3(.18,.075+.045*sin(8.*TIME+seed*4.),.065);
				bend=0.0;
			}
			float sweep=0.49+0.23*sin(dot(UV,vec2(0.84,-1.78)));
			// Blend from the long edge to the short edge around the corners.
			vec2 edge=abs(UV)-vec2(7.0,5.0);
			float side=smoothstep(-1.45,1.45,edge.x-edge.y);
			vec2 tangent=normalize(vec2(1.0-side,-side*sign(UV.x*UV.y+0.001)));
			float turn=smoothstep(-0.5,0.4,max(edge.x,edge.y));
			VERTEX+=mix(vec3(0.92,-0.26,0.31),vec3(tangent.x,-0.25,tangent.y),turn)*sweep*max(UV2.x,0.0);
		}
		VERTEX+=bend*vec3(0.37,-0.105,0.14);
	}else if(layer==0 && UV.y < -0.5 && UV.x>0.0){
		float phase=3.5*TIME-4.0*pos.x+2.5*pos.y-1.6*pos.z;
		float push=wind(pos.xz,TIME)*UV.x;
		VERTEX+=push*vec3(0.115,0.048*sin(phase),0.052+0.034*cos(phase));
		face+=push*vec3(0.31*cos(phase),0.34*sin(phase),-0.18*cos(phase));
	}
}

void fragment(){
	vec3 n=normalize(face);
	vec3 base=COLOR.rgb*pigment;
	vec2 p=pos.xz+pos.y*vec2(0.37,0.83);
	float dust=texture(grain,p*0.38).g-0.31;
	float mottling=texture(grain,p*0.095).g-0.31;
	float key=dot(n,normalize(vec3(-0.5,0.84,0.28)));
	float light=0.41+0.71*smoothstep(-0.52,1.0,key);
	float brush=0.0;
	vec3 chalk=vec3(0.86,0.69,0.49);
	if(layer==2){
		// Keep groups of stems together, with one muted straw tone per patch.
		float straw=dot(base,vec3(0.30,0.58,0.12));
		base=mix(base,vec3(1.09,0.97,0.72)*straw,0.54);
		light=0.98+0.75*mottling+0.20*dust;
		chalk=vec3(0.86,0.68,0.39);
		brush=0.085*smoothstep(0.20,0.55,straw);
	}else if(layer==3 || (layer==0 && UV2.x<0.0)){
		vec2 stone_uv=p+pos.y*vec2(0.2,-0.7);
		float grit=texture(grain,stone_uv*1.3).g-0.31;
		base=mix(base,vec3(0.37,0.34,0.31),0.24);
		light*=0.97+0.94*dust+0.45*grit+0.55*mottling;
		chalk=vec3(0.78,0.73,0.64);
		if(layer==0 && UV2.y>0.0){
			vec2 dist=min(UV,1.0-UV)*abs(UV2);
			float d=min(dist.x,dist.y)+0.026*dust;
			float aa=clamp(fwidth(d),0.003,0.023);
			light*=0.65+0.35*smoothstep(0.0,0.014+aa,d);
			brush=0.115*(1.0-smoothstep(0.0,0.018+aa,abs(d-0.026)));
		}else{
			brush=0.09*smoothstep(0.02,0.17,grit+dust)*max(0.0,n.y);
		}
	}else if(layer==0 && UV.y < -0.5){
		// Broad canvas folds along the ridge, with a darker damp hem.
		float folds=sin(pos.z*15.0+pos.x*6.0+1.9*mottling+pos.y*1.4);
		light=mix(light,0.79,0.36)*(0.83+0.20*smoothstep(0.1,1.3,pos.y));
		light*=1.0+0.09*folds+0.69*dust+0.45*mottling;
		base=mix(base,vec3(0.34,0.29,0.245),0.48);
		light*=0.85;
	}else{
		bool iron=layer==0 && UV2.y<0.0;
		vec2 uv=layer==0 ? UV*abs(UV2) : vec2(pos.y,pos.x+pos.z);
		uv.y+=0.009*sin(uv.x*7.0)+0.045*mottling;
		float fibres=texture(grain,uv*vec2(0.21,2.6)).g-0.31;
		light*=1.02+0.62*dust+0.44*mottling+(iron?0.25:1.12)*fibres;
		if(layer==1){
			float bark=UV.y+0.11*sin(UV.x*16.0+pos.z)+0.5*dust;
			float ridge=smoothstep(0.04,0.29,abs(bark-0.5));
			light*=0.92-0.16*ridge+0.24*dust;
			brush=0.041*max(0.0,key)*(1.0-ridge);
		}
		if(layer==0){
			vec2 dist=min(UV,1.0-UV)*abs(UV2);
			float d=min(dist.x,dist.y);
			float aa=clamp(fwidth(d),0.002,0.017);
			float edge=1.0-smoothstep(0.001,0.011+aa,d);
			float corners=smoothstep(0.018,0.07,min(abs(UV2.x),abs(UV2.y)));
			brush=edge*(iron?0.07:0.10)*clamp(0.86+2.5*dust,0.3,1.3);
			light*=iron?0.76:0.98;
			light*=1.0-corners*0.42*(1.0-smoothstep(0.0,0.067,d));
			if(!iron){
				float veins=sin(uv.y*215.0+sin(uv.x*9.0+uv.y*38.0)+fibres*6.0);
				light*=1.0-0.22*smoothstep(0.58,0.99,veins)*(1.0-smoothstep(0.009,0.021,fwidth(uv.y)));
				brush+=0.10*pow(max(0.0,key),5.0)*smoothstep(0.01,0.095,fibres);
			}else{
				brush+=0.23*pow(max(0.0,key),7.0);
			}
			if(iron) chalk=vec3(0.68,0.64,0.59);
		}
	}
	if(windswept) brush*=.32;
	vec3 paint=base*light+chalk*brush*(0.66+0.34*max(0.0,key));
	paint*=mix(vec3(0.95,0.96,1.0),vec3(1.04,1.0,0.93),smoothstep(-8.0,8.0,pos.x));
	paint*=0.79+0.21*smoothstep(0.03,0.42,pos.y);
	if(windswept){
		float edge=max(abs(pos.x)-7.0,abs(pos.z)-5.0);
		float shade=smoothstep(-0.95,3.6,edge+1.6*mottling);
		paint*=mix(vec3(1.0),vec3(0.82,0.84,0.87),shade);
		if(layer==2 || layer==3){
			paint*=verge_shade(pos.xz);
			paint=mix(paint,vec3(0.17,0.135,0.11),0.13);
		}else{
			float mud=1.0-smoothstep(0.11,0.56,pos.y+0.16*dust);
			paint=mix(paint,vec3(0.12,0.091,0.07),0.32*mud);
		}
		// Unlit miniature paint: dull the dry-brushed edges and use broad,
		// patchy earth stains rather than sparkling highlights.
		float value=dot(paint,vec3(.30,.58,.12));
		vec3 soil=vec3(1.13,.98,.81)*value;
		paint=mix(paint,soil,layer==2 ? .45 : .66);
		float tooth=clamp(.48*dust+.32*mottling,-.115,.085);
		float scale=layer==2 ? 1.015 : .94;
		paint*=(scale+tooth)/(1.0+.82*value);
	}
	ALBEDO=paint/(1.0+0.36*paint)+vec3(0.018,0.015,0.014);
}
