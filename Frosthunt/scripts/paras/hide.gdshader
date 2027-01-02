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

vec3 head(bool jaw, float grain) {
	vec3 c = pigment(vec2(-3.95,2.29),vec2(1.5,.82),vec2(0.,.5),vec2(.5));
	if (jaw) {
		// The keratin edge reaches farther back on the lower jaw.
		float edge = smoothstep(-3.56,-3.43,skin.x+.022*grain);
		float striae = sin(skin.x*390.+skin.y*149.+grain);
		vec3 bill = vec3(.24,.20,.16) * (1.+.077*striae+.46*grain);
		c = mix(bill,c,edge);
	}
	return c;
}

// Keep the iris and glint on one smooth eyeball as the lid closes.
vec3 eye() {
	vec2 p = (skin - vec2(-3.014,2.795)) / .043;
	float r = length(p);
	float angle = atan(p.y,p.x+.0001);
	float fibers = .11*cos(angle*43.+r*3.)+.12*sin(angle*28.-r*4.);
	vec3 iris = mix(vec3(.65,.29,.067),vec3(.98,.72,.32),(1.-smoothstep(.5,1.,r)));
	iris *= .76 + fibers*.69 - .19*p.y;
	vec3 rim = mix(vec3(.14,.10,.072),vec3(.062,.036,.024),smoothstep(.85,1.22,r));
	vec3 c = mix(iris,rim,smoothstep(.88,1.06,r));
	c = mix(vec3(.06,.035,.024),c,smoothstep(.52,.61,r));
	vec2 offset = p - vec2(-.41,.37);
	return c + vec3(1.,.96,.88) * exp(-dot(offset,offset)*64.);
}

vec3 flank() {
	return pigment(vec2(-3.15,.74),vec2(8.5,2.6),vec2(0.),vec2(1.,.5));
}

float scales_at(float density) {
	vec2 cross_uv = wrap.y < 0. ? vec2(wrap.x,skin.y) : vec2(skin.x,wrap.x);
	return mix(texture(scales,skin*density).r,texture(scales,cross_uv*density).r,abs(wrap.y))-.52;
}

void fragment() {
	float mottles = texture(scales, (skin + wrap.xx * .46) * .48).r - .52;
	vec3 c = COLOR.rgb;
	float part = COLOR.a;
	// Region codes come from shape.gd. The welded crest fades into the brow.
	if (abs(part-.2)<.04) {
		c = flank();
		if (skin.x < -2.45) {
			c = mix(head(false,mottles),c,smoothstep(-2.74,-2.47,skin.x));
		}
		float brow = smoothstep(2.896,3.022,skin.y) * smoothstep(-3.32,-3.06,skin.x);
		float crown = brow * (1.-smoothstep(-2.7,-2.25,skin.x));
		crown = mix(crown,1.-COLOR.r,smoothstep(-2.69,-2.48,skin.x));
		c = mix(c,crest(mottles),crown);
	} else if (abs(part-.3)<.04) {
		c = pigment(vec2(-1.75,-.1),vec2(3.3,2.78),vec2(.5),vec2(.5));
		float hip = skin.x < -.55 ? 1.97 : 2.22;
		c = mix(c,flank(),smoothstep(hip-.33,hip+.08,skin.y));
	} else if (abs(part-.7)<.04) {
		c = head(true,mottles);
	}
	if (part<.12) {
		c = eye();
	} else {
		float detail = scales_at(2.07)*1.25 + mottles*.33;
		if (skin.x < -1.45) {
			float fine = scales_at(4.86);
			float strength = mix(.28,.85,smoothstep(-3.64,-3.39,skin.x));
			strength *= .59 + .41*smoothstep(2.51,2.65,skin.y);
			float face = max(1.-smoothstep(-2.75,-2.25,skin.x),smoothstep(2.83,3.07,skin.y));
			detail = mix(detail,fine*strength+mottles*.19,face);
			if (abs(part-.95)<.02) {
				detail = mottles*.15;
			}
		}
		c *= tint * .86 * (1. + detail);
	}
	vec4 mark = impact_color();
	ALBEDO = mix(c,mark.rgb,mark.a);
	ROUGHNESS = part<.12 ? .28 : .86;
}
