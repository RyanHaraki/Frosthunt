shader_type spatial;
render_mode cull_disabled,depth_draw_never,unshaded;
uniform sampler2D relief : filter_nearest,repeat_disable;
varying vec4 mark;
varying float range_m;
float height_at(vec2 p){
 vec2 uv=p/3.90625+512.;
 ivec2 i=ivec2(floor(uv));
 vec2 f=fract(uv);
 float b=texelFetch(relief,i+ivec2(1,0),0).r;
 float c=texelFetch(relief,i+ivec2(0,1),0).r;
 if(f.x+f.y<1.)return texelFetch(relief,i,0).r*(1.-f.x-f.y)+b*f.x+c*f.y;
 return texelFetch(relief,i+ivec2(1),0).r*(f.x+f.y-1.)+b*(1.-f.y)+c*(1.-f.x);
}
void vertex(){
 vec3 w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 range_m=distance(w,CAMERA_POSITION_WORLD);
 VERTEX.y+=height_at(w.xz)-w.y+.009+min(.016,range_m*.00064);
 mark=INSTANCE_CUSTOM;
}
float toe(vec2 p,vec2 a,vec2 b,float r){
 vec2 axis=b-a;
 float f=clamp(dot(p-a,axis)/dot(axis,axis),0.,1.);
 return length(p-a-f*axis)-r*(1.-.83*pow(f,3.)+.096*cos(f*15.));
}
void fragment(){
 vec2 p=UV-.5;
 float grit=fract(sin(dot(floor(UV*108.),vec2(17.73,4.11)))*2164.2);
 float rough=.004*sin(117.*p.x)+.004*cos(89.*p.y)+.016*(grit-.5);
 float opacity=1.;
 if(mark.x<.5){
  if(mark.y>.5)p.x=-p.x;
  float d=length((p-vec2(.0,.19))*vec2(1.,.79))-.127;
  d=min(d,toe(p,vec2(-.055,.116),vec2(-.275,-.206),.061));
  d=min(d,toe(p,vec2(.0,.13),vec2(.014,-.431),.078));
  d=min(d,toe(p,vec2(.065,.117),vec2(.303,-.248),.073));
  d+=rough;
  float rim=smoothstep(-.019,.008,d);
  ALBEDO=mix(vec3(.058,.036,.019),vec3(.39,.33,.23),rim)*(.73+.4*grit);
  opacity=(1.-smoothstep(-.006,.032,d))*(.39+.22*grit);
 }else{
  float seed=mark.y*17.31;
  float a=atan(p.y,p.x);
  float d=length(p*vec2(1.15,.89))-.194-.022*sin(a*7.+seed)-.012*cos(13.*a);
  for(int i=0;i<11;i++){
   float f=float(i);
   vec2 offset=vec2(sin(f*2.4+seed),cos(f*2.4+seed))*(.23+.175*fract(seed+f*.719));
   d=min(d,length(p-offset)-(.016+.035*fract(f*.41+seed)));
  }
  if(mark.x>1.5){
   for(int i=0;i<15;i++){
    float f=float(i);
    vec2 v=vec2(cos(f*2.4+seed),sin(f*2.4+seed));
    float r=fract(f*.618+seed);
    d=min(d,toe(p,v*.145,v*(.235+.21*r),.013+.027*r));
   }
  }
  d+=rough;
  ALBEDO=mix(vec3(.135,.035,.018),vec3(.38,.038,.024),mark.z)*(.68+.36*grit+.22*smoothstep(-.14,0.,d));
  opacity=(1.-smoothstep(-.005,.008,d))*.81;
 }
 ALPHA=opacity*mark.w*(1.-(mark.x>1.5?smoothstep(24.,43.,range_m):smoothstep(10.,23.,range_m)));
}
