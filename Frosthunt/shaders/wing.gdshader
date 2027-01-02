shader_type spatial;
render_mode unshaded, cull_disabled;
void fragment(){
	vec2 seam=vec2(UV.x,UV.y-UV.x*.89);
	vec2 panel=fract(seam*vec2(.25,.19));
	float edge=min(panel.x,panel.y);
	float joint=smoothstep(.0,.025,edge);
	float tile=fract(dot(floor(seam*vec2(.25,.19)),vec2(.173,.341)));
	float hatch=step(UV.x,1.45)*step(abs(UV.y),3.8);
	ALBEDO=COLOR.rgb*(.82+.36*tile)*(.6+.4*joint)*(1.-.46*hatch);
}
