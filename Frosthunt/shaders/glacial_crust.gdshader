shader_type spatial;
render_mode cull_disabled,depth_draw_never;
uniform sampler2D rime : source_color,repeat_enable,filter_linear_mipmap;
varying vec3 p;
void vertex(){ p=VERTEX; }
void fragment(){
 vec3 ice=texture(rime,p.xy*.107).rgb;
 vec3 veins=texture(rime,p.xy*.35+.04*ice.rg).rgb;
 ALBEDO=mix(ice,veins,.28);
 EMISSION=ice*.12;
 ROUGHNESS=.31;
 ALPHA=(.13+ice.g*.42+veins.r*.25)*smoothstep(.0,.86,5.6-abs(p.x+1.44));
}
