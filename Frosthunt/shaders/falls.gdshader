shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D noise_tex : repeat_enable,filter_linear_mipmap;
varying vec3 local;
void vertex(){local=VERTEX;}
void fragment(){
 float t=TIME;
 float fall=sqrt(.08+max(0.,13.8-local.y)*.08);
 vec2 p=vec2(local.x*.19,fall*2.-t*.86);
 float cells=texture(noise_tex,p*vec2(1.1,2.2)).r;
 float surge=texture(noise_tex,p*vec2(.83,1.1)+vec2(.13,t*.17)).g;
 vec2 curl=vec2(cells-.5,surge-.5);
 float veil=texture(noise_tex,p*vec2(4.,1.7)+curl*.31).g;
 float foam=texture(noise_tex,p*vec2(7.5,5.)+curl*.73).r;
 float lace=texture(noise_tex,p*vec2(13.,3.6)+curl*.47).g;
 float edge=min(UV.x,1.-UV.x);
 if(edge<(.46-veil)*.23+.012)discard;
 float air=1.-smoothstep(0.,12.,local.y);
 float white=smoothstep(.21,.83,cells*.23+surge*.21+veil*.26+foam*.19+lace*.11+.17*air);
 ALBEDO=mix(vec3(.045,.15,.16),vec3(.81,.91,.9),white);
}
