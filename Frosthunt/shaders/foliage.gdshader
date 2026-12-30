shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D leaf : source_color, filter_linear_mipmap, repeat_disable;
#include "res://shaders/terrain_height.gdshaderinc"
uniform bool grounded;
uniform bool open_blades;
uniform bool straw;
uniform bool frost;
uniform float wind=0.07;
void vertex(){
 vec3 p=MODEL_MATRIX[3].xyz;
 // Sample before wind so the tips sway without moving the roots.
 if(grounded){
  vec2 foot=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
  VERTEX.y+=(height_at(foot)-p.y)/MODEL_MATRIX[1].y;
 }
 float f=TIME*1.48+p.z*.41+p.x*.23;
 VERTEX.x+=wind*(sin(f)+.37*sin(f*2.15+VERTEX.z))*pow(1.-UV.y,2.);
}
void fragment(){
 vec4 t=texture(leaf,UV);
 float side=min(UV.x,1.-UV.x);
 float cutoff=open_blades ? mix(.84,.41,smoothstep(.35,1.95,length(VERTEX))) : .41;
 if(t.a*smoothstep(.0,.052,side)*smoothstep(.0,.065,UV.y)<cutoff){discard;}
 ALBEDO=t.rgb*COLOR.rgb;
 if(straw) ALBEDO=vec3(.82,.51,.22)*(.21+t.g)*COLOR.rgb;
 if(frost){
  float cover=smoothstep(.37,.67,.61*UV.y+.28*t.g+.16*sin(UV.x*32.+UV.y*19.));
  ALBEDO=mix(t.rgb*vec3(.59,.74,.71),vec3(.67,.75,.86),cover);
 }
 EMISSION=ALBEDO*.21;
 ROUGHNESS=1.;
 SPECULAR=.04;
}
