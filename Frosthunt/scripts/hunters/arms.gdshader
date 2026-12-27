shader_type spatial;
render_mode unshaded;
uniform sampler2D outfit : source_color, filter_linear_mipmap, repeat_disable;
uniform bool bare;
uniform bool handheld;
uniform int part;
varying vec3 local;
varying float shade;

void vertex(){
	local=VERTEX;
	shade=.84+.29*NORMAL.y-.12*NORMAL.x+.09*NORMAL.z;
}

// Tiles match art/hunters/paint.py. Leave a border for bilinear filtering.
vec3 swatch(vec2 tile, vec2 coords){
	return texture(outfit,(tile+clamp(coords,.025,.975))*.25).rgb;
}

void fragment(){
	vec3 paint;
	if(part==0){
		// Weapon sleeves stretch along local Z from wrist to elbow.
		vec2 sleeve=handheld ? UV : vec2(.5+local.x*4.9,1.-local.z*1.65);
		paint=swatch(bare ? vec2(3,2) : vec2(1,2),sleeve);
		if(sleeve.y>.89){
			paint=swatch(vec2(1,3),vec2(sleeve.x,.04+(1.-sleeve.y)*1.6));
		}
	}else{
		vec2 leather=.5+.49*sin(vec2(local.x+.63*local.y,local.z-.42*local.y)*31.);
		paint=swatch(vec2(1,3),vec2(.05+.28*leather.x,.32+.64*leather.y));
		if(part==2){paint*=1.36;}
		if(part==3){paint=swatch(vec2(1,3),vec2(.49,.12));}
	}
	ALBEDO=paint*shade;
}
