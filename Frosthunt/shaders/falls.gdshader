shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D noise_tex : repeat_enable;
void fragment(){
 vec2 p=vec2(UV.x*2.,UV.y*.32-TIME*.29);
 vec3 spray=texture(noise_tex,p).rgb;
 float v=texture(noise_tex,p*vec2(3.,1.7)+spray.r*.03).r;
 ALBEDO=mix(vec3(.15,.32,.32),vec3(.86,.93,.89),smoothstep(.28,.77,v*.5+spray.g*.62+pow(UV.y,8.)*.4));
}
