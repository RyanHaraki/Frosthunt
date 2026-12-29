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
  vec3 detail=texture(rime,coord*.083+.042*grain.rg).rgb;
  vec3 veins=texture(rime,coord.yx*.21+.028*grain.gb).rgb;
  base=detail*.58+veins*.41;
  float coating=smoothstep(.42,.84,axis.y*.5+grain.g*.64+.15*veins.g);
  if(cascade){
   base=mix(base*vec3(.9,.97,1.13),frost,.32+.54*coating);
  }else{
   base=mix(base*vec3(.54,.84,1.),frost,.34*coating);
  }
  EMISSION=base*.13;
  if(abs(p.x+550.)<32.){
   float light=exp(-.014*pow(abs(p.z+278.),2.));
   float beam=exp(-.052*pow(abs(p.x+550.-.22*(p.y-88.)),2.));
   base*=.56+.44*beam;
   EMISSION+=base*light*(.12+1.34*beam);
  }
  ROUGHNESS=.41;
  SPECULAR=.28;
 }else if(kind==2){
  vec3 fur=texture(noise_tex,uv*vec2(5.,.58)).rgb;
  base=mix(vec3(.046,.017,.012),vec3(.39,.164,.058),fur.r*.54+grain.b*.36);
  if(p.x < -550.){
   base=mix(base,vec3(.31,.54,.67),.07+.41*grain.r);
   EMISSION=base*.14;
  }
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
