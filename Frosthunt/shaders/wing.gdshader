shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
uniform bool canopy=false;
uniform bool door=false;
uniform bool hardware=false;
uniform bool casing=false;

varying vec3 local;
varying vec3 world;
float hash(vec2 p){
	return fract(sin(dot(p,vec2(37.12,91.47)))*4192.41);
}
void vertex(){
	local=VERTEX;
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
float line(float d,float width){
	float aa=max(.0005,fwidth(d));
	return 1.-smoothstep(width-aa*.5,width+aa*.5,abs(d));
}
void fragment(){
	vec2 p=vec2(abs(local.x),local.z);
	if(!door && !hardware && !casing && local.y<0. && p.x<2.45 && abs(p.y)<4.6){discard;}
	vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 v=normalize(CAMERA_POSITION_WORLD-world);
	n*=sign(dot(n,v));
	vec2 grid=door?vec2(p.x*.55,p.y*.77):vec2(p.x*.38,(p.y-.88*p.x)*.48);
	vec2 cell=fract(grid);
	vec2 d=min(cell,1.-cell);
	float detail=1.-smoothstep(.025,.18,length(fwidth(grid)));
	float seam=max(line(d.x,.004),line(d.y,.004));
	float bolts=line(d.x-.023,.004)*line(fract(grid.y*14.)-.5,.063);
	float stripe=line(p.y+12.-p.x*.89-.45,.082);
	float tile=hash(floor(grid));
	float finish=(.91+.14*tile)*(1.-detail*(seam*.55+bolts*.58));
	if(!door){finish+=stripe*.33;}
	float sun=max(0.,dot(n,normalize(vec3(-.47,.71,.54))));
	float rim=pow(1.-max(0.,dot(v,n)),3.);
	vec3 paint=mix(vec3(.042,.054,.069),vec3(.095,.118,.145),.5+.5*n.y);
	vec3 reflection=reflect(-v,n);
	float glint=pow(max(0.,dot(reflection,normalize(vec3(-.47,.71,.54)))),22.);
	float grain=hash(floor(local.xz*180.+local.y*70.))-.5;
	float facing=smoothstep(-.35,.6,reflection.y);
	ALBEDO=paint*finish*(.94+sun*.96)+rim*vec3(.19,.24,.31)+vec3(.24,.22,.18)*glint+facing*.048+grain*.012;
	if(!hardware && !door && !casing){
		// Satin graphite composite with inset access hatches and service paint.
		vec3 light=normalize(vec3(-.6,.55,-.58));
		float sheen=pow(max(0.,dot(reflection,light)),9.);
		float edge=p.y+12.-p.x*.89;
		float hatch=max(abs(p.x-2.55)-.33,abs(p.y+3.48)-1.45);
		float walkway=max(max(7.25-p.x,p.x-16.5),max(1.44-edge,p.y-.64*p.x+2.36));
		float saddle=max(abs(p.x)-1.48,max(-p.y-4.63,p.y-2.28+.44*p.x));
		float mask=max(line(walkway,.047),max(.86*line(saddle,.038),.76*line(hatch,.025)));
		float stencil=line(p.x-7.57,.084)*line(p.y-1.,.48)+line(edge-1.85,.083)*line(p.x-9.,.68);
		float luminance=.81+.35*max(0.,dot(light,n))+.45*facing;
		ALBEDO*=mix(.61,1.,smoothstep(.45,.58,edge+grain*.023));
		ALBEDO+=vec3(.11,.15,.21)*(sheen+.32*pow(rim,.48))+.04*sun;
		ALBEDO*=1.-.29*line(hatch+.08,.027);
		if(local.y>0.){
			ALBEDO=mix(ALBEDO,vec3(.62,.66,.68)*luminance,clamp(.78*mask+stencil,0.,1.));
			float lamp=length(p-vec2(24.,10.25));
			ALBEDO+=(local.x<0.?vec3(.14,.87,.64):vec3(1.,.12,.034))*exp(-8.*lamp);
		}
		if(canopy){
			vec3 sky=mix(vec3(.21,.31,.44),vec3(.055,.142,.243),smoothstep(0.,.7,reflection.y));
			ALBEDO=vec3(.017,.035,.065)+sky*(.36+rim)+vec3(.83,.94,1.)*pow(sheen,5.);
			ALBEDO*=1.-.84*max(line(p.x-.96,.041),line(p.y+6.68,.059));
		}
	}
	if(hardware){
		ALBEDO=vec3(.22,.26,.31)*(.34+.78*abs(n.x)+.42*n.y)+rim*.18+grain*.04;
	}
	if(casing){
		vec3 axis=normalize(MODEL_MATRIX[1].xyz);
		vec3 side=normalize(MODEL_MATRIX[0].xyz);
		vec3 front=normalize(MODEL_MATRIX[2].xyz);
		vec3 normal=normalize(NORMAL);
		vec3 mat_normal=normalize(mat3(INV_VIEW_MATRIX)*normal);
		float key=max(0.,dot(mat_normal,normalize(front-.69*side-.55*axis)));
		float gloss=pow(max(0.,dot(mat_normal,normalize(front-.42*side))),30.);
		float fill=pow(max(0.,dot(mat_normal,normalize(front+.97*side))),15.);
		float y=local.y;
		vec3 coat=mix(vec3(.26,.29,.29),vec3(.12,.15,.17),smoothstep(1.25,1.3,abs(y)));
		float bands=max(line(y+.98,.059),line(y+1.10,.015));
		coat=mix(coat,vec3(.86,.57,.14),bands);
		float joints=max(line(y+.39,.007),line(y-.26,.007));
		float studs=line(fract(atan(local.z,local.x)*6.)-.5,.057)*line(y+.43,.015);
		coat*=1.-.64*max(joints,studs);
		ALBEDO=coat*(.33+key*.96)+vec3(.17,.23,.29)*gloss+vec3(.28,.16,.06)*fill+grain*.037;
	}
}
