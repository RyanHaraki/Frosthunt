shader_type spatial;
render_mode cull_disabled,depth_draw_never,unshaded;
#include "res://shaders/terrain_height.gdshaderinc"
uniform vec4 sweep;
uniform bool is_frozen;
uniform float sweep_height;
varying float pulse;
varying vec4 mark;
varying float range_m;
void vertex(){
 vec3 w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 range_m=distance(w,CAMERA_POSITION_WORLD);
 VERTEX.y+=height_at(w.xz)-w.y+.009+min(.016,range_m*.00064);
 mark=INSTANCE_CUSTOM;
 pulse=0.;
 if(mark.x<-.5 && sweep.w>0.){
  float dist=distance(MODEL_MATRIX[3].xyz,vec3(sweep.x,sweep_height,sweep.y));
  pulse=sweep.w*smoothstep(-.24,0.,sweep.z-dist);
  VERTEX.xz*=1.+pulse*smoothstep(14.,95.,range_m)*2.8;
 }
}
float toe(vec2 p,vec2 a,vec2 b,float r){
 vec2 axis=b-a;
 float f=clamp(dot(p-a,axis)/dot(axis,axis),0.,1.);
 return length(p-a-f*axis)-r*(1.-.83*pow(f,3.)+.096*cos(f*15.));
}
// Soft junctions keep the heel lobes and toe bases in a single imprint.
float join_pad(float a,float b,float radius){
 float overlap=max(radius-abs(a-b),0.);
 return min(a,b)-.25*overlap*overlap/radius;
}
float hoof(vec2 p,vec2 size){
 // A rounded, nearly square distal edge rather than a pointed claw.
 vec2 q=abs(p/size);
 return (pow(dot(q*q,q),1./3.)-1.)*size.x;
}
float hindprint(vec2 p,out float edge){
 float heel=length((vec2(abs(p.x),p.y)-vec2(.136,.177))*vec2(1.,.95))-.194;
 float palm=length((p-vec2(0.,.05))*vec2(.78,1.))-.225;
 float sole=join_pad(heel,palm,.068);
 vec2 lateral=vec2(abs(p.x)-.239,p.y+.13);
 lateral=vec2(dot(lateral,vec2(.78,.626)),dot(lateral,vec2(-.626,.78)));
 float outside=hoof(lateral,vec2(.119,.172));
 float middle=hoof(p-vec2(.005,-.227),vec2(.134,.166));
 float digits=min(middle,outside);
 // Narrow pressure arcs terminate before the digits meet the palm.
 float distal=outside<middle ? -lateral.y : -.227-p.y;
 edge=smoothstep(.057,.135,distal)*(1.-smoothstep(.004,.022,abs(digits+.04)));
 return join_pad(sole,digits,.04);
}
float foreprint(vec2 p){
 // Small, transversely oval manus with a shallow hollow on its rear edge.
 p.y+=.087-1.38*p.x*p.x;
 return length(p*vec2(.58,1.))-.226;
}
void fragment(){
 vec2 p=UV-.5;
 float grit=fract(sin(dot(floor(UV*108.),vec2(17.73,4.11)))*2164.2);
 float rough=.004*sin(117.*p.x)+.004*cos(89.*p.y)+.016*(grit-.5);
 float opacity=1.;
 if(mark.x<.5){
  int bits=int(round(mark.y*255.));
  if((bits&1)==1)p.x=-p.x;
  int soil=(bits>>4)&3;
  float wear=is_frozen?1.8:.85;
  float stone=soil==2?(is_frozen?1.7:.5):0.;
  rough*=1.+wear*(1.-mark.z)+stone;
  float d;
  float edge=0.;
  if((bits&64)!=0){
   if((bits&128)!=0)d=foreprint(p);
   else d=hindprint(p,edge);
  }else if((bits&128)!=0){
   // The animal bears weight on folded fingers. The claw hooks stay clear.
   d=length((p-vec2(.0,.074))*vec2(.76,1.))-.20;
   for(int i=-1;i<=1;i++){
    float j=float(i);
    vec2 knuckle=p-vec2(.19*j,-.105+.055*j*j+.035*j);
    d=join_pad(d,length(knuckle*vec2(1.,.83))-.114,.038);
   }
  }else if(length(MODEL_MATRIX[0].xyz)>.7){
   // Broad toes and a long pad on the large theropod track.
   d=length((p-vec2(.0,.18))*vec2(.94,.86))-.178;
   d=join_pad(d,toe(p,vec2(-.088,.125),vec2(-.32,-.22),.092),.058);
   d=join_pad(d,toe(p,vec2(.0,.118),vec2(.015,-.426),.108),.058);
   d=join_pad(d,toe(p,vec2(.09,.12),vec2(.344,-.26),.103),.058);
  }else{
   d=length((p-vec2(.0,.19))*vec2(1.,.79))-.127;
   d=min(d,toe(p,vec2(-.055,.116),vec2(-.275,-.206),.061));
   d=min(d,toe(p,vec2(.0,.13),vec2(.014,-.431),.078));
   d=min(d,toe(p,vec2(.065,.117),vec2(.303,-.248),.073));
  }
  d+=rough;
  float rim=smoothstep(-.019,.008,d);
  if(is_frozen){
   float depth=soil==1?1.25:(soil==2?.52:(soil==3?1.08:.91));
   depth*=mix(.88,1.1,smoothstep(.39,.475,length(MODEL_MATRIX[0].xyz)));
   ALBEDO=mix(vec3(.058,.036,.019),vec3(.39,.33,.23),rim)*(.73+.4*grit);
   if(soil==3)ALBEDO=mix(vec3(.14,.19,.22),vec3(.86,.9,.87),rim);
   opacity=(1.-smoothstep(-.006,.032,d))*(.39+.22*grit)*depth*(.52+.48*mark.z);
   if(soil==2)opacity*=smoothstep(.15,.55,grit);
  }else{
   // A compressed dark centre with a narrow edge of displaced earth.
   float bank=smoothstep(-.025,.015,d);
   vec3 earth=soil==2?vec3(.57,.46,.34):vec3(.54,.365,.19);
   ALBEDO=mix(vec3(.04,.021,.01),earth,bank)*(.75+.4*grit);
   float depth=soil==2?.89:(soil==1?1.12:1.);
   opacity=(1.-smoothstep(.010,.045,d))*(.76+.18*grit)*depth*(.77+.23*mark.z);
   if(soil==2)opacity*=.76+.24*smoothstep(.10,.46,grit);
   opacity=min(1.,opacity);
  }
  if((bits&64)!=0){
   // Leave the ground grain visible under broad pads. The compressed
   // wall shades the inside edge and catches light on its opposite lip.
   float wall=smoothstep(-.08,-.018,d)*(1.-smoothstep(-.018,.004,d));
   ALBEDO+=vec3(.155,.097,.045)*(.54+grit*.38+edge*.95);
   ALBEDO*=1.+wall*clamp(p.y*1.9-p.x,-.8,.8);
   opacity*=.80+wall*.18;
  }
  if((bits&8)!=0 && d<-.01 && grit>.28)ALBEDO=mix(ALBEDO,vec3(.24,.016,.009),.7*mark.z);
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
 float fade=mark.x>1.5?smoothstep(24.,43.,range_m):smoothstep(10.,23.,range_m);
 if(!is_frozen && mark.x<.5)fade=smoothstep(16.,34.,range_m);
 ALPHA=opacity*mark.w*mix(1.-fade,1.,pulse);
}
