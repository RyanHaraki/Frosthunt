shader_type spatial;
render_mode unshaded, depth_draw_never;
#include "res://shaders/terrain_height.gdshaderinc"
uniform vec2 origin;
uniform float age;
uniform sampler2D ash : repeat_enable, filter_linear_mipmap;
varying vec2 offset;
void vertex(){
	vec2 p=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
	VERTEX.y=height_at(p)+.055;
	offset=p-origin;
}
void fragment(){
	float d=length(offset);
	float grain=texture(ash,offset*.13).r;
	float cloud=texture(ash,offset*.019).r;
	float spoke=texture(ash,offset/max(d,1.)*1.6).r;
	float r=d+(cloud-.5)*21.+(spoke-.5)*13.+grain*3.;
	float heat=exp(-max(age-d/79.,0.)*1.2);
	ALBEDO=vec3(.022,.016,.014)*(.35+grain*1.45);
	EMISSION=vec3(1.,.17,.013)*heat*smoothstep(.54,.88,grain)*cloud;
	ALPHA=(1.-smoothstep(27.,61.,r))*.93*smoothstep(0.,6.,age*79.-d);
}
