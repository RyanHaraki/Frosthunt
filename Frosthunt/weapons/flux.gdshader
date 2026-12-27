shader_type spatial;
render_mode unshaded,blend_add,cull_disabled,depth_draw_never;
uniform float fill;
uniform float burst;
uniform float surge;
void vertex(){
 // Face the camera but retain the model's scale and socket position.
 MODELVIEW_MATRIX=mat4(vec4(length(MODEL_MATRIX[0].xyz),0.,0.,0.),
                       vec4(0.,length(MODEL_MATRIX[1].xyz),0.,0.),
                       vec4(0.,0.,1.,0.),MODELVIEW_MATRIX[3]);
}
void fragment(){
 vec2 p=UV*2.-1.;
 float r=length(p);
 float a=atan(p.y,p.x+.00001);
 float pulse=.92+.08*sin(TIME*(11.+fill*14.));
 float hot=burst*(.62+.38*surge);
 float size=.008+.089*fill*pulse+.31*hot;
 float core=1.-smoothstep(size*.47,size*1.33,r);
 float haze=exp(-r*4./(.15+fill+.9*hot));
 float spiral=sin(3.*a+TIME*11.+r*25.)*.018+sin(7.*a-TIME*15.)*.008;
 float ring=1.-smoothstep(.001,.014,abs(r-.15*fill-spiral));
 float ripple=1.-smoothstep(.002,.02,abs(r-(1.-burst)*(.49+.39*surge)-.08));
 float spark=pow(abs(cos(5.*a+spiral*6.)),17.)*max(0.,1.-r);
 float arc=abs(p.x+sin(31.*p.y+TIME*23.)*.018+sin(81.*p.y-TIME*42.)*.012);
 float bridge=(1.-smoothstep(.002,.023,arc))*(1.-smoothstep(.09,.16,abs(p.y)));
 float light=core+.55*haze+fill*(.31*ring+.8*bridge)+hot*(1.7*spark+.52*ripple);
 ALBEDO=mix(vec3(.035,1.,.57),vec3(.94,1.,1.),clamp(core+spark*hot+.2*fill,0.,1.));
 ALPHA=clamp(light,0.,1.)*(1.-smoothstep(.83,1.,r));
}
