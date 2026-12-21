shader_type canvas_item;
render_mode unshaded;

varying vec4 surface_tint;

void vertex() {
	surface_tint = COLOR;
}

void fragment() {
	vec3 ground = texture(TEXTURE, UV).rgb;
	vec2 tap = TEXTURE_PIXEL_SIZE * 1.5;
	vec3 soft_ground = (
		texture(TEXTURE, UV + vec2(tap.x, 0.0)).rgb +
		texture(TEXTURE, UV - vec2(tap.x, 0.0)).rgb +
		texture(TEXTURE, UV + vec2(0.0, tap.y)).rgb +
		texture(TEXTURE, UV - vec2(0.0, tap.y)).rgb
	) * 0.25;
	vec3 grain = ground - soft_ground;
	float light_distance = length((UV - vec2(0.34, 0.32)) * vec2(0.94, 0.82));
	float light = 1.0 - smoothstep(0.08, 0.70, light_distance);
	vec3 ambient = vec3(0.72, 0.76, 0.80);
	vec3 key_light = vec3(1.18, 1.10, 0.99);
	vec3 lit_ground = (ground + grain * 0.38) * mix(ambient, key_light, light);
	COLOR = vec4(lit_ground * surface_tint.rgb, surface_tint.a);
}