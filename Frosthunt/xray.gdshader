shader_type spatial;
render_mode unshaded,fog_disabled;
void fragment(){
 float edge=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
 ALBEDO=mix(vec3(.76,.028,.19),vec3(1.,.64,.77),edge+.25*max(0.,NORMAL.y));
}
