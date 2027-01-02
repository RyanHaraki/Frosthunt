shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform float flight;
void vertex(){
	VERTEX.x+=UV.y*(sin(VERTEX.z*.23-flight*16.)*.23+VERTEX.x*1.9);
	VERTEX.y+=UV.y*(cos(VERTEX.z*.14-flight*10.)*.36-.9);
}
void fragment(){
	float x=abs(UV.x-.5)*2.;
	float fade=smoothstep(0.,.032,UV.y)*pow(1.-UV.y,1.8);
	ALBEDO=vec3(.79,.88,.97);
	ALPHA=fade*(.26*exp(-x*x*6.)+.23*exp(-x*x*95.));
}
