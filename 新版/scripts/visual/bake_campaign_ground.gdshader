shader_type canvas_item;
uniform sampler2D dirt : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 extent = vec2(7.0,5.0);
uniform vec3 contacts[8];
const bool OUTPUT_IS_SRGB = true;
#include "res://preview/gallows/carved_soil.gdshaderinc"
void fragment() {
 vec2 p=(UV-0.5)*64.0;
 float margin=max(abs(p.x)-extent.x,abs(p.y)-extent.y);
 vec3 linear=carved_soil(p,margin,1.0-smoothstep(0.012,0.024,margin));
 COLOR=vec4(linear,1.0);
}
