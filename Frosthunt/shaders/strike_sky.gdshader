shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform sampler2D field:repeat_enable, filter_linear_mipmap;
uniform float flight;
varying vec3 ray;

void vertex(){
	// Reverse Z puts the backdrop on the far plane, behind the airframe.
	POSITION=vec4(VERTEX.xy,CLIP_SPACE_FAR+.00001,1.);
	vec4 view=INV_PROJECTION_MATRIX*vec4(VERTEX.xy,1.,1.);
	ray=mat3(INV_VIEW_MATRIX)*view.xyz;
}

float mass(vec2 p){
	return .56*texture(field,p).r+.29*texture(field,p*2.13).g+.15*texture(field,p*4.74).b;
}

void fragment(){
	vec3 d=normalize(ray);
	vec3 sun=normalize(vec3(-.6,.55,-.58));
	float mu=clamp(dot(d,sun),0.,1.);
	float h=abs(d.y);
	bool upper=d.y>0.;
	vec3 horizon=mix(vec3(.72,.8,.87),vec3(1.,.88,.71),pow(mu,4.));
	vec3 zenith=upper?vec3(.105,.265,.456):vec3(.255,.365,.455);
	vec3 sky=mix(horizon,zenith,1.-exp(-2.4*h));
	vec3 gold=vec3(1.,.79,.52);
	sky+=gold*(.25*pow(mu,7.)+.44*pow(mu,60.));
	// Wind shears the thin cirrus above the denser cloud banks.
	vec2 wind=CAMERA_POSITION_WORLD.xz-vec2(13.,-4.)*flight;
	vec2 slope=d.xz/sqrt(h*h+.004);
	if(upper){
		vec2 q=(slope+.00014*wind)*vec2(.207,.85);
		float streak=mass(q+texture(field,q*.57).gb*.136)+.15*(mass(q*6.)-.5);
		sky=mix(sky,vec3(.98,.974,.946),.23*smoothstep(.42,.78,streak)*smoothstep(.04,.28,h));
	}
	sky+=vec3(1.,.9,.73)*(.72*pow(mu,820.)+1.6*smoothstep(.99983,.99993,mu));
	// Sample successive slices through the layer. The lower deck is continuous.
	vec2 drift=wind*(upper?.000089:.00024);
	vec2 base=slope*(upper?.264:.343)+drift;
	vec2 step_uv=slope*(upper?.021:.036);
	vec3 seed=fract(FRAGCOORD.xyx*vec3(.1031,.1030,.0973));
	seed+=dot(seed,seed.yzx+33.33);
	float jitter=fract((seed.x+seed.y)*seed.z);
	float transmission=1.;
	vec3 scatter=vec3(0.);
	for(int i=0;i<12;i++){
		float z=(float(i)+.25+.5*jitter)/12.;
		vec2 p=base+step_uv*z;
		vec2 warp=texture(field,p*1.57+z*.023).gb-.5;
		p+=warp*.036;
		float body=mass(p);
		float detail=(texture(field,10.76*p+warp*.04).r-.5)*.167+(texture(field,27.8*p).b-.5)*.097+(texture(field,78.8*p).g-.5)*.047;
		float profile=pow(abs(z*2.-1.),2.);
		float thickness=body+detail-profile*.26-(upper?.524:.336);
		float extinction=smoothstep(-.016,.112,thickness)*.68;
		float shadow=mass(p+sun.xz*.026);
		float light=clamp((upper?.33:.88)+1.63*(body-shadow)+1.88*detail-1.22*thickness+(upper?.52:-.65)*z,0.,1.);
		vec3 cloud=mix(vec3(.285,.383,.49),vec3(1.,.961,.88),light);
		cloud+=gold*pow(mu,12.)*(.15+.78*exp(-max(0.,thickness)*19.));
		scatter+=transmission*extinction*cloud;
		transmission*=1.-extinction;
		if(transmission<.008){break;}
	}
	vec3 color=mix(sky,sky*transmission+scatter,smoothstep(.015,.19,h));
	color+=vec3(1.,.855,.668)*.29*pow(mu,190.)*(.16+.84*transmission);
	ALBEDO=color+(jitter-.5)/255.;
}
