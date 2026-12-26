shader_type spatial;
render_mode cull_disabled;
uniform sampler2D albedo : source_color,repeat_enable,filter_linear_mipmap_anisotropic;
uniform sampler2D detail : repeat_enable,filter_linear_mipmap_anisotropic;
uniform float tiling=1.;
void fragment(){
 vec4 m=texture(detail,UV*tiling);
 vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
 vec2 du=dFdx(UV),dv=dFdy(UV);
 vec3 t=cross(dy,NORMAL)*du.x+cross(NORMAL,dx)*dv.x;
 vec3 b=cross(dy,NORMAL)*du.y+cross(NORMAL,dx)*dv.y;
 float inv=inversesqrt(max(max(dot(t,t),dot(b,b)),1.e-12));
 vec2 relief=m.rg*2.-1.;
 NORMAL=normalize(NORMAL+.47*inv*(relief.x*t-relief.y*b));
 ALBEDO=texture(albedo,UV).rgb*COLOR.rgb*mix(.76,1.,m.b);
 ROUGHNESS=m.a;
 SPECULAR=.31;
 AO=m.b;
}
