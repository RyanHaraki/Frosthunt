shader_type spatial;
render_mode unshaded,cull_disabled,fog_disabled;
uniform float clock;
uniform sampler2D field:repeat_enable,filter_linear_mipmap;
varying vec3 p;
varying vec3 n;
varying vec3 world;
void vertex(){
 p=VERTEX;
 n=MODEL_NORMAL_MATRIX*NORMAL;
 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
 vec3 v=normalize(CAMERA_POSITION_WORLD-world);
 vec3 N=normalize(n);
 if(dot(N,v)<0.) N=-N;
 vec2 uv=p.xy+p.z*vec2(.37,.65);
 float grain=texture(field,uv*4.).r;
 float micro=texture(field,uv*19.).g;
 float beacon=pow(max(0.,cos(clock*5.)),5.);
 vec3 light=normalize(vec3(sign(world.x),.7,.48));
 vec3 h=normalize(light+v);
 float rim=pow(1.-max(0.,dot(N,v)),3.);
 vec3 base=COLOR.rgb;
 float key=max(0.,dot(N,light));
 float spec=pow(max(0.,dot(N,h)),55.);
 vec3 sky=vec3(.74,.88,1.);
 vec3 amber=vec3(1.,.26,.06);
 float wear=texture(field,uv*64.).r;
 vec3 col=base*(.15+key*sky*1.35+amber*(.16+.46*beacon)*max(.0,N.z));
 col*=.59+.34*grain+.23*micro+.18*wear;
 col+=sky*(.13*rim+spec*(.08+.2*grain));
 // Flight suit canvas. Fold lines follow the shoulder slope.
 if(base.g>base.r*1.13 && base.g>base.b && base.g>.24){
  float across=abs(p.x);
  float seam=across-.254+.29*p.z+.012*(grain-.5);
  float fold=p.y+.54*across+.22*p.z+.048*grain;
  float crease=sin(148.*fold+2.*sin(43.*fold));
  col*=.91+.09*crease-.19*pow(max(0.,-crease),5.);
  col*=1.-.49*(1.-smoothstep(.001,.004,abs(seam)));
  col+=vec3(.071)*smoothstep(.1,.42,key)*(1.-smoothstep(.0006,.0017,abs(abs(seam)-.004)))*smoothstep(-.5,.2,cos((p.y-p.z)*620.));
 }
 if(base.g>.81 || base.r>.92) col=base*(.83+.17*beacon);
 ALBEDO=col;
}
