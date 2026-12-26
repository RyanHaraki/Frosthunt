shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_lambert_wrap;
uniform sampler2D leaf : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 wake[6];
varying float distance_m;
void vertex(){
 vec3 root=MODEL_MATRIX[3].xyz;
 vec3 world=VERTEX;
 float tip=1.-UV.y;
 float phase=world.x*.48+world.z*.23+TIME*1.73;
 world.xz+=vec2(.08,.036)*sin(phase)*tip;
 distance_m=length(CAMERA_POSITION_WORLD-root);
 if(distance_m<75. && tip>.01){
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
 if(t.a*smoothstep(0.,.12,min(UV.x,1.-UV.x))< mix(.43,.29,smoothstep(15.,80.,distance_m)))discard;
 ALBEDO=t.rgb*COLOR.rgb;
 EMISSION=ALBEDO*.15;
 ROUGHNESS=1.;
 SPECULAR=.03;
}
