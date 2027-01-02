shader_type spatial;
render_mode unshaded, cull_disabled;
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
	vec3 n=normalize(cross(dFdx(world),dFdy(world)));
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
