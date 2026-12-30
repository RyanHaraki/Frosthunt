shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform float span;
uniform sampler2D relief : filter_nearest, repeat_disable;

void vertex(){
 // Extend the terrain depth beyond the streamed tiles. Keep the coarse
 // surface below the playable mesh until it is completely hidden by fog.
 vec2 uv=VERTEX.xz/span+.5;
 float d=distance(CAMERA_POSITION_WORLD.xz,VERTEX.xz);
 VERTEX.y=textureLod(relief,uv,0.).r-2.-280.*(1.-smoothstep(135.,181.,d));
}
void fragment(){ALBEDO=vec3(.4);}
