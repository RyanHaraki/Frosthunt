shader_type spatial;
uniform sampler2D atlas:source_color,filter_linear_mipmap;
vec3 read_hide(vec2 pt,vec4 rect,vec4 bounds) {
	vec2 f=(pt-bounds.xy)/(bounds.zw-bounds.xy);
	return texture(atlas,(rect.xy+rect.zw*clamp(f,vec2(.012),vec2(.988)))/1024.).rgb;
}
uniform sampler2D joint_delta : filter_nearest,repeat_disable;
uniform mat4 pose0;
uniform mat4 pose1;
uniform mat4 pose2;
uniform mat4 pose3;
uniform mat4 pose4;
uniform mat4 pose5;
varying vec3 head_uv;
void vertex(){
	head_uv=texelFetch(joint_delta,ivec2(6,VERTEX_ID),0).xyz;
	VERTEX += (pose0 * texelFetch(joint_delta,ivec2(0,VERTEX_ID),0)).xyz;
	VERTEX += (pose1 * texelFetch(joint_delta,ivec2(1,VERTEX_ID),0)).xyz;
	VERTEX += (pose2 * texelFetch(joint_delta,ivec2(2,VERTEX_ID),0)).xyz;
	VERTEX += (pose3 * texelFetch(joint_delta,ivec2(3,VERTEX_ID),0)).xyz;
	VERTEX += (pose4 * texelFetch(joint_delta,ivec2(4,VERTEX_ID),0)).xyz;
	VERTEX += (pose5 * texelFetch(joint_delta,ivec2(5,VERTEX_ID),0)).xyz;
}
void fragment(){
	float x=UV2.x;
	float z=UV.y;
	float y=-UV.x;
	vec3 core,leg,shin,tail;
	tail=read_hide(vec2(y,z),vec4(0,768,1024,256),vec4(-3.8,2.04,-.28,1.16));
	float h=1.55+(z-1.55-.065*exp(-pow(abs((y-.93)/.49),2.)))/1.085;
	h+=clamp((h-1.56)*3.,-1.,1.)*max(0.,.39-.21*max(0.,y-.65)-x)*.43;
	core=read_hide(vec2(y,h),vec4(512,0,512,320),vec4(-.85,2.45,1.7,.98));
	leg=read_hide(vec2(y,z),vec4(512,320,256,448),vec4(-.45,2.04,.61,.66));
	shin=read_hide(vec2(y,z),vec4(256,480,256,288),vec4(-.42,1.19,.62,.3));
	core=mix(core,tail,smoothstep(.41,.75,-y));
	float haunch=UV2.y*(1.-smoothstep(1.19,1.64,z));
	ALBEDO=mix(core,mix(leg,shin,1.-smoothstep(.84,1.04,z)),haunch);
	ALBEDO=mix(ALBEDO,texture(atlas,head_uv.xy,2.7*(1.-smoothstep(.02,.145,x))).rgb,smoothstep(0.,1.,head_uv.z));
	vec2 skinUV=vec2(.14+.47*x+.085*y,.14+.19*(z-y*.57));
	vec3 detail=texture(atlas,skinUV).rgb;
	vec3 base=textureLod(atlas,skinUV,3.5).rgb;
	float grain=clamp(dot(detail,vec3(.333))/(.008+dot(base,vec3(.333))),.55,1.6);
	ALBEDO*=mix(1.,grain,.98*(1.-smoothstep(.035,.16,x))*head_uv.z);
	ROUGHNESS=.89;
}
