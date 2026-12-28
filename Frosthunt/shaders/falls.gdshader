shader_type spatial;
render_mode unshaded,cull_disabled;
uniform sampler2D noise_tex : repeat_enable,filter_linear_mipmap;
varying float stream;
void vertex(){stream=VERTEX.x;}
void fragment(){
 float y=UV.y;
 float flow=sqrt(y+.04)*1.8-TIME*.93;
 vec2 p=vec2(stream*.38,flow);
 float foam=texture(noise_tex,p*vec2(.84,2.1)).r;
 float veil=texture(noise_tex,p*vec2(1.8,.69)+foam*.044).g;
 float threads=texture(noise_tex,p*vec2(4.6,.84)+veil*.071).r;
 float fade=smoothstep(0.,.16,min(UV.x,1.-UV.x)+.13*(foam-.54));
 float white=clamp(.29*foam+.53*veil+.42*threads+smoothstep(.64,.96,y)*.24,0.,1.);
 ALBEDO=mix(vec3(.044,.138,.139),vec3(.84,.94,.91),white*white);
 ALPHA=fade*(.78+.22*smoothstep(.15,.48,veil+.21*threads));
 if(UV.x>1.){
   vec2 uv=UV-vec2(2.,0.);
   float plume=texture(noise_tex,vec2(stream*.21,y*.43+TIME*.35)).r;
   float scatter=1.-smoothstep(.12,1.,length(vec2(uv.x*2.-1.,1.-y))+.23-.52*plume);
   ALBEDO=vec3(.64,.81,.8);
   ALPHA=scatter*(.25+.53*plume);
 }
}
