shader_type spatial;
render_mode unshaded, depth_draw_never;

uniform vec3 contact;
uniform float radius;
uniform bool xray;
varying vec3 point;

void vertex() {
	point = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 p = (point - contact) / radius;
	float d = length(p);
	if (d >= 1.0) discard;
	// Keep the scorch pattern fixed to the specimen while the camera orbits.
	float grain = dot(sin(p * 42.0 + sin(p.zxy * 17.0)), cos(p.yzx * 31.0)) / 3.0;
	float mottling = dot(sin(p * 12.0 + sin(p.yzx * 8.0)), cos(p.zxy * 9.0)) / 3.0;
	float flecks = dot(sin(p * 173.0),cos(p.zxy * 137.0)) / 3.0;
	float rim = d + grain * .12 + mottling * .23 + flecks * .09;
	float heat = 1.0 - smoothstep(0.0, 1.0, d);
	vec3 edge = vec3(.45,.025,.003);
	vec3 coal = vec3(.11,.055,.032) * (.7 + grain + .6 * flecks);
	vec3 glow = mix(edge, vec3(1.,.32,.024), smoothstep(.0,.52,heat));
	glow = mix(glow, vec3(1.,.94,.43), smoothstep(.48,1.,heat));
	float ember = smoothstep(.48,.73,rim) + smoothstep(.38,.75,grain + flecks*.55);
	ALBEDO = xray ? glow : mix(coal,vec3(.96,.19,.022),ember * (1.0 - smoothstep(.67,.92,rim)));
	ALPHA = xray ? .48 * (1.0 - smoothstep(.76,1.,d)) :
		.87 * (1.0 - smoothstep(.67,.99,rim)) * (1.0 - smoothstep(.90,1.,d));
}
