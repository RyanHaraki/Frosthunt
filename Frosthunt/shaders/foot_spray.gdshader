shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform bool foam;
uniform float surface_y;
uniform float force;
uniform sampler2D field : repeat_enable, filter_linear_mipmap;
varying vec3 world;

void vertex(){
 if(foam){
  MODELVIEW_MATRIX[3]=VIEW_MATRIX*vec4(MODEL_MATRIX[3].x,surface_y+.014,MODEL_MATRIX[3].z,1.);
  // Let each fleck spread on the surface as the bubbles break up.
  VERTEX.xz*=mix(.52,1.18,force*.67)*(1.7-COLOR.a*.7);
 }else{
  // Face the viewer without losing the particle's random scale.
  float size=length(MODELVIEW_MATRIX[0].xyz);
  MODELVIEW_MATRIX=mat4(vec4(size,0.,0.,0.),vec4(0.,size,0.,0.),vec4(0.,0.,size,0.),MODELVIEW_MATRIX[3]);
 }
 world=(INV_VIEW_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz;

}

void fragment(){
 vec2 p=UV*2.-1.;
 float opacity=COLOR.a;
 if(foam){
  vec2 noise=texture(field,world.xz*2.9+TIME*vec2(.12,.09)).rg;
  float lace=smoothstep(.29,.69,noise.x+.32*(noise.y-.5));
  opacity*=.74*lace*(1.-smoothstep(.12,1.,length(p)+.44*(noise.y-.5)));
 }else{
  // The transparent lagoon does not write depth. Retire falling spray at impact.
  opacity*=(1.-smoothstep(.32,1.,length(p)))*smoothstep(.0,.036,world.y-surface_y);
 }
 ALBEDO=mix(vec3(.56,.75,.76),vec3(.93,.98,1.),.5-.5*p.y);
 ALPHA=opacity*smoothstep(.12,.42,-VERTEX.z);
}
