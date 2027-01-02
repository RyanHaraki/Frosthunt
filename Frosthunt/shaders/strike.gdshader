shader_type spatial;
render_mode unshaded, cull_back, depth_draw_never, fog_disabled;
uniform sampler2D field:repeat_enable, filter_linear_mipmap;
#include "res://shaders/terrain_height.gdshaderinc"
uniform bool follow_ground=false;
uniform vec3 roll_axis=vec3(0.,0.,1.);
varying vec3 surface;
uniform vec2 offset;
uniform float age;
uniform vec3 trail;
uniform int kind;
uniform float opacity=1.0;

// Cull shell backs before shading. Wind the ground, trails and veil toward
// the camera and mirror their UVs in fragment() to preserve the noise pattern.
void vertex(){
	vec3 center=MODELVIEW_MATRIX[3].xyz;
	vec2 size=vec2(length(MODEL_MATRIX[0].xyz),length(MODEL_MATRIX[1].xyz));
	POSITION=PROJECTION_MATRIX*vec4(center+vec3(VERTEX.xy*size,0.),1.);
	if(kind<=2){
		// Carry the texture around the moving shell as gas rolls over the crown.
		float angle=-age*(.36+.38*offset.x);
		surface=NORMAL*cos(angle)+cross(roll_axis,NORMAL)*sin(angle)
			+roll_axis*dot(roll_axis,NORMAL)*(1.-cos(angle));
		float swell=textureLod(field,offset+surface.xy*.12+surface.z*.077,1.).g-.5;
		POSITION=PROJECTION_MATRIX*MODELVIEW_MATRIX*vec4(VERTEX*(1.+.52*swell),1.);
	}else if(kind==3){
		vec3 point=(MODEL_MATRIX*vec4(VERTEX.x,0.,-VERTEX.y,1.)).xyz;
		if(follow_ground){point.y=height_at(point.xz)+1.45;}
		POSITION=PROJECTION_MATRIX*VIEW_MATRIX*vec4(point,1.);
	}else if(kind==6){
		vec3 ray=(VIEW_MATRIX*vec4(trail,0.)).xyz;
		vec2 axis=ray.xy;
		vec2 across=vec2(axis.y,-axis.x)/max(.001,length(axis));
		POSITION=PROJECTION_MATRIX*vec4(center+ray*VERTEX.y+vec3(across*size.x*VERTEX.x,0.),1.);
	}else if(kind==4){
		POSITION=vec4(VERTEX.xy*vec2(2.,-2.),1.,1.);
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
	if(kind<=2){
		p=normalize(NORMAL).xy*vec2(1.,-1.);
	}
	float r2=dot(p,p);
	if(kind==3){
		p.y=-p.y;
		float edge=length(p)+.035*(texture(field,p*.37).r-.5);
		if(edge<.77||edge>.966){discard;}
		float crest=smoothstep(.77,.94,edge)*(1.-smoothstep(.94,.966,edge));
		ALBEDO=vec3(1.,.87,.68);
		ALPHA=.49*crest*(1.-smoothstep(.68,1.9,age));
	}else if(kind==4){
		p.y=-p.y;
		vec2 uv=p*vec2(.29,.18)*(1.-.07*age)+vec2(age*.048,age*.031);
		float haze=billow(uv);
		ALBEDO=mix(vec3(.19,.15,.128),vec3(.65,.58,.49),haze-.11*p.y);
		ALPHA=opacity*(.84+.15*haze);
	}else if(kind==5){
		ALBEDO=vec3(1.,.57,.17);
		ALPHA=.43*pow(max(0.,1.-r2),3.)*(1.-smoothstep(.4,3.8,age));
	}else if(kind==6){
		p.x=-p.x;
		float h=1.-UV.y;
		float n=billow(offset+vec2(.14*p.x,.81*h-.07*age));
		float band=1.-smoothstep(.14,.96,abs(p.x)+.67*h+(n-.5)*1.5);
		float taper=1.-smoothstep(.56,1.,h+.48*(n-.5));
		ALBEDO=mix(vec3(.095,.056,.037),vec3(.57,.42,.28),n+.2*h);
		ALBEDO+=vec3(1.,.4,.08)*(1.-h)*exp(-1.15*age);
		ALPHA=band*taper*(1.-smoothstep(.68,1.,abs(p.x)))*(1.-smoothstep(1.,4.2,age));
	}else{
		if(r2>1.){discard;}
		vec2 uv=offset+p*.32+vec2(.023*(offset.x-.5),.038)*age;
		// The broad lobes roll more slowly than the wisps at their edges.
		vec2 flow=p;
		if(kind<=2){

			vec3 distortion=texture(field,offset+surface.yz*.41).rgb-.5;
			vec3 q=surface+.33*distortion;
			flow=vec2(q.x+.48*q.z,-q.y+.31*q.z);
			uv=offset+flow*(.23+.12*offset.y)+vec2(.012,-.019)*age;
		}
		float lobe=texture(field,offset+flow*.13+vec2(0.,age*.019)).g-.5;
		uv+=flow*lobe*.09;
		float n=billow(uv)+.32*lobe;
		if(kind<=2){
			float folds=texture(field,offset+surface.zy*.51+vec2(.024*age,surface.x*.21)).r;
			float eddies=billow(offset.yx+surface.xz*.52+surface.y*.28+vec2(-age*.028,.03*age));
			n=.5+1.28*(n-.5)+.84*(eddies-.5)+.39*(folds-.5);
		}
		float density=.68-r2+(n-.5)*1.64;
		if(kind<=1){
			// Smaller convection cells break up each rolling silhouette.
			vec2 cell=surface.xy*.77+surface.z*vec2(.34,-.77)+offset;
			cell+=.085*texture(field,cell*.65+age*.021).bg;
			float detail=billow(cell+vec2(0.,-.037)*age)-.5;
			density+=detail*1.45;
			n+=detail*.76;
		}
		if(density<=-.17){discard;}
		float coverage=smoothstep(-.17,.34,density)*(1.-smoothstep(.52,1.,r2));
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
			float volume=sqrt(max(0.,1.-r2));
			float shadow=smoothstep(.36,.8,billow(uv+vec2(-.044,-.071)));
			float sun=clamp(.41-.4*p.y-.23*p.x+ridge*.77+(n-.5)*.36+.19*volume-.27*shadow,0.,1.);
			vec3 smoke=mix(vec3(.044,.032,.03),vec3(.72,.66,.57),sun);
			float heat=1.38-.48*age+(n-.5)*2.13+.58*p.y-.58*r2+.67*(offset.y-.5)+.28*volume;
			if(kind==1){heat-=.73;}
			vec3 flame=mix(vec3(.53,.054,.01),vec3(1.,.51,.09),smoothstep(-.21,.39,heat));
			flame=mix(flame,vec3(1.,.98,.79),smoothstep(.3,1.23,heat));
			smoke+=vec3(.34,.085,.012)*smoothstep(-.96,.03,heat);
			ALBEDO=mix(smoke,flame,smoothstep(-.27,.14,heat));
			ALPHA=coverage*.89*(1.-smoothstep(4.7+offset.x,kind==1?10.3:11.,age));
		}
	}
}
