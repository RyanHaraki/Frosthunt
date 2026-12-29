shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform sampler2D field:repeat_enable,filter_linear_mipmap;
uniform float depth;
uniform bool frozen;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
 vec2 uv=vec2(atan(local.x,local.z)*1.2732395,local.y*.00086);
 float n=texture(field,uv*vec2(4.,3.)).r;
 vec3 f=texture(field,vec2(uv.x+n*.025,uv.y)*vec2(22.,9.)).rgb;
 float edge=1.-smoothstep(-15.,171.,local.y+65.*(n-.5));
 vec3 cliff=mix(vec3(.34,.381,.326),vec3(.671,.628,.52),n*.48+f.r*.32+f.g*.2);
 vec3 wood=mix(vec3(.22,.31,.228),vec3(.48,.50,.371),.47*n+.53*f.b);
 vec3 base=mix(cliff,wood,edge);
 if(frozen){
  float ridge=smoothstep(.32,.65,f.r*.45+f.b*.3+.25*n-edge*.21);
  base=mix(vec3(.24,.32,.47),vec3(.99,.89,.86),ridge);
  ALBEDO=mix(base,vec3(.64,.72,.87),.36+.34*edge-.16*depth);
 }else ALBEDO=mix(base,vec3(.676,.714,.664),clamp(.61-.19*depth+.35*edge,.13,.93));
}
