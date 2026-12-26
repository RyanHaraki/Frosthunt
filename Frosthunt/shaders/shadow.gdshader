shader_type canvas_item;
void fragment(){
 float left=1.-smoothstep(.13,.54,UV.x);
 float frame=smoothstep(.32,.77,length((UV-.5)*vec2(.93,1.18)));
 COLOR=vec4(.044,.048,.019,clamp(.82*left+frame*.57,.0,.96));
}
