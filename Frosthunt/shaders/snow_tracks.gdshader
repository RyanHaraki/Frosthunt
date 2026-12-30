shader_type spatial;
render_mode depth_draw_never,unshaded;
uniform float now;
varying vec2 stamp;
void vertex(){stamp=INSTANCE_CUSTOM.xy;}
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
 ALPHA=(1.-smoothstep(.87,1.2,d))*(.32+.14*grain)*(1.-smoothstep(22.,35.,now-stamp.y));
}
