shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled;

void vertex(){
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x,0.,INV_VIEW_MATRIX[0].z));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(right,0.),vec4(0.,1.,0.,0.),
		vec4(cross(right,vec3(0.,1.,0.)),0.),MODEL_MATRIX[3]);
}

void fragment(){
	float h = 1.0-UV.y;
	float x = UV.x-.5-.092*(1.0-h);
	float phase = TIME*1.6-h*8.0;
	float drift = h*(.18+.083*sin(phase*.52)+.066*sin(phase+1.3));
	float w = .025+.108*h;
	float haze = 0.0;
	for(int i=0;i<3;i++){
		float a = float(i)*2.09;
		float lane = x-drift-.074*cos(a)-.038*h*sin(phase*1.8+a);
		float veil = 1.0-smoothstep(.0,w,abs(lane));
		haze += veil*(.5+.5*sin(phase+a+sin(phase*.53+a)));
	}
	ALBEDO = vec3(.61,.57,.51);
	ALPHA = .145*haze*smoothstep(.0,.1,h)*(1.-smoothstep(.27,.98,h))*(.68+.32*sin(TIME*.81-h*3.));
}
