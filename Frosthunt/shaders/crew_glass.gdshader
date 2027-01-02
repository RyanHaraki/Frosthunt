shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform float clock;
uniform sampler2D orders:repeat_disable,filter_linear;
void fragment(){
 vec3 n=normalize(NORMAL);
 vec3 r=reflect(-VIEW,n);
 float edge=pow(1.-abs(dot(n,VIEW)),2.);
 float rail=exp(-58.*abs(abs(r.x+.09*r.y)-.81));
 float light=rail*smoothstep(-.34,.12,r.y);
 float dial=smoothstep(.97,.99,cos(r.x*67.))*smoothstep(.93,.99,sin(r.y*50.))*step(r.y,-.12);
 float message=0.;
 vec2 panel=(UV-vec2(.5,.205))*vec2(1.83,2.7)+.5;
 if(MODEL_MATRIX[3].x<0.){
  message=smoothstep(.02,.12,clock)*(1.-smoothstep(1.86,2.24,clock));
 }
 float stroke=texture(orders,panel).r*message;
 float shade=(1.-smoothstep(.41,.53,max(abs(panel.x-.5),abs(panel.y-.5))))*message;
 ALBEDO=vec3(.02,.043,.06)+vec3(.49,.81,.97)*(edge+.86*light)+vec3(.1,.7,.59)*dial+vec3(1.32,.57,.14)*stroke;
 ALPHA=clamp(.105+.54*edge+light+dial*.41+stroke+.65*shade,0.,1.);
}
