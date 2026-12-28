shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform sampler2D noise_tex : repeat_enable,filter_linear_mipmap;
varying float pool_height;
void vertex(){pool_height=VERTEX.y;}
void fragment(){
 float x=UV2.x;
 float air=clamp(UV.y,0.,1.);
 float flight=UV.y-TIME*.79;
 vec2 p=vec2(x*.38,flight*1.8);
 vec2 swell=texture(noise_tex,p*.42).rg-.5;
 vec2 fold=texture(noise_tex,p+swell*.26).gb-.5;
 vec2 eddy=texture(noise_tex,p*vec2(2.6,1.95)+fold*.44+swell*.32).rb-.5;
 float lace=texture(noise_tex,p*vec2(6.2,4.9)+eddy*.53+fold*.47).g-.5;
 vec2 turbulence=p*vec2(15.7,11.3)+eddy*.6+fold*.8+swell*.94;
 float grain=texture(noise_tex,turbulence).b-.5;
 float spray=texture(noise_tex,turbulence*2.31+vec2(.13,TIME*.32)).g-.5;
 float channel=.11*sin(x*5.)+.09*cos(x*11.);
 float density=.44+swell.x+fold.y*.77+eddy.x*.6+lace*.41+grain*.28+channel;
 float edge=min(UV.x,1.-UV.x)*UV2.y;
 float mask=smoothstep(.0,.44,edge+fold.x*.6+eddy.y*.45+lace*.31-.1);
 float foam=smoothstep(.06,.78,density+.17*air);
 ALBEDO=mix(vec3(.12,.26,.22),vec3(.93,.96,.95),foam)*(.83+.38*grain+.33*lace+.46*spray);
 // Dissolve the sheet into spray before it intersects the pool.
 float landing=smoothstep(.12,1.05,pool_height+.27*lace);
 ALPHA=landing*(1.-smoothstep(45.,110.,length(VERTEX)))*mask*smoothstep(-.26,.48,density)*(.69+.26*foam+.22*spray)*smoothstep(-.17,-.02,UV.y);
}
