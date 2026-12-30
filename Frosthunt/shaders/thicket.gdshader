shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_lambert_wrap;
uniform sampler2D leaf : source_color, filter_linear_mipmap, repeat_disable;
#include "res://shaders/terrain_height.gdshaderinc"
uniform bool frozen;
uniform bool open_blades;
uniform float root_depth=0.;
uniform vec4 wake[6];
uniform sampler2D imprint : filter_linear, repeat_disable;
uniform vec2 trail_center;
varying float distance_m;
void vertex(){
 vec3 root=MODEL_MATRIX[3].xyz;
 vec3 world=VERTEX;
 float tip=1.-UV.y;
 // The centre slope can miss a ridge under the outer fans.
 if(root_depth>0. && tip<.01) world.y=height_at(world.xz)-root_depth*MODEL_MATRIX[1].y;
 float phase=world.x*.48+world.z*.23+TIME*1.73;
 world.xz+=vec2(.08,.036)*sin(phase)*tip;
 distance_m=length(CAMERA_POSITION_WORLD-root);
 if(distance_m<75. && tip>.01){
  vec2 uv=(root.xz-trail_center)/64.+.5;
  if(max(abs(uv.x-.5),abs(uv.y-.5))<.5){
   vec3 sign_data=textureLod(imprint,uv,0.).rgb;
   float bend=sign_data.b*tip*tip;
   world.xz+=(sign_data.rg*2.-1.)*bend*1.02;
   world.y-=bend*1.28;
  }
  for(int j=0;j<6;j++){
   vec2 delta=world.xz-wake[j].xy;
   float bend=max(0.,1.-dot(delta,delta)*.32)*wake[j].z;
   world.xz+=delta*bend*.84;
   world.y-=bend*.49;
  }
 }
 VERTEX=world;
}
void fragment(){
 vec4 t=texture(leaf,UV);
 float cutoff=mix(.43,.29,smoothstep(15.,80.,distance_m));
 // Thin each blade toward its vein at eye distance. Root distance alone
 // would change the whole clump together, including leaves behind it.
 if(open_blades && distance_m<6.){
  cutoff=mix(.875,cutoff,smoothstep(.35,2.55,length(VERTEX)));
 }
 if(t.a*smoothstep(0.,.12,min(UV.x,1.-UV.x))<cutoff)discard;
 ALBEDO=t.rgb*COLOR.rgb;
 if(frozen) ALBEDO=vec3(.93,.54,.18)*(.28+t.g)*COLOR.rgb;
 EMISSION=ALBEDO*.15;
 ROUGHNESS=1.;
 SPECULAR=.03;
}
