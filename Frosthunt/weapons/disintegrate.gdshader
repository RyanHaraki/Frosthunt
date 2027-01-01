shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float progress = 0.0;
uniform float height = 1.0;
uniform float grain = 0.035;
varying vec3 local_point;

void vertex() {
	local_point = VERTEX;
}

float cell(vec3 p) {
	vec3 q = fract(floor(p) * vec3(.1031, .1030, .0973));
	q += dot(q, q.yxz + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec3 p = local_point / grain;
	// Burn from the ground up, letting small pockets break away ahead of the edge.
	float t = local_point.y / height + .5;
	float edge = .56*t + .26*cell(p*.38) + .18*cell(p) - progress*1.06;
	if (edge < 0.) { discard; }
	float heat = max(1. - smoothstep(.0, .16, edge), 1. - smoothstep(.0, .32, progress));
	vec3 base = mix(vec3(.003,.06,.035),vec3(.015,.53,.12),cell(p));
	ALBEDO = mix(base,vec3(.72,1.,.42),heat);
}
