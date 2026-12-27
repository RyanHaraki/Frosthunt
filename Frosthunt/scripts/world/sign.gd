extends RefCounted
# Trail samples share the existing eight-float network record. The print's
# variant stores the foot, gait, blood and soil at the time of contact.
const SOIL=["Earth","Mud","Rock","Snow"]
const GAIT=["Walking","Stalking","Running"]
const POINTS=["N","NE","E","SE","S","SW","W","NW"]
var trails
var bearing_mark=null
func forget_retired():
	if bearing_mark!=null and not trails.active(bearing_mark):
		first_print=null
		bearing=null
		bearing_mark=null
	if carcass!=null and not trails.active(carcass):carcass=null

var candidate=null
var reading=null
var bearing=null
var starts={}
var carcass=null
var first_print=null
var metres=0.
var blend=0.
var local_marks=[]
var imprint=Image.create(128,128,false,Image.FORMAT_RGBA8)
var texture
var had_bends=false

func setup(land):
	imprint.fill(Color(0,0,0,0))
	texture=ImageTexture.create_from_image(imprint)
	for mat in [land.reeds,land.fronds]:mat.set_shader_parameter("imprint",texture)

func soil(land,p):
	var zone=land.zone(p.x,p.z)
	if land.gradient(p).length_squared()>.105:return 2
	if zone.b>.45:return 3
	if p.y<21.5 or land.moisture(p.x,p.z)>.55:return 1
	return 2 if zone.g>.55 else 0

func describe(e,now):
	var flags=int(e[5])
	var age=now-e[6]
	var freshness="Fresh" if age<35. else ("Recent" if age<105. else "Old")
	var width="Small" if e[3]<.408 else ("Large" if e[3]>.45 else "Medium")
	return [freshness,GAIT[(flags>>1)&3],width,SOIL[(flags>>4)&3],(flags&8)!=0]

func heading(angle):
	var deg=posmod(roundi(-rad_to_deg(angle)),360)
	return "%03d°  %s" % [deg,POINTS[roundi(deg/45.)%8]]

func guide(pos):
	if first_print==null:return
	var delta=Vector2(first_print[0]-pos.x,first_print[1]-pos.z)
	metres=delta.length()
	if metres<=1.25:
		bearing=first_print[2]
		first_print=null
	else:
		bearing=atan2(-delta.x,-delta.y)

func track(pos):
	var mark=reading if reading!=null else candidate
	if mark!=null:
		if not trails.active(mark):return "No active trail"
		first_print=null
		bearing_mark=mark
		bearing=mark[2]
		return "Bearing saved   "+heading(bearing)
	if carcass!=null:
		if not trails.active(carcass):return "No active trail"
		bearing_mark=carcass
		first_print=carcass
		guide(pos)
		return "Follow the blue compass mark"
	if bearing!=null:
		first_print=null
		bearing=null
		return "Bearing cleared"
	return "Look at a red-dot site or print"

func update(game,live,dt):
	var eye=game.cam.global_position
	var axis=-game.cam.global_basis.z
	var now=game.elapsed
	candidate=null
	carcass=null
	guide(game.pos)
	if not live or game.gear==2 or game.aim>.25 or game.nearest!=null:
		reading=null
	elif reading!=null:
		var p=game.valley.ground(reading[0],reading[1])
		if not Input.is_key_pressed(KEY_E) or (is_finite(reading[6]) and now-reading[6]>game.trails.LIFE) or eye.distance_to(p)>3.5 or axis.dot(eye.direction_to(p))<.72:
			reading=null
	elif axis.y<-.19:
		var best=.27
		for e in local_marks:
			var delta=game.valley.ground(e[0],e[1])-eye
			if delta.length_squared()>10.24 or delta.dot(axis)<0. or (is_finite(e[6]) and now-e[6]>game.trails.LIFE-5.):continue
			var gap=delta.cross(axis).length()
			if gap>=best or not game.valley.clear_line(eye,eye+delta+Vector3.UP*.04):continue
			best=gap
			candidate=e
	if live and reading==null and candidate==null and game.gear!=2 and game.aim<=.25 and game.nearest==null:
		var closest=INF
		for site in starts:
			if not trails.active(starts[site]):continue
			var target=site+Vector3.UP*.22
			var delta=target-eye
			if delta.length_squared()>36. or delta.dot(axis)<=0.:continue
			var gap=delta.cross(axis).length()
			if gap>1.25 or gap>=closest or not game.valley.clear_line(eye,target):continue
			closest=gap
			carcass=starts[site]
	blend=move_toward(blend,1. if reading!=null else 0.,dt*4.5)

func rebuild(land,pos,events,now):
	local_marks.clear()
	var center=Vector2(pos.x,pos.z).snapped(Vector2.ONE*.5)
	var dirty=false
	# One small texture covers nearby vegetation. Newest bends take priority.
	for e in events:
		if e[4]==0. and absf(pos.x-e[0])<6. and absf(pos.z-e[1])<6.:local_marks.append(e)
		if e[4]!=3.:continue
		var age=now-e[6]
		var strength=e[5]*(1.-smoothstep(1.,46.,age))
		if strength<.01:continue
		var at=(Vector2(e[0],e[1])-center)*2.+Vector2(64,64)
		if at.x<0 or at.x>=128 or at.y<0 or at.y>=128:continue
		if not dirty:
			imprint.fill(Color(0,0,0,0))
			dirty=true
		var c=Color(.5-.5*sin(e[2]),.5-.5*cos(e[2]),0.,0.)
		for y in range(maxi(0,int(at.y)-3),mini(128,int(at.y)+4)):
			for x in range(maxi(0,int(at.x)-3),mini(128,int(at.x)+4)):
				c.b=strength*maxf(0.,1.-at.distance_squared_to(Vector2(x+.5,y+.5))*.105)
				if c.b>imprint.get_pixel(x,y).b:imprint.set_pixel(x,y,c)
	if not dirty:
		if not had_bends:return
		imprint.fill(Color(0,0,0,0))
	had_bends=dirty
	texture.update(imprint)
	for mat in [land.reeds,land.fronds]:mat.set_shader_parameter("trail_center",center)
