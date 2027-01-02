shader_type spatial;
#include "res://scripts/impact.gdshaderinc"
uniform sampler2D scales: filter_linear_mipmap, repeat_enable;
uniform vec3 tint = vec3(1.);
varying vec2 skin;
varying vec2 wrap;
void vertex() {
	surface_point = VERTEX;
	skin = UV;
	wrap = UV2;
}
void fragment() {
	vec2 cross_uv = wrap.y < 0. ? vec2(wrap.x,skin.y) : vec2(skin.x,wrap.x);
	float pebble = mix(texture(scales, skin * 2.07).r, texture(scales,cross_uv * 2.07).r,abs(wrap.y)) - .52;
	float mottles = texture(scales, (skin + wrap.xx * .46) * .48).r - .52;
	float fine = texture(scales, (skin - wrap.xx * .21) * .12).r - .52;
	vec3 c = COLOR.rgb * tint * .81;
	c *= 1. + (pebble * 1.05 + mottles * .49 + fine * .24) * COLOR.a;
	vec4 mark = impact_color();
	ALBEDO = mix(c,mark.rgb,mark.a);
	ROUGHNESS = mix(.28,.86,COLOR.a);
}
