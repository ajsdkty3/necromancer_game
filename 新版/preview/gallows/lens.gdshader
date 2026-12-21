shader_type canvas_item;
uniform float focus_y = -1.0;

void fragment() {
	if (focus_y >= 0.0) {
		float radius = 5.0 * smoothstep(0.12, 0.63, abs(UV.y - focus_y));
		if (radius > 0.01) {
			vec3 light = COLOR.rgb * COLOR.rgb;
			for (int i = 1; i <= 16; i++) {
				float angle = float(i) * 2.399963;
				vec2 disk = vec2(cos(angle), sin(angle)) * sqrt(float(i) / 16.0);
				vec3 tap = texture(TEXTURE, UV + disk * TEXTURE_PIXEL_SIZE * radius).rgb;
				light += tap * tap;
			}
			COLOR.rgb = sqrt(light / 17.0);
		}
	}
}
