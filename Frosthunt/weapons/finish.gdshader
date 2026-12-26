shader_type spatial;
render_mode specular_schlick_ggx;
uniform sampler2D patina : repeat_enable,filter_linear_mipmap_anisotropic;
uniform vec3 pigment : source_color;
uniform float polish;
uniform int type_id;
varying vec3 local;
varying vec3 face;
void vertex(){local=VERTEX; face=NORMAL;}
void fragment(){
 vec2 st=vec2(local.x+local.y*.67,local.z+local.y*.38)*3.3;
 vec3 grain=texture(patina,st).rgb;
 float stain=grain.r-.5;
 float edge=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
 vec3 r=(INV_VIEW_MATRIX*vec4(reflect(-VIEW,NORMAL),0.)).xyz;
 float up=(INV_VIEW_MATRIX*vec4(NORMAL,0.)).y;
 float sky=smoothstep(-.18,.48,r.y+stain*.28);
 float glint=pow(max(0.,1.-abs(r.y-.53+stain*.22)),13.);
 vec3 light=mix(vec3(.028,.022,.013),vec3(.21,.24,.26),sky)+vec3(.26,.23,.18)*glint;
 float scuff=grain.g*(.23+edge*.77);
 ALBEDO=pigment*(1.+stain*.94);
 METALLIC=polish;
 ROUGHNESS=clamp(.86-.6*polish+stain*.55,.22,.96);
 if(type_id==1){
  ALBEDO=mix(ALBEDO,vec3(.62,.54,.4),scuff*.76);
  vec3 rub=texture(patina,st*vec2(1.5,.31)).rgb;
  float bevel=abs(face.x*face.y)+abs(face.z)*.16;
  float band=pow(abs(dot(normalize(face.xy+vec2(.001)),normalize(vec2(-.55,.85)))),9.);
  float fleck=clamp((rub.r-.5)*3.8,-.5,.65);
  float weather=max(0.,.034+fleck*.109+.36*bevel+.14*band+.18*edge);
  ALBEDO*=.77+fleck*.6;
  ALBEDO+=weather*vec3(.17,.18,.20);
  EMISSION=(light*(.036+.082*edge)+.018*grain.g)*polish+weather*vec3(.085,.091,.102);
  ROUGHNESS=.67+.15*stain;
  METALLIC*=.48;
 }else if(type_id==2){
  float wood=texture(patina,vec2(local.y*3.7+local.x*1.58,local.z*.65)).b;
  wood=.2+wood*.61+stain*.62;
  ALBEDO*=.24+1.45*wood;
  ALBEDO+=vec3(.27,.14,.055)*scuff;
  ROUGHNESS=.48+stain*.24;
  EMISSION=light*(.016+.06*edge);
 }else if(type_id==3){
  float seam=texture(patina,UV*3.).b;
  ALBEDO*=.51+seam*.92;
  ALBEDO+=vec3(.049,.032,.016)*(edge+grain.g*.56);
  ROUGHNESS=.79;
 }else if(type_id==4){
  vec2 q=local.xy-vec2(0.,.15);
  float h=length(q)/.055;
  float arc=length(q+vec2(.026,-.023));
  EMISSION=mix(vec3(.006,.016,.013),vec3(.098,.18,.22),smoothstep(.0,.044,q.y+r.y*.017))*(1.-smoothstep(.57,1.,h));
  EMISSION+=vec3(.34,.29,.14)*(1.-smoothstep(.0,.018,arc))+.022*vec3(.55,.31,.14)*sky;
  ROUGHNESS=.19;
 }
 AO=.78+.22*smoothstep(-.75,.52,up);
}
