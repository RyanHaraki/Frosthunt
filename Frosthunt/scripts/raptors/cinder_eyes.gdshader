shader_type spatial;
render_mode cull_disabled;
uniform float closed = 0.0;
uniform vec3 lid : source_color;
uniform vec3 gold : source_color;

void fragment(){
    vec2 p=UV;
    float t=p.x;
    float h=p.y+0.21*t;
    float d=length(vec2(t*1.20,p.y-0.015));
    float a=atan(p.y-0.015,t*1.20);
    float flecks=fract(sin(dot(floor(p*44.),vec2(48.13,14.31)))*1955.14);
    float grain=0.83+0.25*flecks+0.08*sin(23.*h+3.*sin(9.*t));
    float mid=-0.17+0.32*t*t;
    float upper=mix(0.346-0.75*t*t,mid,closed);
    float lower=mix(-0.456+1.32*t*t,mid,closed);
    float gap=min(upper-h,h-lower);
    float striae=0.05*sin(23.*a+4.*d)+0.12*sin(51.*a+9.*d)+0.12*flecks;
    vec3 iris=gold*(0.91+striae-0.91*p.y);
    iris*=1.-0.59*smoothstep(0.33,0.47,d);
    iris=mix(vec3(0.011,0.008,0.005),iris,1.-smoothstep(0.45,0.50,d));
    float pupil=length(vec2((t-0.01)*1.82,p.y));
    iris=mix(vec3(0.0015,0.002,0.002),iris,smoothstep(0.26,0.286,pupil));
    iris*=0.34+0.66*smoothstep(0.,0.20,upper-h);
    float glint=1.-smoothstep(0.022,0.048,length(p-vec2(0.088,0.143)));
    float visible=smoothstep(0.,0.028,gap);
    vec3 skin=lid*grain*(0.33+0.67*smoothstep(0.,0.15,-gap));
    skin*=1.-0.80*smoothstep(0.45,0.75,length(p));
    skin*=0.4+0.6*smoothstep(0.014,0.066,-gap);
    ALBEDO=mix(skin,iris,visible);
    EMISSION=visible*(0.21*iris+glint*vec3(0.97,0.95,0.82));
    ROUGHNESS=0.88;
    SPECULAR=0.04;
}
