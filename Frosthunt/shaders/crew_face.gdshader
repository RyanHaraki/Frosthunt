shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform float clock;
uniform sampler2D crew:source_color,repeat_disable,filter_linear_mipmap;
void fragment(){
 float row=MODEL_MATRIX[3].x<0.?0.:.5;
 vec3 skin=texture(crew,vec2(UV.x,.5*UV.y+row)).rgb;
 float shade=smoothstep(.01,.23,min(UV.x,1.-UV.x))*smoothstep(.01,.18,min(UV.y,1.-UV.y));
 ALBEDO=skin*shade*(vec3(.83,.89,.98)+vec3(.16,.05,.01)*pow(max(0.,cos(clock*5.)),5.));
}
