shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D field:repeat_enable, filter_linear_mipmap;
uniform vec2 offset;
uniform float age;
uniform bool dust;
void vertex(){
	vec3 center=(MODELVIEW_MATRIX*vec4(0.,0.,0.,1.)).xyz;
	POSITION=PROJECTION_MATRIX*vec4(center+VERTEX*length(MODEL_MATRIX[0].xyz),1.);
}
void fragment(){
	vec2 p=UV-.5;
	vec2 uv=offset+p*.34+vec2(0.,age*.035);
	float n=texture(field,uv).r*.65+texture(field,uv*3.7).g*.35;
	float d=length(p)*2.+.65*(n-.5);
	float heat=1.5-.47*age+(n-.45)*2.2-d*.44+.27*sin(offset.y*47.);
	vec3 smoke=mix(vec3(.09,.065,.06),vec3(.56,.49,.41),n+.25-p.y);
	vec3 fire=mix(vec3(1.,.21,.015),vec3(1.,.96,.64),smoothstep(.34,1.07,heat));
	ALBEDO=dust?smoke:mix(smoke,fire,smoothstep(-.14,.38,heat));
	ALPHA=(1.-smoothstep(.52,.99,d))*(1.-smoothstep(dust?1.5:4.,dust?4.:9.,age));
}
