shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/fernspring.gdshaderinc"
uniform sampler2D stone : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D detail : repeat_enable, filter_linear_mipmap;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
varying vec3 rock;
varying vec3 face_normal;

void vertex(){
 rock=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 face_normal=mat3(MODEL_MATRIX)*NORMAL;
}

void fragment(){
 vec3 weights=pow(abs(normalize(face_normal)),vec3(5.));
 weights/=max(.001,dot(weights,vec3(1.)));
 vec3 veins=texture(noise_tex,rock.xz*.022+rock.y*vec2(.031,.017)).rgb;
 vec3 p=rock*vec3(.18,.24,.18)+veins*.25;
 vec3 base=texture(stone,p.zy).rgb*weights.x+texture(stone,p.xz).rgb*weights.y+texture(stone,p.xy).rgb*weights.z;
 vec2 seams=vec2(rock.x*.67+rock.z*.74,rock.y+.18*veins.g);
 vec2 uv=mat2(vec2(.69,.72),vec2(-.72,.69))*seams;
 vec3 mottling=texture(stone,uv*.074+veins.rg*.23).rgb;
 vec4 micro=texture(detail,uv*.83);
 float wet=1.-smoothstep(20.,22.7,rock.y+veins.b*.63);
 vec3 tint=mix(vec3(.36,.4,.45),vec3(.83,.61,.44),smoothstep(.23,.8,veins.r));
 ALBEDO=mix(base,mottling,.32)*COLOR.rgb*tint*(.68+.64*micro.b)*(1.-.42*wet);
 if(distance(rock.xz,vec2(735.,525.))<46.){
  vec3 grain=texture(noise_tex,vec2(rock.x+.49*rock.z,rock.y-.68*rock.z)*.052).rgb;
  ALBEDO=spring_bank(rock,normalize(face_normal),grain,ALBEDO)*COLOR.rgb;
 }
 ROUGHNESS=mix(micro.a,.35,wet);
 SPECULAR=.29+wet*.16;
 AO=micro.b;
}
