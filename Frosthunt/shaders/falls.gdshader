shader_type spatial;
render_mode unshaded, cull_disabled;
uniform sampler2D noise_tex : repeat_enable;
void fragment(){
 vec2 p=vec2(UV.x*1.8,UV.y*.55-TIME*.57);
 float streak=texture(noise_tex,p*vec2(6.,1.3)).r;
 float mist=texture(noise_tex,UV*vec2(3.,6.)-TIME*vec2(.03,.84)).g;
 float splash=smoothstep(.56,.94,UV.y+.19*mist);
 float foam=texture(noise_tex,p*vec2(1.8,1.)+streak*.038).r;
 float sheet=clamp(.15+.46*foam+.33*streak+.28*mist+splash*.45,0.,1.);
 ALBEDO=mix(vec3(.075,.155,.205),vec3(.73,.82,.86),sheet*sheet);
}
