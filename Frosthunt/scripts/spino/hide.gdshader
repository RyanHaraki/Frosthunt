shader_type spatial;
#include "res://scripts/impact.gdshaderinc"
uniform sampler2D scales : filter_linear_mipmap,repeat_enable;
uniform sampler2D field : filter_linear_mipmap,repeat_enable;
uniform vec3 tint=vec3(1.);
varying vec2 skin;
varying vec2 wrap;
void vertex(){
 surface_point=VERTEX;
 skin=UV;
 wrap=UV2;
}

vec3 eye(){
 vec2 p=(skin-vec2(-3.706,2.891))/.05;
 float radius=length(p);
 float rays=sin(atan(p.y,p.x+.0001)*37.+radius*1.7);
 vec3 iris=mix(vec3(.95,.81,.39),vec3(.38,.23,.061),radius)*(.96+.14*rays);
 float pupil=length(p*vec2(1.86,.83));
 vec3 c=mix(vec3(.012,.007,.004),iris,smoothstep(.52,.6,pupil));
 c=mix(c,vec3(.009,.014,.011),smoothstep(.83,1.1,radius));
 vec2 dotpos=p-vec2(-.36,.37);
 return c+vec3(.95,.96,.91)*exp(-dot(dotpos,dotpos)*63.);
}

void fragment(){
 float part=round(COLOR.a*10.);
 float z=skin.x;
 float y=skin.y;
 vec2 across=wrap.y<0.?vec2(wrap.x,y):vec2(z,wrap.x);
 float density=mix(1.68,3.7,1.-smoothstep(-3.44,-2.75,z));
 float detail=mix(texture(scales,skin*density).r,texture(scales,across*density).r,abs(wrap.y))-.5;
 float noise=texture(field,skin*.22+wrap.x*.024).r-.5;
 float grain=texture(field,skin*1.83).r-.5;
 float v=COLOR.r;
 bool limb=part>.5 && part<2.5;
 if(limb)v=clamp(.5+.46*(y-2.3),0.,1.);
 float edge=y+.13*noise+.054*grain;
 float band=z+.23*sin(y*2.3+z*.64)+.19*noise+.064*grain;
 float bar=sin(band*8.3+sin(z*2.1)+.23*sin(y*6.4));
 vec3 olive=vec3(.104,.135,.113);
 vec3 light=vec3(.316,.313,.219);
 vec3 dark=vec3(.024,.038,.037);
 vec3 c=mix(olive,light,.14+.38*noise+.09*grain);
 if(part<.5 || limb){
  float pale=1.-smoothstep(.12,.46,v+.17*noise+.054*grain);
  c=mix(c,light,pale);
  c=mix(c,dark,smoothstep(.44,1.,v)*.87);
  float stripe=smoothstep(.04,.36,bar)*smoothstep(.21,.64,v+noise*.25+.095*sin(z*5.));
  c=mix(c,dark,stripe*.78);
  float spot=texture(field,skin*.93).g+.18*noise;
  // Mossy fragments interrupt the flank, without a bright spotted outline.
  float moss=smoothstep(.58,.82,spot+.21*grain);
  c=mix(c,light,.32*moss);
  c*=.96+.48*grain+.45*noise;
  // Darken the web and let lichen-coloured patches cross the ribs.
  float high=COLOR.g;
  float ray=z-high*(.23+z*.065);
  float comb=cos(24.*ray+sin(ray*3.)*.37);
  float bands=sin(6.31*ray+.7*cos(3.2*ray)+.79*noise+.31*grain);
  vec3 sail=mix(vec3(.043,.067,.062),vec3(.188,.2,.128),smoothstep(.09,.76,high+noise*.28));
  sail=mix(sail,dark,smoothstep(.37,.67,bands+(.4-high)*.66)*.89);
  sail=mix(sail,light,.31*moss);
  sail*=.98+grain*.42+noise*.47;
  sail=mix(sail,dark,.48*smoothstep(.86,1.,high+grain*.16));
  c=mix(c,sail*(1.+.176*comb),smoothstep(.026,.19,high+noise*.08));
  if(z< -3.){
   float mask=1.-smoothstep(-3.44,-3.08,z);
   vec3 face=mix(light,olive,smoothstep(2.48,2.81,edge));
   float stripe_y=abs(y-2.88-.097*(z+3.69)-noise*.054);
   face=mix(face,dark,(1.-smoothstep(.055,.121,stripe_y))*smoothstep(-4.66,-4.2,z));
   face=mix(face,vec3(.151,.174,.118),smoothstep(2.96,3.23,edge));
   face=mix(face,dark,.53*smoothstep(.63,.81,spot));
   vec2 orbit=(skin-vec2(-3.706,2.891))/vec2(.138,.106);
   float socket=length(orbit);
   face=mix(face,vec3(.145,.148,.087),.74*(1.-smoothstep(.05,.24,abs(socket-.855))));
   face=mix(face,vec3(.009,.013,.01),.94*(1.-smoothstep(.37,.93,socket)));
   float cheek=abs(y-2.738-.045*sin(15.*z)+.03*grain);
   face=mix(face,light,.35*(1.-smoothstep(.02,.076,cheek)));
   // Dark labial pits and broken bands follow the upper jaw.
   float lip=abs(y-2.646+.026*cos(10.*z)+.021*grain);
   face*=1.-.6*(1.-smoothstep(.008,.027,lip))*smoothstep(.18,.9,cos(z*53.));
   face*=.93+.49*grain+.65*noise;
   // Old scars on one cheek catch a thin strip of light.
   if(wrap.x>0.){
    vec2 rake=vec2(z+.38*(y-2.86)+.012*grain+3.52,y-2.86);
    float scar=min(abs(rake.x),abs(rake.x-.076));
    float fade=1.-smoothstep(.09,.27,abs(rake.y)+.24*abs(rake.x)+.024*grain);
    face=mix(face,vec3(.385,.31,.235),fade*(1.-smoothstep(.004,.016,scar))*.6);
    face*=1.-.61*fade*(1.-smoothstep(.0,.005,scar));
   }
   c=mix(c,face,mask);
  }
  if(limb){
   vec3 scales_leg=mix(olive,dark,.71*smoothstep(.04,.76,cos(edge*13.+z*2.)));
   scales_leg=mix(scales_leg,light,.34*smoothstep(.56,.83,spot));
   scales_leg=mix(scales_leg,vec3(.061,.067,.048),1.-smoothstep(.19,1.2,y));
   c=mix(scales_leg,c,smoothstep(1.39,2.11,edge));
  }
 }else if(part<3.5){
  c=mix(light,olive,smoothstep(.12,.88,v+grain*.26))*(.92+.48*noise+.41*grain);
 }else if(part<4.5){
  c=vec3(.21,.047,.034);
 }else if(part<5.5){
  c=mix(vec3(.742,.69,.493),vec3(.394,.29,.197),smoothstep(2.397,2.597,y))*(1.+.14*grain);
 }else if(part<6.5){
  c=eye();
 }else if(part<7.5){
  c=vec3(.032,.016,.012);
 }else if(part<8.5){
  c=mix(vec3(.076,.057,.045),vec3(.337,.289,.193),v);
 }else if(part<9.5){
  c=vec3(.182,.152,.091);
 }else{
  c=vec3(.175,.042,.028);
 }
 if(part<3.5 || part>8.5)c*=tint*(.94+detail*1.28+noise*.36+grain*.11);
 vec4 mark=impact_color();
 ALBEDO=mix(c,mark.rgb,mark.a);
 ROUGHNESS=part>5.5 && part<6.5?.18:.67;
 if(part>5.5 && part<6.5) EMISSION=c*.165;
}
