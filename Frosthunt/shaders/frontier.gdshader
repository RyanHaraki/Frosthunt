shader_type spatial;
render_mode cull_disabled;
uniform sampler2D noise_tex : repeat_enable,filter_linear_mipmap;
uniform sampler2D powder : source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D rock : source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D rime : source_color,repeat_enable,filter_linear_mipmap;
uniform int kind;
uniform float stride;
varying vec3 p;
void vertex(){
 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 if(kind==2 && p.x>0.){
  float phase=TIME*1.21+MODEL_MATRIX[3].x*.63;
  float leg=(1.-smoothstep(.43,1.17,VERTEX.y))*(1.-step(2.,UV.x));
  float beat=stride+step(0.,VERTEX.z)*3.141593+step(0.,UV.x)*1.57;
  VERTEX.x+=leg*.235*sin(beat);
  VERTEX.y+=leg*.154*max(0.,cos(beat));
  p=VERTEX;
  float trunk=smoothstep(2.74,3.36,UV.x);
  VERTEX.z+=trunk*.19*sin(phase);
  VERTEX.y+=trunk*.12*(1.+cos(phase))+.042*sin(phase)*smoothstep(1.2,2.8,VERTEX.y);
 }
}
void fragment(){
 vec2 uv=vec2(p.x+.73*p.z,p.y-.43*p.z);
 vec3 grain=texture(noise_tex,uv*.22).rgb;
 vec3 frost=texture(powder,uv*.32).rgb;
 vec3 base=frost;
 ROUGHNESS=.86;
 if(kind==0){
  vec3 axis=abs((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz);
  bool cascade=p.x>300.;
  vec2 glacier=vec2(p.x*.83+p.z,p.y+.23*p.x);
  vec2 flow=vec2(p.x+.41*p.z,p.y*.35+.14*p.z);
  vec2 coord=cascade?flow:glacier;
  // Broad painted bands and a limited palette on the glacier faces.
  vec2 ice_uv=coord*.058+.025*grain.rg;
  float value=textureLod(rime,ice_uv,3.).g;
  float band=floor(clamp(value+.09*grain.r,0.,.99)*6.)/5.;
  base=mix(vec3(.065,.136,.208),vec3(.46,.66,.72),band);
  float snowline=smoothstep(.55,.98,axis.y*.72+grain.g*.44);
  base=mix(base,vec3(.68,.76,.80),snowline*.65+(cascade?.13:0.));
  EMISSION=base*.13;
  if(abs(p.x+550.)<32.){
   float light=exp(-.014*pow(abs(p.z+278.),2.));
   float beam=exp(-.052*pow(abs(p.x+550.-.22*(p.y-88.)),2.));
   base*=.56+.44*beam;
   EMISSION+=base*light*(.12+1.34*beam);
  }
  ROUGHNESS=.78;
  SPECULAR=.09;
 }else if(kind==2){
  // Sample in bind space so the coat follows the stride and swinging trunk.
  vec2 coat=vec2(p.x+.61*p.z,p.y);
  coat.x+=.11*sin(2.1*coat.y+coat.x)+.07*grain.r;
  float locks=texture(noise_tex,coat*vec2(1.54,.39)).r;
  float hair=texture(noise_tex,coat*vec2(6.14,.72)).g;
  float nap=texture(rock,coat*vec2(.93,.21)).r;
  float tone=clamp(.46+.44*(locks-.5)+.43*(hair-.5)+.22*(grain.g-.5)+.58*(nap-.23),0.,1.);
  base=mix(vec3(.046,.022,.017),vec3(.48,.246,.103),tone);
  base*=.62+.53*smoothstep(.25,3.5,p.y);
  EMISSION=base*.15;
  SPECULAR=.055;
  if(p.x < -550.){
   base=mix(base,vec3(.31,.54,.67),.07+.41*grain.r);
   EMISSION=base*.14;
  }
 }else if(kind==8){
  vec2 wall=vec2(p.z+.35*p.x,p.y);
  vec3 stone=texture(rock,wall*.59+.094*grain.rg).rgb;
  float tint=texture(noise_tex,wall*.072).r;
  base=stone*mix(vec3(.58,.61,.68),vec3(1.47,1.19,.91),tint);
  base*=.55+.45*smoothstep(.62,1.99,p.y-36.);
  SPECULAR=.06;
 }else if(kind==9){
  vec3 paint=vec3(.82,.34,.043)*(.59+.64*grain.g);
  float wear=texture(noise_tex,uv*1.63).g;
  base=mix(paint,vec3(.094,.071,.056),smoothstep(.72,.85,.61*wear+.39*grain.r));
  base*=.48+.52*smoothstep(.2,2.3,p.y-131.);
 }else if(kind==10){
  base=vec3(.024,.024,.026)*(.57+.91*grain.r);
  SPECULAR=.14;
 }else if(kind==11){
  vec2 disk=(UV-vec2(.125,.125))*8.9;
  float radius=length(disk);
  base=mix(vec3(.008,.019,.03),vec3(.065,.28,.32),smoothstep(.12,.86,radius));
  base*=.75+.25*cos(radius*41.);
  EMISSION=vec3(.51,.82,.97)*(1.-smoothstep(.03,.19,length(disk-vec2(.32,.41))));
  ROUGHNESS=.16;
 }else if(kind==12){
  base=vec3(.58,.37,.155)*(.62+.58*grain.r);
 }else if(kind==3){
  vec3 dye=p.x<0.?vec3(.56,.31,.087):vec3(.49,.115,.044);
  base=dye*(.43+.52*grain.r+.47*texture(noise_tex,uv*3.).g);
  base=mix(base,frost,.28*smoothstep(.51,.84,grain.b));
  SPECULAR=.08;
 }else if(kind==7){
  base=mix(vec3(.024,.051,.084),frost,.37*smoothstep(.52,.87,grain.g));
  ROUGHNESS=.35;
 }else if(kind==4){
  base=vec3(1.,.46,.085);
  EMISSION=base*(1.5+.13*sin(TIME*7.));
 }
 if(kind==5){
  vec3 weights=pow(abs((INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz),vec3(4.));
  weights/=max(dot(weights,vec3(1.)),.001);
  vec3 shale=texture(rock,p.zy*.19+.04*grain.gb).rgb*weights.x
    +texture(rock,p.xz*.19).rgb*weights.y+texture(rock,p.xy*.19+.04*grain.rg).rgb*weights.z;
  float cap=smoothstep(.39,.85,abs((INV_VIEW_MATRIX*vec4(NORMAL,0.)).y)+.24*(grain.g-.5));
  base=mix(shale*vec3(.89,.96,1.15),frost*.72,cap);
 }
 ALBEDO=base*COLOR.rgb;
}
