uniform sampler2D alpine : source_color,filter_linear_mipmap,repeat_disable;
// Mirror at the two poles of the panorama. Lake and sky use the same bearing.
vec3 alpine_view(vec3 ray){
 float bearing=atan(ray.x,ray.z)/3.141593;
 float u=abs(fract(bearing+.37)*2.-1.);
 float v=.644-ray.y*1.31;
 return textureLod(alpine,vec2(u,v),0.).rgb;
}

vec3 winter_horizon(vec3 ray,vec2 weather){
 vec3 peaks=alpine_view(ray);
 float storm=weather.x;
 float evening=weather.y;
 vec3 sky=mix(peaks,vec3(.24,.29,.38)*(.55+.55*peaks.g),storm*.67);
 sky*=mix(vec3(1.),vec3(.39,.51,.81),evening);
 vec3 sun=normalize(vec3(-.51,.32,-.86));
 float g=max(dot(ray,sun),0.);
 return sky*vec3(1.04,.93,1.02)+vec3(1.,.74,.42)*(1.-max(storm,evening))
    *(.22*pow(g,24.)+.37*pow(g,320.)+1.2*smoothstep(.9994,.99975,g));
}
