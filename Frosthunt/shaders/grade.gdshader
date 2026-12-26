shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture,repeat_disable,filter_linear;
void fragment(){
 vec2 uv=SCREEN_UV;
 vec3 c=textureLod(screen,uv,0.).rgb;
 float l=dot(c,vec3(.2126,.7152,.0722));
 vec3 warm=vec3(1.046,1.021,.984);
 vec3 cool=vec3(.009,.028,.038);
 c=mix(c,c*c*(3.-2.*c),.135);
 c=c*mix(vec3(.985,1.,1.01),warm,smoothstep(.24,.83,l))+cool*(1.-smoothstep(.06,.58,l));
 vec2 v=(uv-.5)*1.62;
 c*=1.-.165*smoothstep(.34,1.31,dot(v,v));
 float grain=fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711,.00584))));
 COLOR=vec4(clamp(c+(grain-.5)*.009,0.,1.),1.);
}
