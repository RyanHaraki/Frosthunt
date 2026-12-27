shader_type spatial;
render_mode unshaded;
uniform sampler2D field : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D patina : repeat_enable,filter_linear_mipmap_anisotropic;
uniform vec3 pigment : source_color;
uniform bool atlas;
uniform bool arc_cell;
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
   // Reuse the stamped cover for glazed porcelain and the red marker for charge strips.
   if(UV.x>.5 && UV.y>.125 && UV.y<.25){
    paint=vec3(1.,.94,.77)*smoothstep(.025,.38,paint.g)*.69+vec3(.12,.11,.095);
   }else if(UV.x>.875 && UV.y>.875){
    paint=vec3(.18,.83,.48)*(.64+.81*paint.r);
   }
  }
  ALBEDO=paint*(.56+.62*shade);
 }else{
  vec2 st=vec2(local.x+local.y*.67,local.z+local.y*.38)*3.3;
  vec3 grain=texture(patina,st).rgb;
  ALBEDO=pigment*shade*(.59+grain.r*.83+.18*grain.g);
 }
}
