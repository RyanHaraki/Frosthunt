// The bedrock and loose banks share a continuous world-space projection.
uniform sampler2D spring_atlas : source_color, filter_linear_mipmap_anisotropic;
vec3 spring_tile(vec2 uv,float column){
 vec2 tile=abs(fract(uv*.5)*2.-1.);
 return texture(spring_atlas,(vec2(column,2.)+.05+.90*tile)*.25).rgb;
}
vec3 spring_bank(vec3 pos,vec3 normal,vec3 grain,vec3 ground){
 vec2 local=pos.xz-vec2(735.,525.);
 vec2 plane=vec2(pos.x+.47*pos.z,pos.y-.41*pos.z+.14*pos.x);
 vec2 uv=plane*vec2(.095,.14)+.32*grain.rg;
 vec3 ledge=spring_tile(uv,2.);
 vec3 fissure=spring_tile(plane*.24+grain.bg*.26,2.);
 vec3 rock=mix(ledge,fissure,.36)*vec3(.84,.88,.91);
 float splash=1.-smoothstep(4.,12.,abs(local.x)+grain.g*3.);
 float growth=smoothstep(.38,.74,normal.y*.37+grain.g*.61+grain.b*.25-.13*splash);
 vec3 moss=spring_tile((plane+pos.xz*.4)*.25,1.)*vec3(.69,.89,.78);
 vec3 wet=mix(rock,moss,growth)*(.72+grain.r*.41-.25*splash);
 float amount=1.-smoothstep(24.,43.,length(local*vec2(.95,1.52)));
 return mix(ground,wet,amount);
}
