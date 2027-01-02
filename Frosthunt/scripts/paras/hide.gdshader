shader_type spatial;
#include "res://scripts/impact.gdshaderinc"
uniform sampler2D scales: filter_linear_mipmap, repeat_enable;
uniform sampler2D atlas: source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint = vec3(1.);
varying vec2 skin;
varying vec2 wrap;

void vertex() {
	surface_point = VERTEX;
	skin = UV;
	wrap = UV2;
}

// The coat uses rest-space metres, so paint stays on the skin as limbs bend.
// Atlas bounds correspond to art/blender/fauna/paras.py.
vec3 pigment(vec2 origin, vec2 span, vec2 tile, vec2 size) {
	vec2 pos = clamp((skin - origin) / span, vec2(.005), vec2(.995));
	return texture(atlas, tile + pos * size).rgb;
}

vec3 crest(float fleck) {
	float x = skin.x + 1.92;
	float h = skin.y - 3.34 + x*x*.30;
	float band = x + h*.34 + fleck*.024;
	vec3 red = mix(vec3(.54,.125,.075),vec3(.99,.47,.14),smoothstep(-.10,.12,h));
	red *= .93 + .07*cos(h * 99.);
	red = mix(red,vec3(.95,.81,.54),smoothstep(-.052,-.031,band));
	return mix(red,vec3(.19,.145,.123),smoothstep(.055,.074,band));
}

void fragment() {
	vec2 cross_uv = wrap.y < 0. ? vec2(wrap.x,skin.y) : vec2(skin.x,wrap.x);
	float pebble = mix(texture(scales, skin * 2.07).r, texture(scales,cross_uv * 2.07).r,abs(wrap.y)) - .52;
	float mottles = texture(scales, (skin + wrap.xx * .46) * .48).r - .52;
	vec3 c = COLOR.rgb;
	float part = COLOR.a;
	if (abs(part-.2)<.04) {
		c = pigment(vec2(-3.15,.74),vec2(8.5,2.6),vec2(0.),vec2(1.,.5));
	} else if (abs(part-.3)<.04) {
		c = pigment(vec2(-1.75,-.1),vec2(3.3,2.78),vec2(.5),vec2(.5));
		float hip = skin.x < -.55 ? 1.97 : 2.22;
		vec3 flank = pigment(vec2(-3.15,.74),vec2(8.5,2.6),vec2(0.),vec2(1.,.5));
		c = mix(c, flank, smoothstep(hip-.33,hip+.08,skin.y));
	} else if (abs(part-.4)<.04 || abs(part-.7)<.04) {
		c = pigment(vec2(-3.95,2.29),vec2(1.5,.82),vec2(0.,.5),vec2(.5));
	} else if (abs(part-.5)<.04) {
		c = crest(mottles);
	}
	if (part>.12) {
		c *= tint * .86 * (1. + pebble*1.25 + mottles*.33);
	}
	vec4 mark = impact_color();
	ALBEDO = mix(c,mark.rgb,mark.a);
	ROUGHNESS = part<.12 ? .28 : .86;
}
