shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_add;
uniform sampler2D field : repeat_enable,filter_linear_mipmap;
uniform bool spark;
varying float seed;
void vertex(){
 seed=MODEL_MATRIX[3].z*3.7;
 vec3 center=(VIEW_MATRIX*MODEL_MATRIX[3]).xyz;
 POSITION=PROJECTION_MATRIX*vec4(center+VERTEX*length(MODEL_MATRIX[0].xyz),1.);
}
void fragment(){
 float age=COLOR.a;
 float t=TIME*1.8;
 vec2 p=UV*2.-1.;
 if(spark){
  ALBEDO=vec3(1.,.46,.09);
  ALPHA=(1.-smoothstep(.03,1.,length(p)))*(1.-age);
 }else{
  vec2 uv=vec2(seed+p.x*.38,p.y*.29+t);
  float flicker=texture(field,uv).g-.5;
  p.y+=.26*sin(seed*2.4+t*3.2);
  p.x+=.32*sin(t*5.+seed+p.y*3.)*(1.-UV.y)+.64*flicker;
  p.x*=1.38-.75*p.y;
  float core=1.-length(p)+.46*flicker;
  ALBEDO=mix(vec3(1.,.095,.009),vec3(1.,.72,.17),smoothstep(.32,1.,core)*(1.-age));
  ALPHA=smoothstep(.04,.52,core)*smoothstep(0.,.12,age)*(1.-smoothstep(.31,1.,age))*.56;
 }
}
