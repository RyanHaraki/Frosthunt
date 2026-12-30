shader_type spatial;
render_mode cull_disabled,depth_draw_never;
uniform sampler2D rime : source_color,repeat_enable,filter_linear_mipmap;
varying vec3 p;
void vertex(){ p=VERTEX; }
void fragment(){
 vec3 ice=textureLod(rime,p.xy*.08,3.).rgb;
 vec3 veins=textureLod(rime,p.xy*.14+.04*ice.rg,3.).rgb;
 ALBEDO=mix(vec3(.19,.34,.42),vec3(.62,.75,.8),floor(veins.g*5.)*.25);
 EMISSION=ice*.12;
 ROUGHNESS=.76;
 ALPHA=(.13+ice.g*.42+veins.r*.25)*smoothstep(.0,.86,5.6-abs(p.x+1.44));
}
