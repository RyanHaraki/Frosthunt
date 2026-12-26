shader_type canvas_item;
void fragment(){
 vec2 p=(UV-0.5)*vec2(1280.,720.);
 vec2 q=vec2(abs(p.x)-211.,p.y);
 float r=length(q);
 float shade=smoothstep(214.,339.,r);
 vec3 tint=mix(vec3(.04,.12,.11),vec3(.012,.016,.014),shade);
 float edge=smoothstep(334.,336.,r);
 tint+=vec3(.11,.10,.07)*(smoothstep(337.,340.,r)-smoothstep(340.,342.,r));
 COLOR=vec4(tint, mix(.035+.36*shade*shade,1.,edge));
}
