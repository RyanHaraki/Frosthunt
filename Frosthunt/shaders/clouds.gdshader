shader_type sky;
uniform bool winter;
uniform vec2 conditions;
uniform vec2 crater;
uniform vec3 tint=vec3(1.);
#include "res://shaders/frontier_sky.gdshaderinc"
uniform sampler2D field : repeat_enable, filter_linear_mipmap;
float haze(vec2 uv){
 return texture(field,uv).r*.49+texture(field,uv*1.6).g*.24+texture(field,uv*4.9).r*.14+texture(field,uv*7.7).g*.085+texture(field,uv*21.).g*.045;
}
void sky(){
 vec3 e=EYEDIR;
 float h=max(0.,e.y);
 vec2 p=e.xz/(h+.075)*.074+vec2(TIME*.00075,.0);
 float c=haze(p);
 float a=dot(e,winter?winter_sun():normalize(vec3(-.53,.46,-.88)));
 vec3 base=mix(vec3(.89,.787,.634),vec3(.17,.38,.57),pow(h,.43));
 float lit=clamp(.51+7.0*(haze(p+vec2(.003,.005))-c),0.,1.);
 vec3 cloud=mix(vec3(.45,.49,.54),vec3(1.,.947,.844),lit);
 base=mix(base,cloud,smoothstep(.375,.61,c)*smoothstep(.0,.14,h)*.95);
 if(tint.r>1.2){
  vec2 radial=crater/max(1.,length(crater));
  float along=dot(radial,e.xz);
  float across=dot(vec2(radial.y,-radial.x),e.xz);
  // At the rim, the actual terrain replaces the distant mountain silhouette.
  float distant=smoothstep(220.,380.,length(crater));
  float peak=clamp(227./max(length(crater),520.),.16,.43)*distant;
  float ridge=haze(vec2(across*3.4,.61));
  float slope=peak*max(.0,1.-1.55*abs(across))+.11*(ridge-.48)+.04*(c-.5);
  slope=min(slope,peak*.88+.055*ridge);
  float plume=haze(vec2(across*1.8,h*1.3-TIME*.023));
  float smoke=1.-smoothstep(.012,.08+max(0.,h-peak)*.48,abs(across-(h-peak)*.39+.11*(plume-.5)));
  // Feather into the cloud layer before the viewing ray reaches the zenith.
  float dispersion=1.-smoothstep(.58,.94,h+.13*(plume-.5));
  smoke*=dispersion*smoothstep(.06,.55,along);
  base=mix(base,vec3(.19,.17,.19),smoke*smoothstep(peak-.085,peak+.04,h)*smoothstep(.23,.53,plume));
  base=mix(base,mix(vec3(.24,.19,.18),vec3(.53,.44,.39),ridge*.59+.25*lit),distant*smoothstep(.1,.51,along)*(1.-smoothstep(slope-.002,slope+.003,h)));
 }
 float g=max(a,0.);
 COLOR=base*tint+vec3(1.,.74,.39)*(.31*pow(g,12.)+.44*pow(g,160.)+1.2*smoothstep(.9994,.99975,g));
 if(winter){
  vec4 panorama=alpine_view(e);
  COLOR=mix(winter_horizon(e,conditions,panorama),COLOR,panorama.a*smoothstep(.35,.64,h));
 }
}
