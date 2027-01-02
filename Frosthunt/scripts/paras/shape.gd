extends RefCounted
const Limbs=preload("res://scripts/paras/limbs.gd")

# Loft the skin in rest space. Each contour describes [axis, center, width, depth].
# For a limb the axis is height and the center follows the leg in Z.
const REGION = {"body":.20,"leg":.30,"jaw":.70,"gums":.95}
var vertices := PackedVector3Array()
var colors := PackedColorArray()
var uv := PackedVector2Array()
var wrap := PackedVector2Array()
var indices := PackedInt32Array()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var normals := PackedVector3Array()

func ring(rows: Array, bone: int, style: String, x := 0.0, sides := 14, limb := false, subdivisions := 2) -> void:
	# The crown spans contour rows 12–18. Leave this window open for the crest.
	var crown := style == "body"
	var front := 12*subdivisions
	var back := 18*subdivisions
	var rim := PackedInt32Array()
	var far_rim := PackedInt32Array()
	var previous := PackedInt32Array()
	var begin := vertices.size()
	var segments := (rows.size()-1)*subdivisions
	for i in segments+1:
		@warning_ignore("integer_division")
		var j := mini(i/subdivisions,rows.size()-2)
		var c := Vector4.ZERO
		for k in 4:
			c[k] = cubic_interpolate(rows[j][k],rows[j+1][k],rows[maxi(0,j-1)][k],rows[mini(j+2,rows.size()-1)][k],float(i-j*subdivisions)/subdivisions)
		var current := PackedInt32Array()
		for a in sides:
			if crown and i>front and i<back and a>6 and a<18:
				current.append(-1)
				continue
			current.append(vertices.size())
			if crown and i>=front and i<=back:
				if i==front and a>=6 and a<=18 or i>front and a==18:
					rim.append(vertices.size())
				elif i==back and a>=6 and a<18 or i>front and a==6:
					far_rim.append(vertices.size())
			var t := TAU*a/sides
			var v := sin(t)
			var w := cos(t)
			var p := Vector3(x+w*maxf(.001,c.z),c.y+v*maxf(.001,c.w),c.x)
			if limb:
				p = Vector3(p.x,c.x,c.y+v*maxf(.001,c.w))
			p = sculpt(p,v,w,style,x)
			var paint := shade(v,style)
			paint.a=.075 if bone>=23 else REGION.get(style,1.)
			var influence := float(bone)
			if style == "body":
				influence = smoothstep(1.22,1.94,-p.z)+smoothstep(1.94,2.22,-p.z)+smoothstep(2.22,2.716,-p.z)
				if p.z > 1.1:
					influence = 5.+smoothstep(2.35,3.8,p.z)
					if p.z < 2.35:
						influence = 4.+smoothstep(1.1,2.35,p.z)
			elif style == "leg":
				var rear := bone < 15
				influence += smoothstep(-1.44 if rear else -1.17,-.95 if rear else -.73,-p.y)
				influence += smoothstep(-.77 if rear else -.40,-.38 if rear else -.15,-p.y)
				influence += smoothstep(-.20,-.11,-p.y)
			var b := floori(influence)
			var next := b+1
			if style == "body" and p.z>1.1 and b == 4:
				b = 0
			var blend := fposmod(influence,1.)
			# Anchor each shoulder and hip to the rib cage during long strides.
			if style == "leg" and p.y > (1.66 if bone < 15 else 1.46):
				b = 0
				next = bone
				blend = 1.-smoothstep(1.66,2.26,p.y) if bone < 15 else 1.-smoothstep(1.46,1.99,p.y)
			if style == "gums":
				b = 3
				next = 4
				blend = 1.-smoothstep(-.3,.1,v)
			if is_zero_approx(blend):
				next = b
			bones.append_array(PackedInt32Array([b,next,0,0]))
			weights.append_array(PackedFloat32Array([1.-blend,blend,0.,0.]))
			vertices.append(p)
			colors.append(paint)
			uv.append(Vector2(p.z,p.y))
			# Project the scales over the spine and around the front of each leg.
			wrap.append(Vector2(p.x,smoothstep(.56,.94,absf(v))*(-1. if limb else 1.)))
			normals.append(Vector3.ZERO)
		if i > 0:
			for a in sides:
				var a0 := previous[a]
				var a1 := previous[(a+1)%sides]
				var a2 := current[a]
				var a3 := current[(a+1)%sides]
				if a0<0 or a1<0 or a2<0 or a3<0:
					continue
				triangle(a0,a2,a1)
				triangle(a1,a2,a3)
		previous = current

	# Seal both ends. Some wide caps, such as the toenails, are visible
	# when the animal rolls onto its back.
	var end := previous[0]
	for a in range(1,sides-1):
		triangle(begin,begin+a,begin+a+1)
		triangle(end,end+a+1,end+a)

	if crown:
		far_rim.reverse()
		rim.append_array(far_rim)
		crest(rim)

func triangle(a:int,b:int,c:int) -> void:
	indices.append_array(PackedInt32Array([a,b,c]))
	var normal := (vertices[c]-vertices[a]).cross(vertices[b]-vertices[a])
	for i in [a,b,c]:
		normals[i] += normal

func shade(v:float,style:String) -> Color:
	# The shader replaces the vertex color on painted regions.
	match style:
		"body","jaw","leg":
			return Color.WHITE
		"gums":
			return Color("39201d")
		"toes":
			return Color("503f34").lerp(Color("89633e"),smoothstep(-.33,.81,v))
		"claw":
			return Color("312921").lerp(Color("8d7965"),smoothstep(-.62,.87,v))
	return Color(style)

# Shape the cross sections before skinning so the highlights follow the
# actual bone and muscle landmarks as the animal turns toward the hunter.
func sculpt(p:Vector3,v:float,w:float,style:String,limb_x:float) -> Vector3:
	var z := p.z
	var y := p.y
	match style:
		"body":
			if z <= -2.616:
				return face(p,v,w)
			# A narrow keel above the vertebrae breaks into low dorsal scales.
			var ridge := smoothstep(-1.91,-.55,z)*(1.-smoothstep(1.15,3.65,z))
			p.y += ridge*(.081+.028*sin(40.*z))*pow(maxf(0.,v),46.)
			p.x *= 1.-.44*smoothstep(.43,.995,v)*smoothstep(-2.616,-2.16,z)
			p.x *= 1.+.043*smoothstep(-2.616,-2.16,z)*sin(6.*z+1.8*sin(y*2.4))*smoothstep(.48,.92,absf(w))
			# Throat folds, tendons along the neck and paired muscle masses on the tail.
			var throat := smoothstep(-2.616,-2.27,z)*(1.-smoothstep(-2.24,-1.52,z))
			p.y -= throat*.133*pow(maxf(-v,0.),5.)
			p.x *= 1.+throat*(.067*sin(11.*v+z)-.1*v+.022*sin(32.*z+6.*y))
			p.x *= 1.+smoothstep(1.,2.,z)*(.08*cos(9.*v+2.)-.24*v)
		"leg":
			var outward := signf(limb_x)*w
			var bulge := smoothstep(.7,1.29,y)*(1.-smoothstep(1.9,2.38,y))
			var channel := sin(8.*v+3.*y)
			p.x += signf(limb_x)*bulge*smoothstep(.25,1.,outward)*(.016+.022*channel)
			p.x -= signf(limb_x)*smoothstep(1.56,2.48,y)*.245
		"jaw","claw":
			p.x *= 1.+.28*v*v
	return p

# A continuous surface from the cropping edge to the neck. Indent the
# nostril, sweep the cheekbone back and raise the eye rim from this skin.
func face(p:Vector3, v:float, w:float) -> Vector3:
	var z := p.z
	var y := p.y
	var bill := 1.-smoothstep(-3.72,-3.48,z)
	p.x *= 1.+bill*(.35*v*v-.19*v)
	p.y -= bill*.026*w*w*smoothstep(-3.87,-3.8,z)
	var nose := Vector2((z+3.49)/.065,(y-2.60-.20*(z+3.49))/.028).length()
	var eye := Vector2((z+3.006)/.087,(y-2.795)/.059).length()
	var cheek := Vector2((z+2.922)/.257,(y-2.66-.30*(z+2.922))/.061).length()
	var brow := Vector2((z+2.983)/.151,(y-2.866-.07*(z+2.983))/.045).length()
	var relief := .017*exp(-7.*(nose-1.04)*(nose-1.04))-.036*exp(-1.9*nose*nose)
	relief += .03*exp(-cheek*cheek)+.036*exp(-brow*brow)
	relief += .012*exp(-12.*(eye-1.)*(eye-1.))-.006*exp(-2.*eye*eye)
	# Two soft folds above the hinge of the beak.
	relief += .006*sin(102.*z-21.*y)*exp(-pow((z+2.725)/.126,2.)-pow((y-2.56)/.135,2.))
	p.x += relief*w
	return p

# Extrude the crest directly from the crown. Every vertex along the
# border belongs to both the skull and the crest, including its weights.
func crest(border:PackedInt32Array) -> void:
	var last := border
	var count := border.size()
	# Axis Z, center height, width, depth, tilt from vertical.
	for row in [
		[-2.838,3.05,.176,.222,.66],[-2.767,3.111,.175,.211,.84],
		[-2.674,3.162,.165,.185,1.02],[-2.524,3.215,.154,.164,1.13],
		[-2.346,3.267,.134,.142,1.23],[-2.174,3.318,.116,.122,1.35],
		[-2.006,3.349,.101,.103,1.49],[-1.856,3.352,.094,.095,1.56],
		[-1.735,3.343,.087,.091,1.67],[-1.658,3.326,.077,.084,1.77],
		[-1.62,3.31,.051,.058,1.84],[-1.602,3.303,.027,.031,1.84],
		[-1.596,3.30,.003,.003,1.84]
	]:
		var current := PackedInt32Array()
		for a in count:
			var base := vertices[border[a]]
			var angle := atan2((-base.z-2.91)/.194,base.x/.179)
			var v := sin(angle)
			var w := cos(angle)
			var p := Vector3(w*row[2],row[1]+sin(row[4])*v*row[3],row[0]-cos(row[4])*v*row[3])
			p.x *= 1.-.16*exp(-pow((v-.19)/.234,2.))
			var lead := smoothstep(.0,1.,v)
			p.y -= .108*lead*(1.-smoothstep(-2.94,-2.21,row[0]))
			current.append(vertices.size())
			vertices.append(p)
			normals.append(Vector3.ZERO)
			colors.append(Color(0.,1.,1.,.2))
			bones.append_array(PackedInt32Array([3,3,0,0]))
			weights.append_array(PackedFloat32Array([1.,0.,0.,0.]))
			uv.append(Vector2(p.z,p.y))
			wrap.append(Vector2(p.x,smoothstep(.56,.94,absf(v))))
		for a in count:
			var b := (a+1)%count
			triangle(last[a],current[a],last[b])
			triangle(last[b],current[a],current[b])
		last = current
	for i in range(1,count-1):
		triangle(last[0],last[i+1],last[i])

func build() -> ArrayMesh:
	# A compressed tail, deep pelvic girdle, hanging rib cage and narrower neck.
	ring([
		[-3.866,2.401,.004,.003],[-3.847,2.416,.115,.031],[-3.791,2.454,.189,.064],
		[-3.728,2.492,.218,.087],[-3.661,2.521,.198,.104],[-3.59,2.547,.178,.117],
		[-3.524,2.569,.177,.128],[-3.48,2.589,.176,.138],[-3.428,2.604,.167,.146],
		[-3.353,2.632,.163,.157],[-3.263,2.666,.179,.168],[-3.18,2.708,.202,.193],
		[-3.104,2.738,.232,.235],[-3.051,2.746,.247,.263],[-3.006,2.742,.258,.284],
		[-2.96,2.731,.267,.308],[-2.9,2.711,.274,.334],[-2.818,2.682,.268,.357],
		[-2.716,2.654,.246,.359],[-2.616,2.626,.237,.349],[-2.52,2.574,.254,.339],
		[-2.32,2.43,.289,.35],[-2.12,2.28,.327,.398],
		[-1.9,2.095,.357,.444],[-1.66,1.98,.438,.542],[-1.41,1.88,.519,.683],
		[-1.2,1.816,.558,.775],[-.97,1.77,.589,.828],[-.65,1.728,.672,.876],
		[-.32,1.736,.715,.899],[.02,1.784,.725,.908],[.4,1.879,.707,.926],
		[.72,1.983,.665,.918],[1.03,2.064,.581,.844],[1.33,2.105,.487,.687],
		[1.65,2.054,.386,.589],[1.96,1.969,.312,.52],[2.39,1.883,.25,.435],
		[2.86,1.795,.184,.351],[3.48,1.662,.139,.252],[4.09,1.598,.092,.164],
		[4.61,1.584,.052,.092],[5.04,1.603,.019,.037],[5.2,1.62,.001,.001]
	],0,"body",0.,48,false,4)
	head()
	for s in [-1.,1.]:
		leg(s,true,7 if s<0. else 11)
		leg(s,false,15 if s<0. else 19)
	for i in normals.size():
		var n := normals[i].normalized()
		# Blend the outer shoulder and haunch into the surface of the torso.
		if is_equal_approx(colors[i].a,REGION.leg):
			var p := vertices[i]
			var high := smoothstep(1.81,2.28,p.y) if p.z > 0. else smoothstep(1.54,2.07,p.y)
			var rib := Vector3(signf(p.x),.67*(p.y-1.89),.25*signf(p.z)).normalized()
			n = n.lerp(rib, high*.85).normalized()
		normals[i] = n
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	arrays[Mesh.ARRAY_TEX_UV2] = wrap
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func head() -> void:
	# Lower bill moves separately. The upper bill is part of the skull.
	ring([[-3.823,2.382,.008,.004],[-3.809,2.377,.093,.022],[-3.777,2.37,.149,.038],[-3.698,2.383,.183,.052],
		[-3.54,2.408,.15,.058],[-3.406,2.434,.131,.064],[-3.265,2.457,.144,.083],
		[-3.14,2.453,.17,.091],[-3.015,2.467,.213,.127],[-2.879,2.49,.233,.15],
		[-2.737,2.523,.217,.153],[-2.626,2.539,.158,.117],[-2.592,2.54,.016,.006]],4,"jaw",0.,18)
	ring([[-3.816,2.389,.036,.006],[-3.734,2.417,.19,.013],[-3.541,2.451,.158,.016],
		[-3.411,2.47,.147,.017],[-3.26,2.504,.161,.025],[-3.096,2.528,.204,.016],
		[-2.962,2.565,.18,.027]],4,"361e1c",0.,14)
	ring([[-3.318,2.515,.02,.017],[-3.253,2.518,.099,.042],[-3.151,2.524,.127,.074],
		[-3.039,2.549,.168,.092],[-2.925,2.63,.181,.106],[-2.836,2.66,.029,.076]],3,"gums")
	for side in [-1.,1.]:
		# The eye retracts into the lid during each blink. No exposed socket.
		var eye := []
		for i in 13:
			var angle := i*PI/12.
			eye.append([-3.006-cos(angle)*.087,2.795,.04*sin(angle),.066*sin(angle)])
		ring(eye,23 if side<0. else 24,"281a13",.245*side,16,false,1)

func leg(s:float,rear:bool,b:int) -> void:
	var x := s*(Limbs.REAR if rear else Limbs.FRONT)
	if rear:
		# The hip descends into a broad thigh. The calf tapers to the
		# backward projecting hock, with a distinct heel over the toe pads.
		ring([[2.569,.73,.015,.024],[2.435,.712,.2,.335],[2.28,.68,.288,.494],
			[2.057,.601,.343,.573],[1.852,.49,.363,.567],[1.631,.352,.337,.476],
			[1.422,.263,.273,.391],[1.256,.225,.23,.325],[1.123,.263,.211,.286],
			[1.01,.412,.197,.307],[.877,.618,.203,.314],[.745,.805,.165,.235],
			[.59,.936,.128,.16],[.504,.921,.106,.124],[.37,.834,.115,.131],
			[.247,.747,.157,.149],[.154,.716,.181,.181],[.06,.679,.167,.179],
			[.018,.621,.111,.122],[.012,.599,.017,.022]],b,"leg",x,18,true)
	else:
		ring([[2.29,-.978,.015,.032],[2.107,-1.03,.144,.223],[1.856,-1.085,.211,.301],
			[1.632,-1.06,.207,.296],[1.418,-.966,.179,.243],[1.159,-.859,.151,.193],
			[.954,-.808,.132,.159],[.877,-.842,.133,.142],[.748,-.936,.128,.149],
			[.554,-1.046,.104,.118],[.386,-1.131,.083,.098],[.253,-1.17,.098,.102],
			[.15,-1.174,.131,.138],[.065,-1.196,.136,.129],[.028,-1.196,.117,.109],
			[.021,-1.225,.022,.022]],b,"leg",x,16,true)
	var heel := .704 if rear else -1.19
	# Broad three-toed hind feet and shorter, closely grouped front hooves.
	for toe in [-1.,0.,1.]:
		var size := (1. if rear else .579)*(1.-.128*absf(toe))
		var tx:float = x+toe*(.135 if rear else .078)
		var z:float = heel+absf(toe)*.025
		var base := vertices.size()
		ring([[z-.423*size,.066*size,.026*size,.024*size],[z-.309*size,.097*size,.108*size,.081*size],
			[z-.175*size,.122*size,.119*size,.115*size],[z-.073*size,.129*size,.118*size,.12*size],
			[z+.044*size,.106*size,.078*size,.092*size],[z+.105*size,.107*size,.018,.016]],b+3,"toes",tx,10)
		ring([[z-.49*size,.064*size,.044*size,.018*size],[z-.453*size,.083*size,.088*size,.066*size],
			[z-.374*size,.088*size,.095*size,.081*size],[z-.311*size,.086*size,.072*size,.069*size],
			[z-.279*size,.083*size,.017,.006]],b+3,"claw",tx,10)
		for i in range(base,vertices.size()):
			var dir:float=toe*(.215 if rear else .092)
			var pivot:=Vector3(tx,0.,z)
			vertices[i]=pivot+(vertices[i]-pivot).rotated(Vector3.UP,-dir)
			normals[i]=normals[i].rotated(Vector3.UP,-dir)
			wrap[i].x=vertices[i].x
			uv[i].x=vertices[i].z
