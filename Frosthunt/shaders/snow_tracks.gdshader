shader_type spatial;
render_mode depth_draw_never,unshaded;
uniform float now;
uniform vec4 sweep;
uniform float sweep_height;
varying vec2 stamp;
varying float pulse;
void vertex(){
 stamp=INSTANCE_CUSTOM.xy;
 pulse=0.;
 if(sweep.w>0.){
  vec3 center=MODEL_MATRIX[3].xyz;
  float range_m=distance(center,vec3(sweep.x,sweep_height,sweep.y));
  pulse=sweep.w*smoothstep(-.24,0.,sweep.z-range_m);
  VERTEX.xz*=1.+pulse*smoothstep(14.,95.,distance(center,CAMERA_POSITION_WORLD))*2.8;
 }
}
float oval(vec2 p,vec2 radii){return length(p/radii);}
void fragment(){
 vec2 p=UV-.5;
 float d;
 if(stamp.x<.5){
  // Paired long hind feet ahead of staggered front pads.
  d=oval(vec2(abs(p.x)-.135,p.y+.16),vec2(.061,.154));
  d=min(d,oval(vec2(abs(p.x)-.054,p.y-.19-.06*sign(p.x)),vec2(.043,.076)));
 }else if(stamp.x<1.5){
  p.x=abs(p.x);
  d=min(oval(p-vec2(.05,.12),vec2(.145,.125)),oval(p-vec2(.09,-.17),vec2(.071,.105)));
  d=min(d,oval(p-vec2(.237,-.043),vec2(.065,.091)));
 }else{
  d=oval(vec2(abs(p.x)-.109-.073*p.y,p.y),vec2(.095,.28));
 }
 // Break up the edge and light only the lower lip of each depression.
 float grain=fract(sin(dot(floor(UV*83.),vec2(17.73,4.11)))*2164.2);
 d+=.14*(grain-.5);
 float lip=smoothstep(.63,1.08,d)*smoothstep(-.1,.16,dFdy(d)*4.);
 ALBEDO=mix(vec3(.038,.062,.098),vec3(.4,.53,.69),lip);
 ALBEDO=mix(ALBEDO,mix(vec3(1.,.52,.04),vec3(1.,.94,.48),lip),pulse);
 ALPHA=(1.-smoothstep(.87,1.2,d))*mix(.32+.14*grain,1.,pulse)*(1.-smoothstep(22.,35.,now-stamp.y));
}
