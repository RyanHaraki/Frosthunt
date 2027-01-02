shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D field : repeat_enable, filter_linear_mipmap;
uniform sampler2D scene : hint_screen_texture,repeat_disable,filter_linear;
uniform sampler2D zbuffer : hint_depth_texture,repeat_disable,filter_nearest;
#include "res://shaders/hollow.gdshaderinc"
uniform bool blackwater;
uniform sampler2D relief : filter_linear,repeat_disable;
uniform float cell_size;
uniform float reach=192.;
uniform vec3 mist : source_color;
varying vec3 w;
void vertex(){w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;}
vec3 view_at(vec2 uv,mat4 inv){
 float z=textureLod(zbuffer,uv,0.).r;
 vec4 point=inv*vec4(vec3(uv,z)*2.-1.,1.);
 return point.xyz/point.w;
}
void fragment(){
 vec2 p=w.xz;
 vec2 a=texture(field,p*vec2(.042,.146)+TIME*vec2(.009,.027)).rg;
 vec2 b=texture(field,p*vec2(.128,.078)-TIME*vec2(.024,.019)).rg;
 vec2 ripples=texture(field,p*.38+TIME*vec2(.044,.027)).rg;
 vec3 wave=vec3(.19*(a.r+b.g-1.),1.,.18*(b.r+a.g-1.));
 wave.xz+=.073*(ripples-.5);
 wave=normalize(wave);
 vec3 eye=normalize(w-CAMERA_POSITION_WORLD);
 vec3 r=reflect(eye,wave);
 float fresnel=.043+.89*pow(1.-max(.0,dot(-eye,wave)),4.);
 vec3 bottom=view_at(SCREEN_UV,INV_PROJECTION_MATRIX);
 float thickness=max(0.,length(bottom)-length(VERTEX));
 // Limit the refracted sample to submerged geometry. Never pull a bank or
 // the hunter's weapon into the water along a depth discontinuity.
 vec2 tilt=(mat3(VIEW_MATRIX)*vec3(wave.x,0.,wave.z)).xy;
 vec2 uv=clamp(SCREEN_UV+tilt*min(.21,thickness*.17)/max(1.,length(VERTEX)*.18),.002,.998);
 vec3 object=view_at(uv,INV_PROJECTION_MATRIX);
 if((INV_VIEW_MATRIX*vec4(object,1.)).y>w.y+.01 || length(object)<length(VERTEX)){uv=SCREEN_UV;object=bottom;}
 // Suspended silt absorbs light along the submerged ray. A shallow
 // shelf stays visible from above but quickly disappears at grazing angles.
 vec3 extinction=vec3(.97,.38,.31);
 float channel=0.;
 if(blackwater){
  // The riverbed distinguishes the channel from a clear shallow shelf.
  // A swimmer crossing the pool must not change that classification.
  vec2 size=vec2(textureSize(relief,0));
  float depth=w.y-textureLod(relief,.5+p/(cell_size*size),0.).r;
  channel=smoothstep(.67,2.85,depth+.17*(b.r-.5));
  extinction=mix(vec3(1.6,1.1,1.35),vec3(3.1,2.55,2.85),channel);
 }
 vec3 transmission=exp(-max(0.,length(object)-length(VERTEX))*extinction);
 vec3 floor_light=textureLod(scene,uv,0.).rgb;
 vec3 deep=mix(vec3(.044,.216,.227),vec3(.108,.38,.34),a.r);
 vec3 col=mix(deep,floor_light,transmission);
 float cloud=texture(field,r.xz*.24+TIME*.00062).r;
 vec3 reflection=mix(vec3(.15,.26,.22),vec3(.48,.64,.73)+.23*cloud,smoothstep(-.05,.18,r.y+.07*cloud));
 // Trace the reflected ray through the opaque depth buffer near shore.
 vec3 refdir=mat3(VIEW_MATRIX)*r;
 if(length(VERTEX)<64. && r.y>.012){
  float t=.18;
  for(int j=0;j<9;j++){
   t*=1.68;
   vec3 probe=VERTEX+refdir*t;
   vec4 clip=PROJECTION_MATRIX*vec4(probe,1.);
   vec2 q=clip.xy/clip.w*.5+.5;
   if(clip.w<=0.||min(q.x,q.y)<.002||max(q.x,q.y)>.998)break;
   vec3 sample_p=view_at(q,INV_PROJECTION_MATRIX);
   float step_depth=sample_p.z-probe.z;
   if(step_depth>0. && step_depth<t*.34 && (INV_VIEW_MATRIX*vec4(sample_p,1.)).y>w.y+.05){
    float edge=min(min(q.x,q.y),min(1.-q.x,1.-q.y));
    reflection=mix(reflection,textureLod(scene,q,0.).rgb,.66*smoothstep(.0,.15,edge));
    break;
   }
  }
 }
 vec3 sun_dir=normalize(vec3(-.53,.46,-.88));
 float sparkle=pow(max(0.,dot(r,sun_dir)),318.);
 float shore=(1.-smoothstep(.0,.23,thickness))*(.28+.8*ripples.r);
 ALBEDO=mix(col,reflection,fresnel)+vec3(1.,.82,.54)*sparkle+vec3(.12,.14,.12)*shore;
 float dwater=length(VERTEX);
 float veil=smoothstep(reach*.375,reach,dwater);
 if(blackwater){
   ALBEDO=mix(ALBEDO*vec3(.9,.58,.34),vec3(.07,.084,.043),.31);
   ALBEDO*=mix(vec3(1.),vec3(.32,.56,.85),channel);
 }
 if(blackwater && abs(p.y+602.)<26. && abs(p.x+4.)<30.){
   vec2 q=p+vec2(4.,602.8);
   float d=length(vec2(max(abs(q.x)-3.7,0.),q.y+.054*q.x*q.x));
   float reach_pool=1.-smoothstep(8.,25.,d);
   vec2 swirl=texture(field,q*.73+TIME*vec2(.14,-.18)).rg-.5;
   float radius=d+2.7*(a.r+b.g-1.)+.76*swirl.x;
   float surge=sin(radius*3.6-TIME*3.+4.*ripples.r);
   float lace=texture(field,q*1.7+swirl*.68-vec2(0.,TIME*.23)).r;
   float froth=1.-smoothstep(.45,3.6,radius+lace-.5);
   float ring=smoothstep(.62,1.12,surge+swirl.y+lace-.5)*(1.-smoothstep(1.,15.,d));
   vec3 pool=mix(vec3(.046,.15,.134),reflection,.13+.24*fresnel+.28*swirl.x);
   ALBEDO=mix(ALBEDO,pool,reach_pool*.86);
   ALBEDO+=vec3(.74,.82,.81)*(froth*(.41+.62*lace)+ring*.42);
 }
 ALBEDO=mix(ALBEDO,mist,veil+(1.-veil)*hollow((CAMERA_POSITION_WORLD+w)*.5,dwater));
 if(blackwater && CAMERA_POSITION_WORLD.y<w.y){
  float glow=smoothstep(.04,.76,dot(eye,wave));
  vec3 ceiling=vec3(.10,.22,.18)*(.56+a.r*.78+ripples.g*.36);
  ALBEDO=mix(vec3(.044,.105,.094),ceiling,glow);
 }
 ALPHA=smoothstep(0.,.08,thickness);
}
