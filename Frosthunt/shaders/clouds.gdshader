shader_type sky;
uniform vec3 tint=vec3(1.);
uniform sampler2D field : repeat_enable, filter_linear_mipmap;
float haze(vec2 uv){
 return texture(field,uv).r*.49+texture(field,uv*1.6).g*.24+texture(field,uv*4.9).r*.14+texture(field,uv*7.7).g*.085+texture(field,uv*21.).g*.045;
}
void sky(){
 vec3 e=EYEDIR;
 float h=max(0.,e.y);
 vec2 p=e.xz/(h+.075)*.074+vec2(TIME*.00075,.0);
 float c=haze(p);
 float a=dot(e,normalize(vec3(-.53,.46,-.88)));
 vec3 base=mix(vec3(.89,.787,.634),vec3(.17,.38,.57),pow(h,.43));
 float lit=clamp(.51+7.0*(haze(p+vec2(.003,.005))-c),0.,1.);
 vec3 cloud=mix(vec3(.45,.49,.54),vec3(1.,.947,.844),lit);
 base=mix(base,cloud,smoothstep(.375,.61,c)*smoothstep(.0,.14,h)*.95);
 float g=max(a,0.);
 COLOR=base*tint+vec3(1.,.74,.39)*(.31*pow(g,12.)+.44*pow(g,160.)+1.2*smoothstep(.9994,.99975,g));
}
