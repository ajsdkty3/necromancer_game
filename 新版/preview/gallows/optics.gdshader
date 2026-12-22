shader_type canvas_item;
uniform sampler2D scene : hint_screen_texture, filter_linear;
uniform bool dusk = false;
uniform bool sharp_battle = false;
uniform bool open_field = false;
uniform bool graded = false;
uniform bool battlefield = false;
void fragment(){
	vec2 uv=SCREEN_UV;
	float radius=smoothstep(0.26,0.54,abs(uv.y-0.49))*3.6+0.73;
	if (battlefield) radius=0.18+1.9*smoothstep(0.36,0.52,abs(uv.y-0.5));
	if(graded) radius=0.35+3.2*smoothstep(0.27,0.55,abs(uv.y-0.48));
	vec3 c=texture(scene,uv).rgb*2.0;
	if(sharp_battle){ c=texture(scene,uv).rgb*10.0; }else{
	for (int i=0; i<8; i++){
		float a=float(i)*2.4;
		c+=texture(scene,uv+vec2(cos(a),sin(a))*sqrt(float(i+1)/8.0)*radius*SCREEN_PIXEL_SIZE).rgb;
	}
	}
	float edge=smoothstep(0.31,0.7,length(uv-0.5));
	float grain=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(0.06711,0.00583))))-0.5;
	if(graded){
		vec3 rgb=c*0.1;
		float y=dot(rgb,vec3(0.3,0.6,0.1));
		rgb=mix(vec3(y),rgb,1.05);
		rgb+=vec3(-0.008,0.006,0.014)*(1.0-smoothstep(0.15,0.43,y));
		rgb+=vec3(0.045,0.012,-0.028)*smoothstep(0.35,0.80,y);
		c=10.0*((rgb-0.23)*1.04+0.23);
	}
	if(dusk){
		vec3 rgb=c*0.1;
		float luma=dot(rgb,vec3(0.30,0.59,0.11));
		rgb+=vec3(0.008,-0.001,0.012)*(1.0-smoothstep(0.09,0.32,luma));
		c=10.0*rgb*(1.0-0.27*edge);
	}
	COLOR=vec4(c*0.1*(1.0-edge*(open_field?0.0:0.35))+grain*0.014,1.0);
}
