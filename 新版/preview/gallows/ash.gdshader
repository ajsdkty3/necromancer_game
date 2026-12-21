shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D figures : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 region;
uniform vec3 tint : source_color = vec3(1.0);
uniform float fade = 0.0;

void fragment() {
	vec2 uv = (region.xy + UV * region.zw) / vec2(textureSize(figures, 0));
	vec4 paint = texture(figures, uv, -0.35);
	if (paint.a < 0.48) discard;
	if (fade > 0.0 && fract(52.982 * fract(dot(FRAGCOORD.xy, vec2(0.06711, 0.00583)))) < fade) discard;
	ALBEDO = paint.rgb * tint;
}
