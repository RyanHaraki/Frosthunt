shader_type spatial;
render_mode cull_disabled,depth_draw_never,unshaded;
uniform float cell_size=3.90625;
uniform sampler2D relief : filter_nearest,repeat_disable;
uniform vec4 sweep;
uniform float sweep_height;
varying float pulse;
varying vec4 mark;
varying float range_m;
float height_at(vec2 p){
 vec2 uv=clamp(p/cell_size+512.,vec2(0.),vec2(1023.999));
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
 pulse=0.;
 if(mark.x<-.5 && sweep.w>0.){
  pulse=sweep.w*smoothstep(-.24,0.,sweep.z-distance(MODEL_MATRIX[3].xyz,vec3(sweep.x,sweep_height,sweep.y)));
  VERTEX.xz*=1.+pulse*smoothstep(14.,95.,range_m)*2.8;
 }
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
  int bits=int(round(mark.y*63.));
  if((bits&1)==1)p.x=-p.x;
  int soil=bits>>4;
  float depth=soil==1?1.25:(soil==2?.52:(soil==3?1.08:.91));
  depth*=mix(.88,1.1,smoothstep(.39,.475,length(MODEL_MATRIX[0].xyz)));
  rough*=1.+1.8*(1.-mark.z)+(soil==2?1.7:0.);
  float d=length((p-vec2(.0,.19))*vec2(1.,.79))-.127;
  d=min(d,toe(p,vec2(-.055,.116),vec2(-.275,-.206),.061));
  d=min(d,toe(p,vec2(.0,.13),vec2(.014,-.431),.078));
  d=min(d,toe(p,vec2(.065,.117),vec2(.303,-.248),.073));
  d+=rough;
  float rim=smoothstep(-.019,.008,d);
  ALBEDO=mix(vec3(.058,.036,.019),vec3(.39,.33,.23),rim)*(.73+.4*grit);
  if(soil==3)ALBEDO=mix(vec3(.14,.19,.22),vec3(.86,.9,.87),rim);
  if((bits&8)!=0 && d<-.01 && grit>.28)ALBEDO=mix(ALBEDO,vec3(.24,.016,.009),.7*mark.z);
  opacity=(1.-smoothstep(-.006,.032,d))*(.39+.22*grit)*depth*(.52+.48*mark.z);
  if(soil==2)opacity*=smoothstep(.15,.55,grit);
  if(pulse>0.){
   ALBEDO=mix(ALBEDO,mix(vec3(1.,.52,.04),vec3(1.,.94,.48),rim),pulse);
   opacity=mix(opacity,1.-smoothstep(.01,.056,d),pulse);
  }
 }else if(mark.x>2.5){
  // Torn leaflets and a broken stem scattered in the direction of travel.
  float d=toe(p,vec2(-.16,.21),vec2(.03,-.08),.015);
  d=min(d,toe(p,vec2(.06,-.11),vec2(.22,-.24),.014));
  ALBEDO=vec3(.22,.14,.047);
  for(int j=0;j<6;j++){
   float k=float(j)+mark.y*8.+MODEL_MATRIX[3].x*.8;
   vec2 c=vec2(.31*sin(k*4.),.33*cos(k*3.2));
   vec2 v=vec2(cos(k),sin(k));
   float leaf=length(vec2(dot(p-c,v)*.34,dot(p-c,vec2(-v.y,v.x))))-.029;
   if(leaf<d){d=leaf;ALBEDO=mix(vec3(.053,.085,.014),vec3(.26,.31,.069),.5+.5*sin(k));}
  }
  opacity=(1.-smoothstep(-.003,.005,d+rough*.32))*.83*mark.y;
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
 ALPHA=opacity*mark.w*mix((1.-(mark.x>1.5?smoothstep(24.,43.,range_m):smoothstep(10.,23.,range_m))),1.,pulse);
}
