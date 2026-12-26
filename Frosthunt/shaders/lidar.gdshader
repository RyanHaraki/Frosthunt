shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled;
uniform sampler2D depth_buffer : hint_depth_texture,filter_nearest,repeat_disable;
uniform vec3 source;
uniform float eye_height;

uniform float radius;
uniform float strength;
uniform float reach;
void vertex(){POSITION=vec4(VERTEX.xy,1.,1.);}

vec3 jitter(vec2 cell){
 vec3 v=fract(cell.xyx*vec3(.1031,.1030,.0973));
 v+=dot(v,v.yzx+33.33);
 return fract((v.xxy+v.yzz)*v.zyx);
}
void fragment(){
 float depth=textureLod(depth_buffer,SCREEN_UV,0.).r;
 vec4 view=INV_PROJECTION_MATRIX*vec4(vec3(SCREEN_UV,depth)*2.-1.,1.);
 vec3 local=view.xyz/view.w;
 vec3 delta=(INV_VIEW_MATRIX*vec4(local,1.)).xyz-source;
 float horizontal=length(delta.xz);
 float range_m=length(delta);
 float gap=radius-range_m;
 // Quantize the direction of each return in the original scan's frame.
 // A dot stays on the same surface as the hunter moves the camera.
 vec2 grid=vec2(atan(delta.x,delta.z),atan(delta.y-eye_height,max(.001,horizontal)))*vec2(109.5,94.);
 vec3 noise=jitter(floor(grid));
 vec2 q=fract(grid)-.5-(noise.xy-.5)*.68;
 float width=clamp(104.*abs(view.w)/VIEWPORT_SIZE.y,.06,.26);
 float dist=length(q);
 float core=1.-smoothstep(.155-width*.5,.155+width,dist);
 float halo=1.-smoothstep(.03,.44,dist);
 // A spherical crest wraps terrain, trunks and treetops. Leave the
 // unscanned landscape visible and restore colour behind the wake.
 float band=1.1+.065*radius;
 float phase=gap/band;
 float crest=exp(-abs(phase)*5.);
 float glow=exp(-abs(phase)*.82);
 float echo=exp(-abs(phase-1.6)*10.);
 float wake=smoothstep(-.28,.15,phase)*(1.-smoothstep(19.,95.,gap));
 float rim=1.-smoothstep(reach-3.,reach+2.,range_m);
 vec3 ink=mix(vec3(.18,.73,1.),vec3(.94,1.,1.),noise.z);
 vec3 cloud=ink*(core*(.52+.75*noise.x)+halo*.19)*wake;
 cloud+=vec3(.09,.56,1.)*(glow*.87+echo*.52)+vec3(.84,1.,1.)*crest;
 ALBEDO=vec3(.006,.023,.054)+cloud;
 ALPHA=strength*smoothstep(.60,.84,length(local))*rim*min(.97,.88*wake+glow*.78+crest);
}
