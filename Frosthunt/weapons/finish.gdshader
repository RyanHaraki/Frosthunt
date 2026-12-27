shader_type spatial;
render_mode unshaded;
uniform sampler2D field : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D patina : repeat_enable,filter_linear_mipmap_anisotropic;
uniform vec3 pigment : source_color;
uniform bool atlas;
uniform bool arc_cell;
uniform float excitation;
varying vec3 local;
varying float shade;
void vertex(){
 local=VERTEX;
 // Fixed in model space. No scene light, view vector or moving specular.
 shade=.75+.32*NORMAL.y-.12*NORMAL.x+.09*NORMAL.z;
}
void fragment(){
 if(atlas){
  vec3 paint=texture(field,UV).rgb;
  if(arc_cell){
   float bands=smoothstep(.16,.42,paint.g-paint.r);
   paint+=bands*vec3(.48,1.,.83)*excitation;
  }
  ALBEDO=paint*(.56+.62*shade);
 }else{
  vec2 st=vec2(local.x+local.y*.67,local.z+local.y*.38)*3.3;
  vec3 grain=texture(patina,st).rgb;
  ALBEDO=pigment*shade*(.59+grain.r*.83+.18*grain.g);
 }
}
