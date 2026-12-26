shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never;
void fragment(){
 vec2 d=UV-.5;
 float r=length(d);
 float a=atan(d.y,d.x);
 float lobe=pow(abs(cos(a*3.+.18*sin(a*7.))),8.);
 float flame=1.-smoothstep(.018,.16+.31*lobe,r);
 ALBEDO=mix(vec3(1.,.28,.02),vec3(1.,.94,.68),1.-smoothstep(.0,.113,r));
 ALPHA=flame*.94+.26*(1.-smoothstep(.01,.45,r));
}
