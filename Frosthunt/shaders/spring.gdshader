shader_type spatial;
render_mode cull_disabled;
uniform sampler2D turbulence : repeat_enable,filter_linear_mipmap;
void fragment(){
 vec2 flow=vec2(UV.x,UV.y+TIME*(1.62+1.4*(1.-smoothstep(0.,14.,UV.y))));
 vec2 ripple=texture(turbulence,flow*vec2(.23,.095)).rg-.5;
 vec3 fine=texture(turbulence,flow*vec2(.47,.25)+ripple*.28).rgb;
 float rapids=1.-smoothstep(0.,10.,UV.y);
 float froth=smoothstep(.59,.85,fine.r*.67+ripple.y*.4+.19*rapids);
 vec3 deep=mix(vec3(.016,.087,.084),vec3(.063,.24,.18),fine.b*.71+rapids*.24);
 ALBEDO=mix(deep,vec3(.68,.81,.78),froth);
 NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(ripple.x,0.,ripple.y)*.31);
 ROUGHNESS=.21+.45*froth;
 SPECULAR=.6;
}
