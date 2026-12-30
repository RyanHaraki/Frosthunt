// Match the terrain triangle diagonal and interpolation in valley.h().
uniform float cell_size=3.90625;
uniform sampler2D relief : filter_nearest,repeat_disable;
float height_at(vec2 p){
 vec2 uv=clamp(p/cell_size+512.,vec2(0.),vec2(1023.999));
 ivec2 i=ivec2(floor(uv));
 vec2 f=fract(uv);
 float b=texelFetch(relief,i+ivec2(1,0),0).r;
 float c=texelFetch(relief,i+ivec2(0,1),0).r;
 if(f.x+f.y<1.)return texelFetch(relief,i,0).r*(1.-f.x-f.y)+b*f.x+c*f.y;
 return texelFetch(relief,i+ivec2(1),0).r*(f.x+f.y-1.)+b*(1.-f.y)+c*(1.-f.x);
}
