shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D atlas : filter_linear,repeat_disable;
varying float age;
void vertex(){
 age=fract(TIME*.28+UV2.x);
 float seed=6.28*UV2.y;
 vec3 lift=vec3(age*age*3.+cos(seed)*age*2.,age*(6.+sin(seed)),sin(seed)*age*2.);
 vec4 centre=MODELVIEW_MATRIX*vec4(lift,1.);
 centre.xy+=(UV-.5)*(1.8+age*6.);
 POSITION=PROJECTION_MATRIX*centre;
}
void fragment(){
 vec2 cell=floor(vec2(7.99*UV2.y,3.99*UV2.x));
 ALBEDO=vec3(.89,.83,.71);
 ALPHA=texture(atlas,(cell+UV)/vec2(8.,4.)).r*.51*smoothstep(0.,.12,age)*(1.-smoothstep(.18,1.,age));
}
