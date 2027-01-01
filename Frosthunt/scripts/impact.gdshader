shader_type spatial;
render_mode depth_draw_never;
#include "res://scripts/impact.gdshaderinc"
void vertex() {
	surface_point = VERTEX;
}
void fragment() {
	vec4 stain = impact_color();
	if (stain.a < .01) discard;
	ALBEDO = stain.rgb;
	ROUGHNESS = .67;
	ALPHA = stain.a;
}
