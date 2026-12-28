shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform sampler2D atlas : repeat_disable,filter_linear;
uniform sampler2D depth : hint_depth_texture,repeat_disable,filter_nearest;
varying vec4 tiles;
varying float blend;
vec2 tile(float f,vec2 uv){
 return (vec2(mod(f,8.),floor(f/8.))+uv)/vec2(8.,4.);
}
varying float opacity;
varying float height;
varying vec3 tint;

void vertex(){
 vec4 seed=COLOR;
 bool drop=UV2.x<.5;
 bool high=UV2.x>1.5;
 float upper=step(5.,VERTEX.y);
 float dist=length((MODELVIEW_MATRIX*vec4(VERTEX,1.)).xyz);
 // Retire droplets first. Collapse the quad before rasterization.
 float end=drop ? mix(13.,42.,seed.w) : mix(36.,109.,seed.w);
 float lod=1.-smoothstep(end*.64,end,dist);
 float life=drop ? .58+.31*seed.x : (high ? 3.1 : 1.85)*(.76+.48*seed.x);
 float age=fract(TIME/life+UV2.y);
 float angle=seed.y*6.283185;
 vec2 corner=UV*2.-1.;
 vec2 offset;
 float frame=age*31.;
 if(drop){
  VERTEX.xz+=vec2(cos(angle),sin(angle))*age*(1.+1.8*seed.x);
  VERTEX.y+=(3.+3.*seed.z)*age*(1.-age);
  offset=corner*vec2(.014,.025+.04*abs(age-.5))*(.6+seed.z);
  opacity=.79*lod;
 }else{
  float rise=high ? 2.1+seed.y*2.5 : .45+.75*seed.y;
  float spread=high ? 1.45 : 2.3+seed.x*2.2;
  float scale=mix(1.,.57,upper);
  vec2 drift=vec2(cos(angle),sin(angle)*.72+.71)*spread;
  VERTEX.xz+=scale*age*(drift+vec2(.55*life*age,0.));
  VERTEX.y+=scale*(.14+rise*age);
  float turn=(seed.z-.5)*(1.3+1.8*age);
  float size=scale*(.74+.51*seed.z)*(1.12+1.94*age);
  offset=mat2(vec2(cos(turn),sin(turn)),vec2(-sin(turn),cos(turn)))*corner;
  offset*=size*(high ? vec2(.97,1.26) : vec2(1.38,.86));
  if(seed.y<.5)UV.x=1.-UV.x;
  opacity=lod*smoothstep(0.,.14,age)*(1.-smoothstep(.51,1.,age))*(high ? .74 : .94);
 }
 float k=floor(frame);
 tiles=vec4(tile(k,UV),tile(min(k+1.,31.),UV));
 blend=fract(frame);
 opacity*=smoothstep(.65,2.2,dist);
 // Limit near-camera coverage as a cloud crosses the player.
 if(!drop)offset*=smoothstep(.55,3.8,dist);
 // The east wall and underside of the ledge shade the pool.
 float sun=smoothstep(-.8,4.,VERTEX.z+upper*8.)*(1.-smoothstep(-2.,5.,VERTEX.x));
 tint=mix(vec3(.39,.49,.48),vec3(.81,.87,.87),sun);
 VERTEX+=mat3(INV_VIEW_MATRIX)*vec3(offset*step(.001,opacity),0.);
 height=VERTEX.y-9.12*upper;
}

void fragment(){
 float mask;
 bool drop=UV2.x<.5;
 if(drop){
  mask=1.-smoothstep(.18,1.,length(UV*2.-1.));
 }else{
  mask=mix(texture(atlas,tiles.xy).r,texture(atlas,tiles.zw).r,blend);
  // Thicken the low mist without adding sprites or flattening its edges.
  mask+=mask*(1.-mask)*(UV2.x<1.5 ? 1. : .55);
 }
 // Compatibility uses OpenGL NDC. The transparent lagoon does not write
 // depth, so also fade at the local water level of each impact.
 float z=textureLod(depth,SCREEN_UV,0.).r;
 vec4 hit=INV_PROJECTION_MATRIX*vec4(vec3(SCREEN_UV,z)*2.-1.,1.);
 float gap=VERTEX.z-hit.z/hit.w;
 float soft=smoothstep(0.,drop ? .08 : .65,gap);
 soft*=smoothstep(0.,drop ? .08 : .28,height)*smoothstep(.24,1.65,-VERTEX.z);
 ALBEDO=tint;
 ALPHA=opacity*mask*soft;
}
