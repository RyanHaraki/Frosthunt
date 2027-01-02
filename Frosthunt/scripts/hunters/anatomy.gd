extends RefCounted
# Centres and radii are in metres from the head centre or waist pivot.
# The raptor wound solver supplies the tissue and organ effects by name.
const PLACEMENT={
	"Brain":[Vector3(0,.036,.016),Vector3(.078,.072,.087)],
	"Heart":[Vector3(-.035,.285,-.052),Vector3(.066,.079,.063)],
	"Left lung":[Vector3(-.098,.318,.002),Vector3(.082,.148,.113)],
	"Right lung":[Vector3(.098,.318,.002),Vector3(.082,.148,.113)],
	"Liver":[Vector3(.052,.134,-.023),Vector3(.126,.064,.104)],
	"Spine":[Vector3(0,.218,.125),Vector3(.035,.31,.035)],
	"Gut":[Vector3(0,.013,-.024),Vector3(.145,.116,.112)]}
var organs=[]

func _init():
	for template in preload("res://scripts/raptors/anatomy.gd").ORGANS:
		var organ=template.duplicate()
		var region=PLACEMENT[organ[0]]
		organ[2]=region[0]
		organ[3]=region[1]
		organs.append(organ)

# Keep the complete exit distances even if this tick ends just inside
# the skin. The shared penetration solver walks the spans in entry order.
func span(path,label,center,radii):
	var inv=path.pose[label].affine_inverse()
	var delta=(inv*path.p-center)/radii
	var ray=(inv.basis*path.ray)/radii
	var a=ray.length_squared()
	var b=delta.dot(ray)
	var disc=b*b-a*(delta.length_squared()-1.)
	if disc<=0.:return
	var root=sqrt(disc)
	var entry=maxf(0.,(-b-root)/a)
	var exit_distance=(-b+root)/a
	if exit_distance>entry:path.spans.append([entry,exit_distance,label])

func trace(u,src,dir,limit):
	var feet=u.p+Vector3.UP*u.get("lift",0.)
	if feet.distance_squared_to(src)>pow(limit+2.,2.):return null
	var look=u.get("pitch",0.)
	var lean=(-.545 if u.low else -.055)+.36*look
	var waist=Vector3(0,.555,.145) if u.low else Vector3(0,1.015,0)
	var torso=Transform3D(Basis(Vector3.RIGHT,lean),waist)
	var head=Basis(Vector3.RIGHT,clampf(look,lean-.60,lean+.82))
	var skull=Transform3D(head,torso*Vector3(0,.55,-.014)+head*Vector3(0,.086,-.038))
	# Keep friendly shots above a fallen hunter clear of the standing hitbox.
	var prone=smoothstep(0.,.29,u.get("pin",0.))
	if u.has("recovery"):prone=1.-smoothstep(.29,1.,u.recovery)
	var fall=Transform3D(Basis(Vector3.RIGHT,PI*.5),Vector3(0,.25,-.91))
	var pose=Transform3D.IDENTITY.interpolate_with(fall,prone)
	torso=pose*torso
	skull=pose*skull
	var path={p=(src-feet).rotated(Vector3.UP,-u.a),ray=dir.rotated(Vector3.UP,-u.a),
		pose={Core=torso,Skull=skull},spans=[],organs=organs}
	span(path,"Skull",Vector3.ZERO,Vector3(.139,.172,.16))
	span(path,"Core",Vector3(0,.184,0),Vector3(.237,.421,.197))
	span(path,"Core",Vector3(0,.506,0),Vector3(.082,.123,.085))
	for side in [-1,1]:
		var suffix="L" if side<0 else "R"
		path.pose["Arm"+suffix]=torso
		span(path,"Arm"+suffix,Vector3(side*.241,.234,0),Vector3(.078,.22,.093))
		var thigh="Thigh"+suffix
		var shin="Shin"+suffix
		path.pose[thigh]=pose
		path.pose[shin]=pose
		if u.low:
			span(path,thigh,Vector3(side*.12,.41,-.064),Vector3(.115,.138,.28))
			span(path,shin,Vector3(side*.12,.206,-.127),Vector3(.101,.235,.161))
		else:
			span(path,thigh,Vector3(side*.12,.697,0),Vector3(.115,.288,.15))
			span(path,shin,Vector3(side*.12,.24,0),Vector3(.098,.25,.126))
	path.spans.sort_custom(func(a,b):return a[0]<b[0])
	if path.spans.is_empty() or path.spans[0][0]>limit:return null
	path.start=path.spans[0][0]
	return path
