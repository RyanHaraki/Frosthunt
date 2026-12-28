shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform sampler2D noise_tex : repeat_enable,filter_linear_mipmap;
varying vec3 p;
void vertex(){p=VERTEX;}
void fragment(){
 vec2 a=vec2(p.x+.72*p.z,p.y);
 float billow=texture(noise_tex,a*.19+vec2(-.057,.13)*TIME).r;
 float curl=texture(noise_tex,a*.35+vec2(.036,.245)*TIME+billow*.18).g;
 float dust=texture(noise_tex,a*.92+vec2(.13,.48)*TIME+curl*.23).r;
 float edge=length(vec2(UV.x*2.-1.,UV.y-1.));
 float mask=1.-smoothstep(.12,1.,edge+.39*(.54-billow));
 ALBEDO=vec3(.71,.84,.83);
 ALPHA=mask*(.24+.58*curl+.19*dust)*smoothstep(.0,.38,p.y+.11)*smoothstep(.15,1.6,length(VERTEX));
}
