shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
uniform float thrust;
uniform float flight;
void vertex(){
	VERTEX.z*=.035+thrust;
}
float noise(vec2 p){
	vec2 q=floor(p);
	vec2 f=smoothstep(vec2(0.),vec2(1.),fract(p));
	vec4 h=fract(sin(dot(q,vec2(13.1,71.7))+vec4(0.,13.1,71.7,84.8))*4331.51);
	return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}
void fragment(){
	float t=UV.y;
	float x=UV.x*2.-1.;
	vec2 p=vec2(x*6.,t*18.-flight*31.+MODEL_MATRIX[3].y*.03);
	float eddies=noise(p)+.5*noise(p*2.9)+.25*noise(p*6.1)-.875;
	float r=abs(x+eddies*.14*t)/(.28+.08*t);
	float wave=cos(41.*t-3.*sin(t*2.)+flight*2.);
	float hot=exp(-r*r*(2.6+wave))*max(0.,1.-t*1.3);
	float fringe=exp(-r*r*1.55)*(.78+eddies*.85);
	vec3 fire=mix(vec3(.19,.46,1.),vec3(1.,.28,.048),smoothstep(.01,.25,t+eddies*.07));
	ALBEDO=fire*fringe*.82+vec3(.88,.77,.60)*hot+vec3(.35,.09,.015)*exp(-r*r*.38);
	ALPHA=(.03+.97*thrust)*pow(1.-t,.92)*(1.-smoothstep(.78,.99,abs(x)));
}
