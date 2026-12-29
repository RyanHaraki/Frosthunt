shader_type canvas_item;
render_mode unshaded;
uniform sampler2D atlas : source_color, filter_linear, repeat_disable;
uniform sampler2D relief : filter_linear, repeat_disable;
uniform vec4 chart;
uniform bool island;
varying vec2 px;

void vertex(){
 px=VERTEX;
}

void fragment(){
 // Sample the unobstructed side rail on both sides of the screen.
 if(px.x<284. && px.y>134. && px.y<583.){
  float rail=smoothstep(134.,202.,px.y)*(1.-smoothstep(574.,583.,px.y));
  COLOR=mix(COLOR,texture(TEXTURE,vec2(1454.*TEXTURE_PIXEL_SIZE.x-UV.x,UV.y)),rail);
 }
 vec2 q=abs(px-vec2(640.,360.));
 // Recessed glass with clipped corners inside the physical frame.
 if(q.x<356. && q.y<266. && q.x+q.y<600.){
  vec2 uv=(px-chart.xy)/chart.zw;
  vec3 sea=vec3(.075,.175,.171);
  vec3 ink=sea;
  if(all(greaterThanEqual(uv,vec2(0.))) && all(lessThanEqual(uv,vec2(1.)))){
   vec3 base=texture(atlas,uv).rgb;
   float h=texture(relief,(uv*1024.+.5)/1025.).r;
   float shore=smoothstep(19.6,20.4,h);
   vec3 land=base*vec3(1.18,1.09,.9);
   float spacing=10.;
   float contour=abs(fract(h/spacing+.5)-.5);
   float width=clamp(fwidth(h)/spacing,.018,.28);
   land*=1.-.21*(1.-smoothstep(.0,width,contour))*smoothstep(.03,.3,fwidth(h));
   ink=mix(island?sea:base*vec3(.52,.76,.8),land,shore);
   if(!island){
    vec2 border=min(uv,1.-uv)*chart.zw;
    ink=mix(vec3(.69,.59,.38),ink,smoothstep(0.,1.4,min(border.x,border.y)));
   }
  }
  vec2 grid=abs(fract((px-chart.xy)/42.+.5)-.5);
  float lines=1.-smoothstep(.0,.023,min(grid.x,grid.y));
  ink=mix(ink,vec3(.96,.89,.7),lines*.13);
  float grain=fract(52.982*fract(dot(floor(px),vec2(.06711,.005837))));
  ink+=.03*(grain-.5);
  float rim=min(356.-q.x,min(266.-q.y,(600.-q.x-q.y)*.707));
  COLOR=vec4(ink*mix(.47,1.,smoothstep(0.,16.,rim)),1.);
 }
}
