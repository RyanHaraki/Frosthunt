shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform sampler2D atlas : repeat_disable,filter_linear;
uniform sampler2D depth : hint_depth_texture,repeat_disable,filter_nearest;
varying vec2 puff_uv;
varying float opacity;
varying float height;
varying vec3 tint;

void vertex(){
 vec4 seed=COLOR;
 bool drop=UV2.x<.5;
 bool impact=UV2.x>1.5;
 float upper=step(5.,VERTEX.y);
 float dist=length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz);
 // Retire droplets first. Collapse the quad before rasterization.
 float end=drop ? mix(13.,42.,seed.w) : mix(36.,109.,seed.w);
 float lod=1.-smoothstep(end*.64,end,dist);
 float life=drop ? .58+.31*seed.x : 1.48*(.76+.48*seed.x);
 float age=fract(TIME/life+UV2.y);
 float angle=seed.y*6.283185;
 vec2 corner=UV*2.-1.;
 vec2 offset;
 // Each puff expands from a single atlas frame.
 puff_uv=(floor(seed.xy*vec2(7.99,3.99))+UV)/vec2(8.,4.);
 if(impact){
  float pulse=sin(TIME*(3.+seed.z*2.)+angle);
  VERTEX.y+=.14+.09*pulse;
  offset=corner*vec2(1.25,1.01+.44*seed.x+.18*pulse);
  opacity=lod;
 }else if(drop){
  VERTEX.xz+=vec2(cos(angle),sin(angle))*age*(1.+1.8*seed.x);
  VERTEX.y+=(3.+3.*seed.z)*age*(1.-age);
  offset=corner*vec2(.022,.026)*(.6+seed.z);
  opacity=.9*lod*(1.-smoothstep(.6,1.,age));
 }else{
  float scale=mix(1.,.55,upper);
  vec2 drift=vec2(cos(angle),.72+.66*sin(angle));
  VERTEX.xz+=scale*drift*age*(1.5+seed.x);
  VERTEX.y+=scale*(.07+age*(.57+1.25*seed.w));
  float size=scale*(.8+.45*seed.z)*(.64+1.22*age);
  offset=corner*size*vec2(1.11,.94);
  opacity=lod*smoothstep(0.,.12,age)*(1.-smoothstep(.31,1.,age));
 }
 if(!impact)opacity*=smoothstep(.65,2.2,dist);
 // Limit near-camera coverage as a cloud crosses the player.
 if(!drop && !impact)offset*=smoothstep(.55,3.8,dist);
 // The east wall and underside of the ledge shade the pool.
 float sun=smoothstep(-.8,4.,VERTEX.z+upper*8.)*(1.-smoothstep(-2.,5.,VERTEX.x));
 tint=mix(vec3(.53,.64,.65),vec3(.96,.99,1.),sun);
 VERTEX+=mat3(INV_VIEW_MATRIX)*vec3(offset*step(.001,opacity),0.);
 height=VERTEX.y-9.12*upper;
}

void fragment(){
 bool drop=UV2.x<.5;
 float r=length(UV*2.-1.);
 float light=1.;
 float mask=1.-smoothstep(.12,1.,r);
 if(!drop){
  float puff=texture(atlas,puff_uv).r;
  if(UV2.x>1.5){
   mask=1.-smoothstep(.23,.87,r+.22*(.4-puff));
   mask*=.74+.26*puff;
   light=.74+.23*puff;
  }else{
   mask=(1.-smoothstep(.14,.88,r))*(.25+.75*puff);
  }
 }
 // Compatibility uses OpenGL NDC. The transparent lagoon does not write
 // depth, so also fade at the local water level of each impact.
 float z=textureLod(depth,SCREEN_UV,0.).r;
 vec4 hit=INV_PROJECTION_MATRIX*vec4(vec3(SCREEN_UV,z)*2.-1.,1.);
 float gap=VERTEX.z-hit.z/hit.w;
 float soft=smoothstep(0.,drop ? .08 : .65,gap);
 soft*=smoothstep(0.,drop ? .08 : (UV2.x>1.5 ? .06 : .28),height)*smoothstep(.24,1.65,-VERTEX.z);
 ALBEDO=tint*light;
 ALPHA=opacity*mask*soft;
}
