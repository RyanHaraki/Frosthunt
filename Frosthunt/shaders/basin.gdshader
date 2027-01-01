shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/fernspring.gdshaderinc"
#include "res://shaders/frontier_sky.gdshaderinc"
uniform sampler2D field : repeat_enable, filter_linear_mipmap;
uniform sampler2D grass : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D earth : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D sand : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D leaves : source_color, repeat_enable, filter_linear_mipmap;
uniform float span=4000.;
uniform bool blackwater;
uniform bool volcanic;
uniform bool frozen;

uniform sampler2D zones : filter_linear,repeat_disable;
uniform sampler2D snow : source_color,repeat_enable,filter_linear_mipmap;
uniform sampler2D micro : repeat_enable,filter_linear_mipmap_anisotropic;
varying vec3 w;
float caustic(vec2 p,float t){
 vec2 wave=texture(field,p*.081+vec2(t*.022,-t*.056)).gb-.5;
 vec2 f=p*3.87+wave*2.3;
 vec2 flow=vec2(sin(f.y+t*1.42)+cos(.83*f.x+t*.7),sin(f.x-t*.9)+cos(f.y*1.17+t*1.02));
 float v=sin(f.x+flow.y*1.29)+cos(f.y+flow.x*1.38)+sin(.83*(f.x+f.y)-t*.95);
 float d=abs(v);
 return 1.-smoothstep(.02,.19+min(.4,fwidth(v)),d);
}
varying float steep;
uniform sampler2D relief : filter_nearest,repeat_disable;
uniform sampler2D shore : filter_nearest,repeat_disable;
float height_at(ivec2 cell){
 return texelFetch(relief,clamp(cell,ivec2(0),ivec2(1024)),0).r;
}
void vertex(){
 float step_m=span/1024.;
 vec2 xz=VERTEX.xz+MODEL_MATRIX[3].xz;
 ivec2 cell=ivec2(round(xz/step_m))+ivec2(512);
 VERTEX.y=height_at(cell);
 w=vec3(xz.x,VERTEX.y,xz.y);
 NORMAL=normalize(vec3(height_at(cell-ivec2(1,0))-height_at(cell+ivec2(1,0)),2.*step_m,
                       height_at(cell-ivec2(0,1))-height_at(cell+ivec2(0,1))));
 COLOR=vec4(texelFetch(shore,clamp(cell,ivec2(0),ivec2(1024)),0).r,.75,0.,1.);
 steep=1.-NORMAL.y;
}
void fragment(){
 vec2 p=w.xz;
 vec3 n=texture(field,p*.004).rgb;
 vec3 k=texture(field,p*.027).rgb;
 vec2 uv=p*.24+vec2(.004,.003)*k.xy;
 vec3 turf=texture(grass,uv).rgb;
 vec3 dirt=texture(earth,uv*.813).rgb;
 float patch=smoothstep(.31,.63,n.r*.49+k.r*.24+n.g*.19+k.b*.08);
 vec3 t=mix(dirt,turf,patch);
 t=mix(t,texture(stone,uv*.41).rgb,smoothstep(.025,.098,steep+.04*(k.r-.5)));
 vec4 l=texture(leaves,uv*.71);
 t=mix(t,l.rgb,l.a*.88);
 t=mix(t,texture(sand,uv*.7).rgb,smoothstep(.01,.69,COLOR.r+(k.b-.5)*.27));
 vec4 zone=texture(zones,(p/span+.5)*.999024+.000488);
 vec3 grit=texture(stone,vec2((p.x+p.y)*.121,w.y*.23)).rgb;
 float band=sin(w.y*2.9+.64*n.r+.2*k.g)*.075+.93;
 vec3 red=mix(texture(sand,uv).rgb*vec3(.77,.62,.53),grit*vec3(1.39,.93,.75)*band,smoothstep(.004,.088,steep));
 t=mix(t,t*vec3(.58,.81,.76),zone.r);
 t=mix(t,red,zone.g);
 vec3 ice=mix(texture(snow,uv*.58).rgb*.77,grit*vec3(1.,1.11,1.33),smoothstep(.05,.21,steep+(k.r-.5)*.11));
 t=mix(t,ice,zone.b);
 t=mix(t,texture(sand,uv).rgb*vec3(.73,.68,.6),smoothstep(.18,.86,zone.a+.32*(k.b-.5))*.89);
 if(blackwater){
  vec3 mud=dirt*vec3(.65,.57,.43);
  t=mix(t,mud,.72*smoothstep(.0,.65,COLOR.r));
  float paved=1.-smoothstep(14.,23.,distance(p,vec2(-570.,-55.)));
  vec3 woodland=mix(t,dirt,.3);
  vec3 path_color=mix(woodland,mud,.36+.35*n.g);
  path_color=mix(path_color,texture(stone,p*.19).rgb*.61,paved);
  t=mix(t,path_color,smoothstep(.18,.82,zone.a+.3*(k.b-.5)));
 }
 if(volcanic){
  vec3 basalt=texture(stone,uv*.57).rgb*vec3(.39,.36,.38);
  vec3 scoria=mix(dirt*vec3(.66,.38,.26),red*vec3(.49,.34,.31),patch);
  float trail=smoothstep(.31,.86,zone.a+.25*(k.b-.5));
  t=mix(scoria,turf*vec3(.67,.78,.43),zone.r*(1.-trail));
  float ash=(1.-smoothstep(22.,34.,w.y+k.g*3.))*(1.-zone.r);
  t=mix(t,basalt,max(max(ash,smoothstep(.028,.21,steep)),smoothstep(99.,151.,w.y))*.88);
  float scree=smoothstep(.44,.75,k.b*.5+n.g*.4+patch*.21);
  t=mix(t,basalt,scree*.74);
  float woods=1.-smoothstep(45.,180.,distance(p,vec2(-889.,-180.)));
  t=mix(t,mix(dirt*.41,turf*.5,patch),woods*.8);
  t=mix(t,scoria*1.14,trail*.26*(1.-ash));
  t=mix(t,basalt,1.-smoothstep(31.,52.,distance(p,vec2(-580.,-771.))));
  t=mix(t,mix(basalt,turf*.68,patch),1.-smoothstep(42.,89.,distance(p,vec2(740.,557.))));
  float sulfur=1.-smoothstep(65.,192.,length(p-vec2(657.,-545.)));
  t=mix(t,texture(sand,uv).rgb*vec3(.81,.68,.13),sulfur*smoothstep(.51,.97,k.g+COLOR.r*.32+patch*.21)*.86);
  float pan=1.-smoothstep(133.,281.,length(p-vec2(-662.,639.)));
  t=mix(t,mix(scoria,texture(sand,uv*.72).rgb*vec3(.69,.52,.45),.68),pan*.73);
 }
 float summit_rock=max(smoothstep(155.,166.,w.y),smoothstep(.17,.26,steep));
 vec3 cliff=mix(texture(stone,vec2(p.x,w.y)*.18).rgb,texture(stone,vec2(p.y,w.y)*.18).rgb,abs((INV_VIEW_MATRIX*vec4(NORMAL,0.)).x));
 // High elevation alone does not make the walkable rim a vertical face.
 if(volcanic){
  float rim=1.-smoothstep(236.,285.,distance(p,vec2(0.,-390.)));
  vec3 crust=texture(stone,p*.29+k.rg*.18).rgb;
  vec3 gravel=mix(crust,dirt,.24)*vec3(.54,.47,.44)*(.71+.6*k.b);
  t=mix(t,gravel,rim);
  summit_rock=mix(summit_rock,smoothstep(.13,.49,steep),rim);
 }
 t=mix(t,cliff*vec3(.93,.91,.88)*band,summit_rock*.89);
 if(volcanic && distance(p,vec2(735.,525.))<46.){
  vec3 grain=texture(field,vec2(w.x+.49*w.z,w.y-.68*w.z)*.052).rgb;
  t=spring_bank(w,(INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz,grain,t);
 }
 t*=mix(.69,1.,smoothstep(19.91,20.38,w.y));
 ALBEDO=t*(.62+.51*n.b+.31*k.g)*(.85+.21*COLOR.g);
 vec4 m=texture(micro,uv*2.);
 vec2 slope=m.rg*2.-1.;
 float wetness=1.-smoothstep(20.,20.63,w.y);
 NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(slope.x,0.,slope.y)*(.27-.09*wetness));
 ROUGHNESS=mix(m.a,.32,wetness);
 AO=m.b;
 SPECULAR=.28+.12*wetness;
 if(frozen){
  vec3 drift=texture(snow,uv*.36).rgb*vec3(.63,.72,.89);
  vec3 bedrock=mix(grit,texture(stone,vec2(p.y-p.x,w.y)*.08).rgb,n.g);
  float bare=smoothstep(.07,.36,steep+.17*(k.g-.47));
  vec3 straw=mix(dirt*1.14,texture(sand,uv).rgb*vec3(.81,.67,.54),.62);
  vec3 ground=mix(drift,straw,smoothstep(.34,.87,zone.g+.51*(k.b-.47)));
  ground=mix(ground,bedrock*vec3(.85,.97,1.18),bare);
  float path=zone.a*(1.-smoothstep(.67,.94,zone.a));
  ground*=1.-path*.39;
  vec2 fissure=p*.14+.053*k.rb;
  float crack=abs(texture(field,fissure*.16).r-.48);
  float vein=1.-smoothstep(.0006,.0021+fwidth(crack),crack);
  float glaze=smoothstep(.36,.92,COLOR.r+.21*(k.g-.48));
  vec3 sheet=mix(vec3(.044,.11,.21),vec3(.22,.41,.55),n.g);
  sheet+=vec3(.37,.48,.53)*vein*(.34+.66*k.b);
  vec3 ray=normalize(w-CAMERA_POSITION_WORLD);
  vec3 reflection=reflect(ray,normalize(vec3(.012*(k.r-.5),1.,.013*(k.b-.5))));
  float sheen=pow(1.-abs(ray.y),3.);
  vec3 detail=texture(field,p*.091+.13*n.xy).rgb*vec3(.22,.62,.87);
  sheet=sheet*.66+floor(detail*8.)*.018;
  float dust=smoothstep(.56,.72,k.r+.16*(n.g-.51));
  sheet=mix(sheet,drift,dust);
  EMISSION=glaze*(1.-dust)*(.07+.26*sheen)*alpine_view(reflection).rgb;
  // Project the glacier onto the floor in XZ. Cliff UVs collapse at constant height.
  vec2 cave=p+vec2(550.,280.);
  float gallery=max(abs(cave.y)-26.,abs(cave.x)-10.);
  float branch=max(abs(cave.x-12.)-10.,abs(cave.y)-4.);
  float vault=1.-smoothstep(0.,7.,min(gallery,branch)+2.*(k.g-.5));
  float stream=0.;
  if(vault>0.){
   vec3 frost=textureLod(field,p*.073+.09*k.rb,1.).rgb;
   float crust=textureLod(field,vec2(p.x-p.y,p.x+p.y)*.085+.13*frost.gb,1.).g;
   vec3 floor_ice=mix(vec3(.073,.155,.19),vec3(.23,.34,.38),floor(7.*smoothstep(.16,.84,.57*frost.g+.43*crust))/7.);
   floor_ice+=vec3(.065,.087,.095)*(1.-smoothstep(.0,.025,abs(crust-.48)))*frost.r+vein*vec3(.12,.16,.17)*k.b;
   float bank=abs(cave.x+sin(p.y*.24)*2.5+k.r+.85*(crust-.5));
   stream=vault*(1.-smoothstep(.6,2.6,bank));
   ground=mix(ground,floor_ice,vault);
   ground=mix(ground,floor_ice*.38+vec3(.01,.044,.078),stream);
   EMISSION+=stream*vec3(.009,.047,.069)*(.54+k.r);
  }
  ALBEDO=mix(ground*(.76+.42*k.r),sheet,glaze);
  ROUGHNESS=mix(.88,.29,max(.42*stream,glaze));
  SPECULAR=.29+.22*glaze;
 }
 if(w.y<20. && length(w-CAMERA_POSITION_WORLD)<45.){
  float depth=20.-w.y;
  vec2 spot=p+depth*vec2(.38,.51);
  float ca=caustic(spot,TIME)*(.53+.85*caustic(spot*1.35,-TIME*.8))+.37*caustic(spot*1.78,TIME*.66);
  float shallow=smoothstep(.0,.15,depth)*(1.-smoothstep(.65,2.8,depth));
  EMISSION=vec3(.54,.79,.64)*shallow*ca*.36*(1.-smoothstep(16.,44.,length(w-CAMERA_POSITION_WORLD)));
 }
}
