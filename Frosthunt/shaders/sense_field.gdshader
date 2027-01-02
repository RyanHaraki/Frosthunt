shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never;
#include "res://shaders/hollow.gdshaderinc"
uniform float cell_size=3.90625;
uniform sampler2D relief : filter_nearest,repeat_disable;
uniform sampler2D obstacles : filter_nearest,repeat_disable;
uniform vec2 grid_center;
uniform vec3 eye;
uniform vec3 forward_dir;
uniform float mist_loss=36.;
uniform vec4 vision; // open reach, direct sight dot, forward dot, near radius
uniform vec4 audio_radii;
uniform float shot;
uniform float target;
uniform float rush;
uniform bool fleeing;
uniform bool hiding;
varying vec3 delta;
varying vec2 from_eye;
varying float clear;
float height_at(vec2 p){
 vec2 uv=clamp(p/cell_size+512.,vec2(0.),vec2(1023.999));
 ivec2 i=ivec2(floor(uv));
 vec2 f=fract(uv);
 float b=texelFetch(relief,i+ivec2(1,0),0).r;
 float c=texelFetch(relief,i+ivec2(0,1),0).r;
 if(f.x+f.y<1.)return texelFetch(relief,i,0).r*(1.-f.x-f.y)+b*f.x+c*f.y;
 return texelFetch(relief,i+ivec2(1),0).r*(f.x+f.y-1.)+b*(1.-f.y)+c*(1.-f.x);
}
vec2 grid(vec2 v){return (v-grid_center)/384.+.5;}
void vertex(){
 vec3 base=MODEL_MATRIX[3].xyz;
 vec3 w=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 w.y=height_at(w.xz);
 delta=w-base;
 from_eye=w.xz-eye.xz;
 VERTEX.y=max(w.y,20.)-base.y+.09;
 float dist=length(delta);
 clear=0.;
 bool urgent=dist<=rush && rush>0.;
 vec3 hunter=w+vec3(0.,target,0.);
 float facing=dot(from_eye,forward_dir.xz)/max(.001,length(from_eye));
 if(vision.x>0. && (!fleeing || urgent) && (dist<vision.w || facing>vision.z)){
  float reach=vision.x-mist_loss*basin_mist((base+hunter)*.5);
  if(distance(base,hunter)<reach){
   clear=1.;
   vec3 origin=hunter;
   vec3 line=eye-origin;
   float len=length(line);
   vec3 step_v=line/max(len,.01);
   for(int j=1;j<160;j++){
    if(float(j)>=floor(len))break;
    vec3 pt=origin+step_v*float(j);
    if(pt.y<height_at(pt.xz)){clear=0.;break;}
   }
   if(clear>.5){
    for(int j=1;j<640;j++){
     if(float(j)*.25>=len)break;
     vec3 pt=origin+step_v*(float(j)*.25);
     vec2 tops=textureLod(obstacles,grid(pt.xz),0.).rg;
     if(tops.x>0. && pt.y<tops.x){clear=0.;break;}
     // Approximate the CPU chord integral on the debug obstacle grid.
     if(tops.y>pt.y){
      clear-=length(step_v.xz)*.25*.22*mix(.3,1.,smoothstep(0.,.55,tops.y-pt.y));
      if(clear<=.12){clear=0.;break;}
     }
    }
    if(hiding && clear>0.){
     // Estimate surrounding cover on the same coarse grid as the field.
     float depth=0.;
     for(int i=0;i<4;i++){
      vec2 side=vec2(cos(float(i)*1.5707963),sin(float(i)*1.5707963));
      float top=textureLod(obstacles,grid(origin.xz+side*.8),0.).g;
      depth+=.25*smoothstep(.18,.62,top-origin.y);
     }
     clear*=1.-depth;
     if(clear<=.12)clear=0.;
    }
   }
  }
 }
}
float band(float r,float d,float thick){
 float width=min(.85,fwidth(d)*.65)+thick;
 return (r>0.)?1.-smoothstep(width*.4,width,abs(d-r)):0.;
}
void fragment(){
 float d=length(delta);
 float edge=band(vision.x,d,.13);
 float side=dot(from_eye,forward_dir.xz)-vision.z*length(from_eye);
 float facing=dot(from_eye,forward_dir.xz)/max(.001,length(from_eye));
 float direct=smoothstep(vision.z,vision.y,facing);
 float rim=vision.x>0. && d<=vision.x && !fleeing ? max(edge*step(0.,side),1.-smoothstep(.02,.21,abs(side))) : 0.;
 bool radar=PROJECTION_MATRIX[3][3]>.5;
 float v=max(rim*.84,clear*(radar?.69:.28)*mix(.48,1.,direct));
 float ring=max(band(audio_radii.x,d,.11),max(band(audio_radii.y,d,.15),band(audio_radii.z,d,.19)));
 float active=band(audio_radii.w,d,.23);
 float h=max(ring*(radar?.97:.72),max(active*.98,step(d,audio_radii.w)*(radar?.32:.17)));
 float blast=band(shot,length(delta+vec3(0.,1.5-target,0.)),.34)*step(0.,sin(atan(delta.x,delta.z)*65.));
 vec3 col=mix(vec3(1.,.55,.08),vec3(.06,.87,1.),h/max(.001,h+v));
 ALBEDO=mix(col,vec3(.52,.44,1.),blast);
 ALPHA=max(max(h,v),blast*.94);
}
