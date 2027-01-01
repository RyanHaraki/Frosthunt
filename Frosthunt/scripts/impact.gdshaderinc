// Positions are in the animated mesh's frame. Negative radii denote burns.
uniform int mark_count = 0;
uniform vec4 marks[12];
uniform vec3 axes[12];
uniform vec3 tangents[12];
varying vec3 surface_point;

vec4 impact_color() {
	vec4 result = vec4(0.);
	for (int i=0; i<mark_count; i++) {
		vec3 p = surface_point - marks[i].xyz;
		float radius = abs(marks[i].w);
		float depth = dot(p, axes[i]);
		if (abs(depth) > max(radius,.105)) continue;
		vec3 plane = p - axes[i]*depth;
		float d = length(plane) / radius;
		if (d > 1.16) continue;
		// Texture in a tangent frame so the speckles turn with the limb.
		vec3 n = axes[i];
		vec3 u = tangents[i];
		vec2 q = vec2(dot(plane,u),dot(plane,cross(n,u))) / radius;
		float stain = sin(15.*q.x+sin(9.*q.y))*cos(18.*q.y+sin(6.*q.x));
		float fleck = fract(sin(dot(floor(q*42.),vec2(27.1,83.3)))*4375.52);
		float rim = d + .12*stain + .14*fleck;
		vec4 layer;
		if (marks[i].w < 0.) {
			rim += .20*abs(depth)/radius;
			float ember = smoothstep(.46,.71,rim)*(1.-smoothstep(.69,.91,rim));
			vec3 ash = vec3(.053,.023,.011)*(.25+fleck+.4*stain);
			layer = vec4(mix(ash,vec3(.94,.095,.006),ember*fleck),.91*(1.-smoothstep(.72,1.,rim)));
		} else {
			float hole = 1.-smoothstep(.13,.22,d+.036*stain);
			float torn = smoothstep(.13,.19,d)*(1.-smoothstep(.19,.29,d+.06*stain));
			vec3 blood = vec3(.31,.007,.004)*(.44+.55*fleck+.19*stain);
			blood += vec3(.17,.048,.019)*torn;
			float alpha = max(.89*(1.-smoothstep(.37,.91,rim)),step(.94,fleck)*(1.-smoothstep(.86,1.16,d)));
			layer = vec4(mix(blood,vec3(.005,.001,.001),hole),max(alpha,hole));
		}
		if (layer.a > result.a) result = layer;
	}
	return result;
}
