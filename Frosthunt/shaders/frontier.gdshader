shader_type spatial;
render_mode cull_disabled;
uniform sampler2D noise_tex : repeat_enable,filter_linear_mipmap;
uniform sampler2D powder : source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D rock : source_color,repeat_enable,filter_linear_mipmap;
uniform int kind;
varying vec3 p;
void vertex(){
 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 if(kind==2 && p.x>0.){
  float phase=TIME*1.21+VERTEX.z*.63;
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
  vec3 veins=texture(noise_tex,uv*vec2(.17,.051)+grain.xy*.082).rgb;
  float seam=smoothstep(.56,.84,veins.g+.08*grain.r);
  base=mix(vec3(.025,.126,.235),vec3(.29,.58,.75),veins.r*.5+.23+seam*.19);
  base=mix(base,frost,.18*smoothstep(.48,.74,grain.b)+.11*seam);
  EMISSION=base*.22;
  ROUGHNESS=.49;
  SPECULAR=.27;
 }else if(kind==2){
  vec3 fur=texture(noise_tex,uv*vec2(5.,.58)).rgb;
  base=mix(vec3(.046,.017,.012),vec3(.39,.164,.058),fur.r*.54+grain.b*.36);
  if(p.x < -550.){
   base=mix(base,vec3(.31,.54,.67),.21+.65*grain.r);
   EMISSION=base*.14;
  }
 }else if(kind==3){
  base=vec3(.74,.165,.033)*(.47+.67*grain.r);
 }else if(kind==4){
  base=vec3(1.,.46,.085);
  EMISSION=base*(1.5+.13*sin(TIME*7.));
 }
 if(kind==5){
  vec3 shale=texture(rock,uv*.16+.034*grain.xy).rgb;
  float cap=smoothstep(.39,.85,abs((INV_VIEW_MATRIX*vec4(NORMAL,0.)).y)+.24*(grain.g-.5));
  base=mix(shale*vec3(.89,.96,1.15),frost*.72,cap);
 }
 ALBEDO=base*COLOR.rgb;
}
