shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D frame : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform float clock;
uniform float portrait;
void fragment(){
	vec2 uv=SCREEN_UV;
	vec2 offset=uv-.5;
	float r2=dot(offset,offset);
	// Short focal plane on the crew. Keep the visor and oxygen mask sharp.
	float focus=portrait*smoothstep(.068,.29,r2);
	vec3 rgb=textureLod(frame,uv,1.85*focus).rgb;
	vec3 near_glow=textureLod(frame,uv,2.6).rgb;
	vec3 far_glow=textureLod(frame,uv,4.8).rgb;
	vec3 halation=max(near_glow-.55,vec3(0.))*.28+max(far_glow-.46,vec3(0.))*.16;
	rgb+=halation*vec3(1.,.88,.68);
	float luma=dot(rgb,vec3(.2126,.7152,.0722));
	rgb=mix(vec3(luma),rgb,.90);
	rgb=rgb*(1.09-.46*r2)+vec3(.007,.012,.018)*(1.-luma);
	rgb=mix(rgb,vec3(1.),.11*smoothstep(.76,1.2,luma));
	float grain=fract(52.982*fract(dot(FRAGCOORD.xy+floor(clock*24.),vec2(.06711,.00584))));
	COLOR=vec4(rgb+(grain-.5)*.022,1.);
}
