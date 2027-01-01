shader_type spatial;
#include "res://scripts/impact.gdshaderinc"
uniform sampler2D scales : filter_linear_mipmap, repeat_enable;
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
varying vec4 head_uv;
void vertex(){
	head_uv=texelFetch(joint_delta,ivec2(6,VERTEX_ID),0);
	VERTEX += (pose0 * texelFetch(joint_delta,ivec2(0,VERTEX_ID),0)).xyz;
	VERTEX += (pose1 * texelFetch(joint_delta,ivec2(1,VERTEX_ID),0)).xyz;
	VERTEX += (pose2 * texelFetch(joint_delta,ivec2(2,VERTEX_ID),0)).xyz;
	VERTEX += (pose3 * texelFetch(joint_delta,ivec2(3,VERTEX_ID),0)).xyz;
	VERTEX += (pose4 * texelFetch(joint_delta,ivec2(4,VERTEX_ID),0)).xyz;
	VERTEX += (pose5 * texelFetch(joint_delta,ivec2(5,VERTEX_ID),0)).xyz;
	surface_point = VERTEX;
}
void fragment(){
	float x=abs(UV2.x);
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
	ALBEDO=mix(ALBEDO,texture(atlas,head_uv.xy,4.7*(1.-smoothstep(.012,.119,x))).rgb,smoothstep(0.,1.,head_uv.z));
	vec2 skinUV=vec2(.14+.47*x+.085*y,.14+.19*(z-y*.57));
	vec3 detail=texture(atlas,skinUV).rgb;
	vec3 base=textureLod(atlas,skinUV,3.5).rgb;
	float grain=clamp(dot(detail,vec3(.333))/(.008+dot(base,vec3(.333))),.55,1.6);
	ALBEDO*=mix(1.,grain,.98*(1.-smoothstep(.035,.16,x))*head_uv.z);
	if(y>1.16 && z>1.50){
		// Project the lower jaw in its closed position to match all four coats.
		vec2 jaw=mat2(vec2(.935897,.352274),vec2(-.352274,.935897))*(vec2(y,z)-vec2(1.54,1.94))+vec2(1.54,1.94);
		jaw.x=1.42+(jaw.x-1.42)/.945;
		jaw.y=1.96+(jaw.y-1.96)/1.13-max(0.,.12-x)*.34;
		vec3 chin=read_hide(jaw,vec4(0,320,512,160),vec4(1.32,2.04,2.36,1.73));
		ALBEDO=mix(ALBEDO,chin,head_uv.w);
	}
	// Wrap the grain over the crown and around the snout in the bind pose.
	vec2 hide_uv=vec2(y-.73*x,z-.42*x+.13*y);
	float relief=texture(scales,hide_uv*vec2(2.15,2.82)).r*1.82;
	float crown=texture(scales,vec2(UV2.x*2.5,(y-z)*2.3)).r*1.82;
	relief=mix(relief,crown,head_uv.z*(1.-smoothstep(.048,.106,x)));
	ALBEDO*=mix(1.,relief,.29+.43*head_uv.z);
	if(y>1.2 && z>1.94){
		vec2 socket=(vec2(y,z)-vec2(1.67,2.17))/vec2(.139,.096);
		float lid=exp(-dot(socket,socket));
		vec2 hollow=(vec2(y,z)-vec2(1.873,2.102))/vec2(.107,.064);
		float side=smoothstep(.055,.152,x);
		ALBEDO*=1.-side*(.46*lid+.34*exp(-dot(hollow,hollow)));
	}
	// Rest-space coordinates keep the folds attached as the cheek stretches.
	if(y>1.51 && z<2.04){
		float u=smoothstep(1.52,1.80,y);
		float top=1.913+.084*u-.072*max(y-1.78,0.);
		float bottom=1.906-.081*u-.377*max(y-1.78,0.);
		float t=(z-bottom)/(top-bottom);
		float rim=smoothstep(0.,.014,min(z-bottom,top-z));
		float width=.187-.095*smoothstep(1.78,2.18,y);
		float interior=1.-smoothstep(width-.024,width+.006,x);
		float cheek=1.-smoothstep(1.75,1.81,y);
		float folds=sin(26.*t+3.*u+1.2*sin(10.*t+u));
		float palate=sin(135.*(y-.86*x*x));
		vec3 mucosa=mix(vec3(.12,.035,.028),vec3(.43,.218,.183),smoothstep(.0,.38,min(t,1.-t)));
		mucosa*=mix(.84+.16*palate,1.+.16*folds,cheek)*mix(1.,grain,.44);
		ALBEDO=mix(ALBEDO,mucosa,rim*max(cheek,interior)*smoothstep(1.52,1.59,y));
	}
	if (mark_count > 0) {
		vec4 stain = impact_color();
		ALBEDO = mix(ALBEDO,stain.rgb,stain.a);
	}
	ROUGHNESS=.89;
}
