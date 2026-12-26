shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D leaf : source_color, filter_linear_mipmap, repeat_disable;
uniform float wind=0.07;
void vertex(){
 vec3 p=MODEL_MATRIX[3].xyz;
 float f=TIME*1.48+p.z*.41+p.x*.23;
 VERTEX.x+=wind*(sin(f)+.37*sin(f*2.15+VERTEX.z))*pow(1.-UV.y,2.);
}
void fragment(){
 vec4 t=texture(leaf,UV);
 float side=min(UV.x,1.-UV.x);
 if(t.a*smoothstep(.0,.052,side)*smoothstep(.0,.065,UV.y)<.41){discard;}
 ALBEDO=t.rgb*COLOR.rgb;
 EMISSION=ALBEDO*.21;
 ROUGHNESS=1.;
 SPECULAR=.04;
}
