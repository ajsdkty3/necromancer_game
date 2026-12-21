shader_type canvas_item;
uniform vec2 step_px;
uniform vec2 board_size;
uniform vec2 extent;
uniform float lift;

void fragment() {
	vec2 p = (UV - 0.5) * extent - vec2(0.0, lift);
	vec2 axial = p / step_px;
	vec2 cell = 0.5 * (board_size + vec2(axial.x-axial.y, axial.x+axial.y));
	// Oblique macro lens. Keep the playable band in focus.
	float blur = smoothstep(0.32,0.52,abs(UV.y-0.48));
	vec3 soil = COLOR.rgb;
	if (blur > 0.01) {
		for (int i=1; i<=8; i++) {
			float a = float(i)*2.4;
			soil += texture(TEXTURE,UV+vec2(cos(a),sin(a))*sqrt(float(i))*blur*TEXTURE_PIXEL_SIZE).rgb;
		}
		soil /= 9.0;
	}
	// Short worn notches at lattice intersections. The far lip catches light.
	vec2 nearest = round(cell);
	if (all(greaterThanEqual(nearest,vec2(0.0))) && all(lessThanEqual(nearest,board_size))) {
		vec2 d = cell-nearest;
		float dust = texture(TEXTURE,UV+TEXTURE_PIXEL_SIZE).g;
		float wear = 0.57 + dust*0.35;
		float span = 1.0-smoothstep(0.033,0.115,length(d));
		float groove = min(abs(d.x),abs(d.y));
		vec2 lip = abs(d+vec2(0.021,-0.021));
		float aa = max(0.005, fwidth(cell.x)*0.45);
		float cut = 1.0-smoothstep(0.003,0.011+aa,groove);
		float rim = 1.0-smoothstep(0.002,0.009+aa,min(lip.x,lip.y));
		soil += (vec3(0.17,0.19,0.20)*rim-soil*0.63*cut)*span*wear;
	}
	COLOR.rgb = soil * (1.0-0.29*smoothstep(0.29,0.69,length(UV-0.5)));
}
