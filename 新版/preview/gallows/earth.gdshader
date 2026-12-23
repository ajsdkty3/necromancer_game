shader_type spatial;
uniform sampler2D dirt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grassland : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool twilight = false;
uniform bool dusk = false;
uniform bool classic = false;
uniform bool wilderness = false;
uniform bool raised_banks = false;
uniform bool carved_field = false;
uniform bool felt = false;
uniform bool baked_field = false;
uniform sampler2D baked_ground : filter_linear_mipmap, repeat_disable;
uniform vec2 extent;
uniform float half_size = 3.0;
uniform vec2 centers[27];
uniform vec2 lifted = vec2(-1.0,0.0);
uniform vec3 contacts[8];
uniform int count;
uniform vec4 fills[375];
uniform vec4 edges[375];
uniform vec4 ink[375];
varying vec2 pos;
varying float bank_occlusion;
#include "res://preview/gallows/carved_soil.gdshaderinc"
void vertex(){
	pos=VERTEX.xz;
	float edge=max(abs(pos.x)-extent.x,abs(pos.y)-extent.y)+half_size;
	VERTEX.y += smoothstep(half_size+0.04,half_size+1.6,edge)*(0.12+0.08*sin(pos.x*4.0+pos.y)*cos(pos.y*3.0));
	bank_occlusion=0.0;
	if(raised_banks){
		float shoulder=smoothstep(.22,1.52,edge-half_size);
		float opening=smoothstep(.72,2.35,abs(pos.y+.32*pos.x));
		float hollow=smoothstep(1.8,3.9,distance(pos,vec2(1.56,6.83)));
		float camp=smoothstep(2.8,4.1,distance(pos,vec2(10.26,-2.19)));
		bank_occlusion=opening*(1.0-smoothstep(.15,1.08,abs(edge-half_size-.74+.16*sin(pos.x*2.2+pos.y*2.6))));
		VERTEX.y+=shoulder*opening*hollow*camp*(.245+.055*sin(pos.x*1.7+pos.y));
	}
}
// Overlap adjacent samples so only the bare middle of the soil map is used.
vec3 soil_patch(vec2 id,vec2 uv,vec2 dx,vec2 dy){
	vec2 offset=fract(sin(vec2(dot(id,vec2(32.7,79.1)),dot(id,vec2(57.2,19.4))))*4271.7);
	return textureGrad(dirt,uv+(offset-0.5)*0.17,dx,dy).rgb;
}
vec3 soil_tile(vec2 p){
	vec2 id=floor(p/4.0);
	vec2 u=fract(p/4.0);
	vec2 w=smoothstep(vec2(0.25),vec2(0.75),u);
	vec2 a=0.5+u*0.33;
	vec2 dx=dFdx(p)*0.0825,dy=dFdy(p)*0.0825;
	return mix(mix(soil_patch(id,a,dx,dy),soil_patch(id+vec2(1,0),a-vec2(0.33,0),dx,dy),w.x),
	           mix(soil_patch(id+vec2(0,1),a-vec2(0,0.33),dx,dy),soil_patch(id+1.0,a-0.33,dx,dy),w.x),w.y);
}
void fragment(){
	vec2 uv=pos/(half_size*2.0+4.0)+0.5;
	vec3 c=wilderness?soil_tile(pos):texture(dirt,uv).rgb;
	float h=dot(c,vec3(0.3,0.6,0.1));
	vec2 f=fract(pos+extent+0.5)-0.5;
	float edge=max(abs(pos.x)-extent.x,abs(pos.y)-extent.y)+half_size;
	float board=1.0-smoothstep(half_size+0.012,half_size+0.024,edge);
	float grain=(h-0.1)*0.024;
	float dist=min(abs(f.x),abs(f.y))+grain;
	float aa=clamp(fwidth(dist),0.002,0.014);
	float seam=1.0-smoothstep(0.007,0.015+aa,dist);
	float lip=1.0-smoothstep(0.003,0.011+aa,min(abs(f.x-0.021),abs(f.y+0.021))+grain);
	if(baked_field){
		float contact=0.0;
		for(int i=0;i<count;i++){
			vec2 delta=pos-centers[i];
			float rim=1.0-smoothstep(0.35,0.46,length(delta));
			float falloff=1.0-smoothstep(0.20,0.69,length(delta+key_axis()*0.145));
			float height = i == int(lifted.x) ? lifted.y : 0.0;
			contact=max(contact,0.40*rim*(1.0-height)+0.15*falloff);
		}
		ALBEDO=texture(baked_ground,pos/64.0+0.5).rgb*(1.0-contact)*(1.0-.21*bank_occlusion);
		if(raised_banks){
			float far_soil=smoothstep(8.5,14.0,-pos.y)*(1.0-smoothstep(0.0,8.0,pos.x));
			ALBEDO=mix(ALBEDO,vec3(.203,.173,.147),far_soil*.27);
		}
		h=0.15;
	}else{
	if(felt){
		float nap=texture(dirt,pos/4.3).g;
		float flecks=texture(grassland,pos/6.0).g;
		float track=abs(abs(pos.y-0.42*sin(pos.x*0.92))-0.73);
		float rut=1.0-smoothstep(0.01,0.10,track+0.12*(nap-0.5));
		c=vec3(0.32,0.271,0.214)*(0.54+0.47*nap+0.56*flecks+0.11*h);
		c*=1.0-0.13*rut+board*(lip*0.116-0.28*seam);
		h=nap;
	}else if(!classic && half_size>4.0){
		float grit=h-dot(textureLod(dirt,uv,3.4).rgb,vec3(0.3,0.6,0.1));
		float fine=1.0-smoothstep(5.5,7.6,edge);
		c=mix(c,texture(dirt,uv,1.4).rgb,0.55*fine);
		// Worn wheel grooves and displaced soil. Preserve cleaner corners
		// where tracks intersect to make the movement grid easy to count.
		vec2 drift=sin(pos.yx*4.3+floor(pos+0.5)*2.1)*0.014+grit*0.10;
		vec2 rut=f+drift*smoothstep(0.0,0.18,abs(f.yx));
		float wear=texture(dirt,pos*0.048+0.23,1.6).r;
		float strength=clamp(0.32+2.3*(wear-0.49)+grit,0.08,0.48);
		float crossroad=1.0-smoothstep(0.04,0.16,length(f));
		float width=0.027+aa*0.8;
		float groove=1.0-smoothstep(0.002,width,min(abs(rut.x),abs(rut.y)));
		float bank=1.0-smoothstep(0.0,width,min(abs(rut.x-0.026),abs(rut.y+0.026)));
		float gaps=smoothstep(0.12,0.42,max(abs(f.x),abs(f.y)));
		float scuff=sin(pos.x*13.0+pos.y*9.0+wear*6.0);
		strength*=1.0-gaps*(0.5+0.43*scuff);
		c*=1.0+board*(strength+0.19*crossroad)*(bank*0.23-groove*0.62);
		vec2 wild_uv=pos/11.0+vec2(0.37,0.13);
		vec2 alt_uv=mat2(vec2(0.8,0.6),vec2(-0.6,0.8))*pos/8.5;
		float patches=smoothstep(-0.9,0.9,sin(pos.x*1.31+sin(pos.y*2.4))+cos(pos.y*1.58+pos.x*0.55));
		vec3 grass=mix(texture(grassland,wild_uv,1.2).rgb,texture(grassland,alt_uv,1.05).rgb,patches);
		float margin=edge+0.6*(patches-0.5)+0.29*sin(pos.x*2.1+pos.y*1.6)+0.22*sin(pos.y*3.3-pos.x*1.27)+grit*0.7;
		float blend=max(smoothstep(7.35,7.95,edge),smoothstep(5.18,7.55,margin));
		c=mix(c*0.66,grass*vec3(0.76,0.81,0.86),blend);
		h=mix(h,grass.g,blend);
		}
	if(felt || (!classic && half_size>4.0 && edge>5.4)){
			for(int j=0;j<8;j++){
				vec2 delta=pos-contacts[j].xy;
				vec2 d=vec2(delta.x+delta.y,(delta.x-delta.y)*2.5);
				c*=mix(0.38,1.0,smoothstep(0.22,0.8,length(d)/max(contacts[j].z,0.01)));
			}
	}else if(wilderness){
		vec2 rotated=mat2(vec2(0.8,0.6),vec2(-0.6,0.8))*pos;
		vec3 straw=texture(grassland,rotated/8.5).rgb;
		vec3 litter=texture(grassland,pos/6.4+0.31).rgb;
		float patches=sin(pos.x*1.2+sin(pos.y*1.7))+cos(rotated.y*1.8);
		float margin=edge-half_size+0.31*patches+0.85*(straw.g-0.1)+0.11*sin(rotated.x*5.3);
		float bank=smoothstep(-1.35,1.45,margin);
		vec3 verge=mix(straw,litter,smoothstep(-1.3,1.6,patches))*vec3(1.06,1.28,1.14);
		vec3 track=mix(c,soil_tile(rotated*1.32),0.41)*vec3(1.26,1.19,1.14)*(0.82+0.92*litter.g+0.062*patches);
		c=mix(track,verge,bank)*(1.0-0.34*smoothstep(1.0,5.0,margin));
		c*=1.0+board*(lip*0.16-seam*0.53);
		h=dot(c,vec3(0.3,0.6,0.1));
	}else if(twilight){
		// Project the painted clearing onto the ground, anchored in world space.
		vec2 frame=vec2(dot(pos,vec2(0.902,0.433)),dot(pos,vec2(-0.433,0.902)));
		vec2 field=frame/vec2(31.0,24.5)+0.5;
		vec2 mirrored=1.0-abs(mod(field,2.0)-1.0);
		c=texture(grassland,mirrored*0.998+0.001).rgb;
		c*=vec3(0.81,0.86,0.91)*(1.0+board*(lip*0.17-seam*0.48));
		h=dot(c,vec3(0.3,0.6,0.1));
	}else if(classic && !carved_field){
		vec2 field=pos/(extent*2.0+vec2(8.6))+0.5;
		vec3 moor=texture(grassland,field).rgb;
		// Both strips sample only the grassy outer banks of the clearing.
		vec2 verge=vec2(0.5+0.39*sin(pos.x*0.32+pos.y*0.22),0.085+0.051*sin(pos.y*1.26-pos.x*0.38));
		vec2 bank_uv=vec2(0.91+0.052*sin(pos.x*1.32+pos.y*0.36),0.5+0.4*sin(pos.y*0.28-pos.x*0.29));
		vec3 outside=mix(texture(grassland,verge).rgb,texture(grassland,bank_uv).rgb,0.5+0.33*sin(pos.x*1.8+pos.y));
		float bank=smoothstep(half_size+2.2,half_size+4.1,edge+0.18*sin(pos.x*2.4+pos.y*1.8));
		if(extent.x!=extent.y){
			vec2 tile=abs(fract((abs(pos)-extent-2.0)/9.0)*2.0-1.0);
			vec2 edge_uv=pos/18.0+0.5;
			vec3 along=texture(grassland,vec2(edge_uv.x,0.025+tile.y*0.13)).rgb;
			vec3 across=texture(grassland,vec2(0.025+tile.x*0.13,edge_uv.y)).rgb;
			outside=mix(along,across,smoothstep(-1.0,1.0,abs(pos.x)-extent.x-abs(pos.y)+extent.y));
		}
		moor=mix(moor,outside,bank);
		float detail=texture(dirt,pos/6.3).g;
		c=moor*(0.70+0.39*detail)+vec3(0.019,0.018,0.017);
		if(dusk){
			// Gravel under a gap in storm clouds, with colder, shaded grass banks.
			vec3 gravel=texture(dirt,pos/9.6+0.5).rgb;
			float shade=smoothstep(-2.1,1.75,edge-half_size+0.4*sin(pos.x*1.9+pos.y)+0.32*cos(pos.y*2.2));
			float light=0.5+0.29*sin(dot(pos,vec2(0.42,0.64)))+0.21*cos(pos.x*0.8-pos.y*0.51);
			vec3 earth=mix(moor,gravel,0.48*(1.0-shade));
			float value=dot(earth,vec3(0.30,0.59,0.11));
			c=mix(earth,vec3(value),0.44)*mix(vec3(0.92,0.93,1.11),vec3(1.03,1.00,0.93),light);
			c*=mix(0.41,0.56,light)*(1.0-0.40*shade);
			c+=vec3(0.012,0.015,0.019);
		}
		float wear=clamp(0.48+(detail-0.35)*0.45,0.35,0.82);
		float notch=1.0-smoothstep(0.025,0.15,length(f));
		c*=1.0+board*(wear+0.19*notch)*(lip*0.33-seam*0.76);
		h=dot(c,vec3(0.3,0.6,0.1));
	}else if(half_size<=4.0){
		c=mix(c,vec3(0.009,0.007,0.006),seam*board*0.83);
		c+=vec3(0.21,0.18,0.125)*lip*board*0.66;
	}
	float outer=1.0-smoothstep(half_size,half_size+2.4,edge);
	float cloud=0.88+0.12*sin(pos.x*1.6+pos.y+sin(pos.y*3.0));
	float contact=0.0;
	for(int i=0;i<27;i++){
		if (i<count) {
			if(road_half_width>0.0){
				vec2 delta=pos-centers[i];
				if(material_test){
					// Tight contact at the 0.38 radius, soft falloff beyond the rim.
					float rim=1.0-smoothstep(0.35,0.46,length(delta));
					float falloff=1.0-smoothstep(0.20,0.69,length(delta+key_axis()*0.145));
					float height = i == int(lifted.x) ? lifted.y : 0.0;
					contact=max(contact,0.40*rim*(1.0-height)+0.15*falloff);
					continue;
				}
				float seat=1.0-smoothstep(0.32,0.52,length(delta));
				vec2 offset=key_side==0.0 ? vec2(0.21,0.055) : -key_axis()*0.34;
				float cast=1.0-smoothstep(0.18,0.62,length(delta-offset));
				contact=max(contact,0.48*seat+0.28*cast);
				continue;
			}
			float d=distance(pos,centers[i]);
			if (!classic && half_size>4.0) {
				c*=mix(0.27,1.0,smoothstep(0.335, felt?0.52:0.435,d));
			} else c*=0.29+0.71*smoothstep(0.30,0.49,d);
		}
	}

	float grey=!classic && half_size>4.0?dot(c,vec3(0.3,0.6,0.1)):h;
	ALBEDO=mix(c,vec3(grey),0.24)*vec3(0.81,0.84,0.94)*cloud*(0.37+0.63*outer);
	if(!classic && half_size>4.0) ALBEDO=mix(c,vec3(grey),0.17)*vec3(0.84,0.85,0.91)*(0.7+0.3*cloud);
	if(classic && !carved_field){
		ALBEDO=mix(c,vec3(h),0.18)*vec3(0.93,0.97,1.03);
		for(int i=0;i<8;i++){
			if(i>=3 && !dusk) break;
			vec2 delta=pos-contacts[i].xy;
			vec2 d=vec2(delta.x+delta.y,(delta.x-delta.y)*2.0);
			ALBEDO*=mix(0.43,1.0,smoothstep(0.14,0.8,length(d)/max(contacts[i].z,0.01)));
		}
	}
	if(carved_field){
		ALBEDO=carved_soil(pos,edge-half_size,board)*(1.0-contact)*(1.0-.21*bank_occlusion);
		if(raised_banks){
			float far_soil=smoothstep(8.5,14.0,-pos.y)*(1.0-smoothstep(0.0,8.0,pos.x));
			ALBEDO=mix(ALBEDO,vec3(.203,.173,.147),far_soil*.27);
		}
		h=0.15;
	}
	}
	if(edge<half_size){
		ivec2 cell=ivec2(floor(pos+extent));
		int k=cell.x+int(2.0*half_size)*cell.y;
		vec2 q=fract(pos+extent);
		vec4 sides=vec4(q,1.0-q);
		vec4 paint=ink[k];
		float width=0.017+aa;
		vec4 mask=(1.0-smoothstep(vec4(0.0),vec4(width),sides))*edges[k];
		float line=max(max(mask.x,mask.y),max(mask.z,mask.w));
		ALBEDO=mix(ALBEDO,fills[k].rgb,fills[k].a*0.56);
		ALBEDO=mix(ALBEDO,paint.rgb,line*paint.a);
	}
	ROUGHNESS=0.88-h*0.22;
	SPECULAR=0.07;
	NORMAL=normalize(NORMAL+vec3(-dFdx(h),dFdy(h),0.0)*(!classic && half_size>4.0?0.18:0.55));
}
