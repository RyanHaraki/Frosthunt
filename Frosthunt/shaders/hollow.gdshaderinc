// World-space basin fog shared by opaque surfaces and water.
float basin_mist(vec3 p){
 float ceiling=32.+6.*sin(p.x*.031+p.z*.017)+4.*sin(p.z*.053-p.x*.014);
 float layer=1.-smoothstep(ceiling-7.,ceiling+5.,p.y);
 return layer;
}
float hollow(vec3 p,float d){
 return basin_mist(p)*.78*smoothstep(16.8,129.6,d);
}
