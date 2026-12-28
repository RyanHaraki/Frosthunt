shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform sampler2D noise_tex : repeat_enable,filter_linear_mipmap;
varying vec3 p;
void vertex(){
 if(UV2.y>0.){
  float t=fract(TIME*(1.05+.68*UV2.y)+UV2.x);
  float angle=UV2.x*97.;
  VERTEX.xz+=vec2(cos(angle),sin(angle))*t*2.8;
  VERTEX.y+=4.8*t*(1.-t)*UV2.y;
  vec2 size=vec2(.018,.026+.064*abs(t-.5))*(.65+UV2.y);
  VERTEX+=mat3(INV_VIEW_MATRIX)*vec3((UV*2.-1.)*size,0.);
 }
 p=VERTEX;
}
void fragment(){
 vec2 a=vec2(p.x+.72*p.z,p.y);
 float billow=texture(noise_tex,a*.48+vec2(-.057,.13)*TIME).r;
 float curl=texture(noise_tex,a*1.2+vec2(.036,.245)*TIME+billow*.18).g;
 float dust=texture(noise_tex,a*3.2+vec2(.13,.48)*TIME+curl*.23).r;
 float edge=length(vec2(UV.x*2.-1.,UV.y-1.));
 float mask=1.-smoothstep(.03,1.,edge+.53*(.5-billow)+.35*(.5-curl));
 if(UV2.y>0.)mask=1.4*(1.-smoothstep(.25,1.,length(UV*2.-1.)));
 ALBEDO=vec3(.71,.84,.83);
 ALPHA=(1.-smoothstep(45.,110.,length(VERTEX)))*mask*(.08+.35*curl+.17*dust)*smoothstep(.0,.38,p.y+.11)*smoothstep(.15,1.6,length(VERTEX));
}
