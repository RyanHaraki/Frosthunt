shader_type spatial;
render_mode unshaded;

uniform sampler2D display : source_color;
uniform float power = 0.0;
uniform bool pixels = false;
uniform float dim = 1.0;

float noise(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(.1031, .1030, .0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec3 image = texture(display, UV).rgb * dim;
	vec3 glass = vec3(.092,.086,.077) * (1.2 - UV.y * .45);
	vec2 grid = UV * vec2(32.,18.);
	vec2 cell = floor(grid);
	vec3 amber = vec3(1.,.71,.21);
	if (pixels) {
		float t = power * 1.13 - noise(cell);
		float lit = smoothstep(0.,.045,t);
		vec2 edge = abs(fract(grid)-.5);
		float seam = smoothstep(.39,.50,max(edge.x,edge.y));
		vec3 tile = mix(amber,image,smoothstep(.045,.13,t));
		tile *= 1. - .32*seam*(1.-smoothstep(.7,1.,power));
		ALBEDO = mix(glass,tile,lit);
	} else {
		// Expand one horizontal line into stepped rows of LCD cells.
		float radius = abs(cell.y-8.5)/9. + .11*abs(cell.x-15.5)/15.5;
		float t = power*1.28 - radius;
		float line = (1.-smoothstep(.009,.032,abs(UV.y-.5))) * smoothstep(0.,.09,power);
		float lit = max(line,smoothstep(-.04,.04,t));
		ALBEDO = mix(glass,mix(amber,image,smoothstep(.02,.14,t)),lit);
	}
}
