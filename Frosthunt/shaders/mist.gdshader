shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled;
uniform sampler2D scene_depth : hint_depth_texture,filter_nearest,repeat_disable;
#include "res://shaders/hollow.gdshaderinc"
uniform float reach=160.;
uniform vec3 mist : source_color;
uniform float strength=1.35;
uniform bool hunting=false;
uniform bool winter=false;
uniform vec2 conditions;
#include "res://shaders/frontier_sky.gdshaderinc"
void vertex(){POSITION=vec4(VERTEX.xy,1.,1.);}

// The compatibility renderer stores OpenGL depth. Reconstruct camera-space
// samples so the occlusion radius stays in metres at all binocular settings.
vec3 reconstruct(vec2 uv,mat4 inv){
 float depth=textureLod(scene_depth,uv,0.).r;
 vec4 v=inv*vec4(vec3(uv,depth)*2.-1.,1.);
 return v.xyz/v.w;
}
float occlusion(vec2 uv,vec3 p,mat4 inv,vec2 size,float focal){
 vec2 px=1./size;
 vec3 left=p-reconstruct(uv-vec2(px.x,0.),inv);
 vec3 right=reconstruct(uv+vec2(px.x,0.),inv)-p;
 vec3 down=p-reconstruct(uv-vec2(0.,px.y),inv);
 vec3 up=reconstruct(uv+vec2(0.,px.y),inv)-p;
 vec3 dx=abs(left.z)<abs(right.z)?left:right;
 vec3 dy=abs(down.z)<abs(up.z)?down:up;
 vec3 n=normalize(cross(dx,dy));
 if(dot(n,p)>0.){n=-n;}
 float radius=mix(.075,.88,smoothstep(.25,5.,-p.z));
 float pixels=clamp(radius*focal/(-p.z),3.,62.);
 float sum=0.;
 vec2 axis=vec2(.92388,.38268);
 for(int i=0;i<8;i++){
  float fraction=(float(i)+.7)/8.;
  vec2 tap=uv+axis*px*(1.+fraction*pixels);
  vec3 v=reconstruct(clamp(tap,px,1.-px),inv)-p;
  float len2=max(dot(v,v),.000001);
  float within=max(0.,1.-len2/(radius*radius));
  sum+=max(0.,dot(n,v)*inversesqrt(len2)-.10)*within;
  axis=mat2(vec2(-.737369,.67549),vec2(-.67549,-.737369))*axis;
 }
 return min(.43,strength*sum/8.)*(1.-smoothstep(32.,59.,-p.z));
}
void fragment(){
 vec3 pos=reconstruct(SCREEN_UV,INV_PROJECTION_MATRIX);
 float dist=length(pos);
 float h=normalize((INV_VIEW_MATRIX*vec4(pos,0.)).xyz).y;
 float cloud=smoothstep(.02,.53,h);
 float obscured=hunting?smoothstep(reach*.375,reach,dist):0.;
 if(hunting && dist<reach){
  vec3 mid=CAMERA_POSITION_WORLD+mat3(INV_VIEW_MATRIX)*pos*.5;
  obscured+=(1.-obscured)*hollow(mid,dist);
 }
 if(hunting && textureLod(scene_depth,SCREEN_UV,0.).r<.000001){obscured=1.-cloud;}
 float ao=0.;
 if(strength>0. && dist<59.){ao=occlusion(SCREEN_UV,pos,INV_PROJECTION_MATRIX,VIEWPORT_SIZE,.5*VIEWPORT_SIZE.y*PROJECTION_MATRIX[1][1]);}
 // Composite shadows under the fog so distant silhouettes cannot leak through.
 float alpha=obscured+(1.-obscured)*ao;
 ALBEDO=mix(mist,vec3(.70,.76,.81),cloud*.49)*obscured/max(.00001,alpha);
 if(winter && hunting && obscured>0.){
  vec3 ray=normalize(mat3(INV_VIEW_MATRIX)*pos);
  vec3 backdrop=winter_horizon(ray,conditions);
  vec3 veil=mix(mist,backdrop,smoothstep(-.23,.035,h));
  ALBEDO=veil*obscured/max(.00001,alpha);
  if(textureLod(scene_depth,SCREEN_UV,0.).r<.000001)alpha*=1.-smoothstep(.26,.36,h);
 }
 ALPHA=alpha;
}
