shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
uniform sampler2D field:repeat_enable, filter_linear_mipmap;
uniform vec2 offset;
uniform float age;
uniform vec3 trail;
uniform int kind;
uniform float opacity=1.0;

void vertex(){
	vec3 center=MODELVIEW_MATRIX[3].xyz;
	vec2 size=vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
	POSITION=PROJECTION_MATRIX*vec4(center+vec3(VERTEX.xy*size,0.),1.);
	if(kind==3){
		POSITION=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX.x,0.,VERTEX.y,1.);
	}else if(kind==6){
		vec2 axis=(VIEW_MATRIX*vec4(trail,0.)).xy;
		vec2 across=vec2(-axis.y,axis.x)/max(.001,length(axis));
		POSITION=PROJECTION_MATRIX*vec4(center+vec3(axis*VERTEX.y+across*size.x*VERTEX.x,0.),1.);
	}else if(kind==4){
		POSITION=vec4(VERTEX.xy*2.,1.,1.);
	}
}

// Warp successive octaves to break up the contour as hot gases rise.
float billow(vec2 uv){
	vec3 eddy=texture(field,uv).rgb-.5;
	uv+=eddy.gb*.038;
	float n=texture(field,uv*1.83).r*.45+texture(field,uv*4.37).g*.27;
	n+=texture(field,uv*10.7).b*.16+texture(field,uv*25.3).r*.08;
	return n+texture(field,uv*53.).g*.04;
}

void fragment(){
	vec2 p=UV*2.-1.;
	float r2=dot(p,p);
	if(kind==3){
		float edge=length(p)+.035*(texture(field,p*.37).r-.5);
		float crest=smoothstep(.77,.94,edge)*(1.-smoothstep(.94,.966,edge));
		ALBEDO=vec3(1.,.87,.68);
		ALPHA=.49*crest*(1.-smoothstep(.68,1.9,age));
	}else if(kind==4){
		vec2 uv=p*vec2(.29,.18)*(1.-.07*age)+vec2(age*.048,age*.031);
		float haze=billow(uv);
		ALBEDO=mix(vec3(.19,.15,.128),vec3(.65,.58,.49),haze-.11*p.y);
		ALPHA=opacity*(.84+.15*haze);
	}else if(kind==5){
		ALBEDO=vec3(1.,.57,.17);
		ALPHA=.43*pow(max(0.,1.-r2),3.)*(1.-smoothstep(.4,3.8,age));
	}else if(kind==6){
		float h=1.-UV.y;
		float n=billow(offset+vec2(.14*p.x,.81*h-.07*age));
		float band=1.-smoothstep(.14,.96,abs(p.x)+.67*h+(n-.5)*1.5);
		float taper=1.-smoothstep(.56,1.,h+.48*(n-.5));
		ALBEDO=mix(vec3(.095,.056,.037),vec3(.57,.42,.28),n+.2*h);
		ALBEDO+=vec3(1.,.4,.08)*(1.-h)*exp(-1.15*age);
		ALPHA=band*taper*(1.-smoothstep(1.,4.2,age));
	}else{
		if(r2>1.){discard;}
		vec2 uv=offset+p*.32+vec2(.023*(offset.x-.5),.038)*age;
		// The broad lobes roll more slowly than the wisps at their edges.
		float lobe=texture(field,offset+vec2(p.x*.13,p.y*.13+age*.019)).g-.5;
		uv+=p*lobe*.09;
		float n=billow(uv)+.32*lobe;
		float density=.62-r2+(n-.5)*1.38;
		float coverage=smoothstep(-.17,.34,density)*(1.-smoothstep(.76,1.,r2));
		if(kind==7){
			float flame=smoothstep(.41,.78,n+.44*p.y-.18*r2+.08*sin(age*11.+offset.x*31.));
			vec3 soot=mix(vec3(.09,.063,.052),vec3(.34,.29,.27),n-.2*p.y);
			ALBEDO=mix(soot,vec3(1.,.14+.31*flame,.025),flame);
			ALPHA=coverage*(.19+.77*flame)*smoothstep(1.,2.4,age)*(1.-smoothstep(7.+offset.y,11.,age));
		}else if(kind==2){
			float fade=1.-smoothstep(4.4,7.7,age);
			vec3 earth=mix(vec3(.17,.13,.11),vec3(.76,.69,.59),n-.28*p.y);
			ALBEDO=mix(earth,vec3(1.,.88,.67),.31*exp(-age));
			ALPHA=coverage*.73*fade;
		}else{
			float ridge=n-billow(uv+vec2(-.018,-.027));
			float volume=1.-smoothstep(.12,.94,r2);
			float shadow=smoothstep(.36,.8,billow(uv+vec2(-.044,-.071)));
			float sun=clamp(.41-.4*p.y-.23*p.x+ridge*.77+(n-.5)*.36+.19*volume-.27*shadow,0.,1.);
			vec3 smoke=mix(vec3(.044,.032,.03),vec3(.72,.66,.57),sun);
			float heat=1.38-.48*age+(n-.5)*2.13+.58*p.y-.58*r2+.67*(offset.y-.5)+.28*volume;
			if(kind==1){heat-=.73;}
			vec3 flame=mix(vec3(.53,.054,.01),vec3(1.,.51,.09),smoothstep(-.21,.39,heat));
			flame=mix(flame,vec3(1.,.98,.79),smoothstep(.3,1.23,heat));
			smoke+=vec3(.34,.085,.012)*smoothstep(-.96,.03,heat);
			ALBEDO=mix(smoke,flame,smoothstep(-.27,.14,heat));
			ALPHA=coverage*(1.-smoothstep(5.2+offset.x,kind==1?8.8:9.,age));
		}
	}
}
