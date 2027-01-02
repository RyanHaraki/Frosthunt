shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;
uniform sampler2D field : repeat_enable, filter_linear_mipmap;
uniform float age;
uniform bool bow=false;
varying vec2 world;

void vertex(){
 // Raise the pressure wave so a swimmer can see it almost edge on.
 if(bow){
  float gap=length(UV*2.-1.)-(.2+.71*age);
  float height=.18*(1.-smoothstep(.0,.18,abs(gap)));
  VERTEX.y+=height*smoothstep(0.,.14,age)*(1.-smoothstep(.28,.87,age));
 }
 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}

void fragment(){
 vec2 p=UV*2.-1.;
 vec2 noise=texture(field,world*.95+TIME*vec2(.07,.04)).rg;
 float radius=length(p)+.14*(noise.x-.5);
 float gap=radius-(.2+.71*age);
 float crest=1.-smoothstep(.012,.062,abs(gap));
 float trough=1.-smoothstep(.025,.08,abs(gap+.07));
 float broken=smoothstep(.26,.75,noise.y);
 ALBEDO=mix(vec3(.012,.043,.04),vec3(.49,.63,.61),crest);
 if(bow){
  crest=1.-smoothstep(.025,.125,abs(gap));
  ALBEDO=mix(vec3(.027,.105,.095),vec3(.72,.86,.79),crest*broken);
 }
 ALPHA=(.29*crest*broken+.16*trough)*smoothstep(0.,.1,age)*(1.-smoothstep(.23,1.,age));
 if(bow) ALPHA=min(1.,ALPHA*3.6);
}
