shader_type spatial;
render_mode unshaded;

uniform sampler2D display : source_color;
uniform float power = 0.0;

void fragment() {
	vec3 image = texture(display, UV).rgb;
	vec3 glass = vec3(.092,.086,.077) * (1.2 - UV.y * .45);
	vec3 amber = vec3(1.,.71,.21);
	// Expand one horizontal line into stepped rows of LCD cells.
	vec2 cell = floor(UV * vec2(32.,18.));
	float radius = abs(cell.y-8.5)/9. + .11*abs(cell.x-15.5)/15.5;
	float t = power*1.28 - radius;
	float line = (1.-smoothstep(.009,.032,abs(UV.y-.5))) * smoothstep(0.,.09,power);
	float lit = max(line,smoothstep(-.04,.04,t));
	ALBEDO = mix(glass,mix(amber,image,smoothstep(.02,.14,t)),lit);
}
