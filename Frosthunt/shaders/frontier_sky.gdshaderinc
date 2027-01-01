uniform sampler2D alpine : source_color,filter_linear,repeat_enable;
// One wrapped circumference for both sky and reflected light on ice.
vec4 alpine_view(vec3 ray){
 float u=atan(ray.x,ray.z)/6.2831853+.5;
 float v=clamp(.75-ray.y*1.52,.002,.998);
 return textureLod(alpine,vec2(u,v),0.);
}

vec3 winter_sun(){return normalize(vec3(-.51,.32,-.86));}
vec3 winter_horizon(vec3 ray,vec2 weather,vec4 panorama){
 vec3 peaks=panorama.rgb;
 float storm=weather.x;
 float evening=weather.y;
 vec3 sky=mix(peaks,vec3(.24,.29,.38)*(.55+.55*peaks.g),storm*.67);
 sky*=mix(vec3(1.),vec3(.39,.51,.81),evening);
 float g=max(dot(ray,winter_sun()),0.);
 return sky*vec3(1.04,.93,1.02)+vec3(1.,.74,.42)*panorama.a*(1.-max(storm,evening))
    *(.22*pow(g,24.)+.37*pow(g,320.)+1.2*smoothstep(.9994,.99975,g));
}
