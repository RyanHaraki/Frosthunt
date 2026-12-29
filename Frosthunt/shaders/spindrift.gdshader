shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, skip_vertex_transform;
uniform float intensity;
varying float opacity;
void vertex(){
 vec3 drift=vec3(4.+VERTEX.z*1.7,-1.8-VERTEX.y,1.);
 vec3 p=mod(VERTEX*28.+TIME*drift-CAMERA_POSITION_WORLD+14.,28.)-14.;
 opacity=(1.-smoothstep(7.,14.,length(p)))*intensity;
 vec3 pos=mat3(VIEW_MATRIX)*p;
 vec2 streak=normalize((mat3(VIEW_MATRIX)*drift).xy);
 pos.xy+=(streak*UV.x*(.04+.084*intensity)+vec2(-streak.y,streak.x)*UV.y*.024)*(.6+VERTEX.x);
 VERTEX=pos;
}
void fragment(){
 ALBEDO=vec3(.92,.95,1.);
 ALPHA=opacity*(1.-smoothstep(.03,.66,length(UV)));
}
