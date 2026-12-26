shader_type canvas_item;
uniform float focus=1.;
void fragment(){
 vec2 p=(UV-0.5)*vec2(1280.,720.);
 float reveal=smoothstep(.69,.98,focus);
 float close=smoothstep(.49,.69,focus);
 float r=length(p);
 vec3 steel=mix(vec3(.024,.028,.021),vec3(.20,.19,.155),.5+.5*cos(r*1.12));
 float ring=smoothstep(331.,332.,r)-smoothstep(337.,338.,r);

 float marks=1.-smoothstep(.48,1.14,min(abs(p.x),abs(p.y)));
 marks=max(marks,(1.-smoothstep(2.5,3.35,min(abs(p.x),abs(p.y))))*smoothstep(94.,96.,r));
 float dotDist=length(vec2(mod(max(abs(p.x),abs(p.y))+9.,18.)-9.,min(abs(p.x),abs(p.y))));
 marks=max(marks,(1.-smoothstep(1.7,2.25,dotDist))*step(10.,r)*step(r,92.));
 vec3 ink=mix(vec3(.009,.012,.009),steel,ring);
 ink=mix(ink,vec3(1.,.29,.07),1.-smoothstep(1.,2.,r));
 float rim=smoothstep(322.*reveal,324.*reveal+1.,r);
 float opacity=max(max(marks*reveal,rim),.52*smoothstep(243.,324.,r));
 vec3 lens=mix(vec3(.029,.044,.051),vec3(.085,.13,.15),smoothstep(-230.,220.,-p.y))*(1.-smoothstep(155.,321.,r));
 COLOR=vec4(mix(lens,ink,smoothstep(.0,.85,reveal)),opacity*close);
}
