extends RefCounted
const Limbs=preload("res://scripts/paras/limbs.gd")

# Loft the skin in rest space. Each contour describes [axis, center, width, depth].
# For a limb the axis is height and the center follows the leg in Z.
const REGION = {"body":.20,"leg":.30,"skull":.40,"fold":.40,"crest":.50,"beak":.60,"jaw":.70}
var vertices := PackedVector3Array()
var colors := PackedColorArray()
var uv := PackedVector2Array()
var wrap := PackedVector2Array()
var indices := PackedInt32Array()
var bones := PackedInt32Array()
var weights := PackedFloat32Array()
var normals := PackedVector3Array()

func ring(rows: Array, bone: int, style: String, x := 0.0, sides := 14, limb := false, subdivisions := 2) -> void:
	var begin := vertices.size()
	var segments := (rows.size()-1)*subdivisions
	for i in segments+1:
		@warning_ignore("integer_division")
		var j := mini(i/subdivisions,rows.size()-2)
		var c := Vector4.ZERO
		for k in 4:
			c[k] = cubic_interpolate(rows[j][k],rows[j+1][k],rows[maxi(0,j-1)][k],rows[mini(j+2,rows.size()-1)][k],float(i-j*subdivisions)/subdivisions)
		for a in sides:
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
				influence = smoothstep(1.22,1.94,-p.z)+smoothstep(1.94,2.56,-p.z)+smoothstep(2.5,2.92,-p.z)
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
				var a0 := begin+(i-1)*sides+a
				var a1 := begin+(i-1)*sides+(a+1)%sides
				triangle(a0,a0+sides,a1)
				triangle(a1,a0+sides,a1+sides)

	# Seal both ends. Some wide caps, such as the toenails, are visible
	# when the animal rolls onto its back.
	var end := begin+segments*sides
	for a in range(1,sides-1):
		triangle(begin,begin+a,begin+a+1)
		triangle(end,end+a+1,end+a)

func triangle(a:int,b:int,c:int) -> void:
	indices.append_array(PackedInt32Array([a,b,c]))
	var normal := (vertices[c]-vertices[a]).cross(vertices[b]-vertices[a])
	for i in [a,b,c]:
		normals[i] += normal

func shade(v:float,style:String) -> Color:
	# The shader replaces the vertex color on painted regions.
	match style:
		"body","crest","skull","jaw","leg","fold":
			return Color.WHITE
		"gums":
			return Color("53221d")
		"beak":
			return Color("302720").lerp(Color("85735a"),smoothstep(-.62,.82,v))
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
			# A narrow keel above the vertebrae breaks into low dorsal scales.
			var ridge := smoothstep(-1.91,-.55,z)*(1.-smoothstep(1.15,3.65,z))
			p.y += ridge*(.081+.028*sin(40.*z))*pow(maxf(0.,v),46.)
			p.x *= 1.-.44*smoothstep(.43,.995,v)
			p.x *= 1.+.043*sin(6.*z+1.8*sin(y*2.4))*smoothstep(.48,.92,absf(w))
			# Throat folds, tendons along the neck and paired muscle masses on the tail.
			var throat := smoothstep(-2.93,-2.54,z)*(1.-smoothstep(-2.24,-1.52,z))
			p.y -= throat*.176*pow(maxf(-v,0.),5.)
			p.x *= 1.+throat*(.067*sin(11.*v+z)-.1*v+.022*sin(32.*z+6.*y))
			p.x *= 1.+smoothstep(1.,2.,z)*(.08*cos(9.*v+2.)-.24*v)
		"leg":
			var outward := signf(limb_x)*w
			var bulge := smoothstep(.7,1.29,y)*(1.-smoothstep(1.9,2.38,y))
			var channel := sin(8.*v+3.*y)
			p.x += signf(limb_x)*bulge*smoothstep(.25,1.,outward)*(.016+.022*channel)
			p.x -= signf(limb_x)*smoothstep(1.56,2.48,y)*.245
		"skull":
			p.x *= 1.-.142*sin(v*5.2)*smoothstep(-3.37,-3.,z)
			p.x *= 1.-.046*cos((z+3.)*21.)
		"crest":
			# Shallow gutter along the two lobes of the crest.
			p.x *= 1.-.19*(1.-smoothstep(.0,.39,absf(v-.21)))
			p.y -= .015*smoothstep(.9,1.,v)
		"beak","jaw","claw":
			p.x *= 1.+.28*v*v
			if style=="beak":p.y-=.028*w*w*smoothstep(-3.866,-3.82,z)
	return p

func build() -> ArrayMesh:
	# A compressed tail, deep pelvic girdle, hanging rib cage and narrower neck.
	ring([
		[-2.97,2.66,.012,.03],[-2.87,2.64,.186,.224],[-2.72,2.64,.251,.305],
		[-2.52,2.574,.267,.326],[-2.32,2.43,.289,.35],[-2.12,2.28,.327,.398],
		[-1.9,2.095,.357,.444],[-1.66,1.98,.438,.542],[-1.41,1.88,.519,.683],
		[-1.2,1.816,.558,.775],[-.97,1.77,.589,.828],[-.65,1.728,.672,.876],
		[-.32,1.736,.715,.899],[.02,1.784,.725,.908],[.4,1.879,.707,.926],
		[.72,1.983,.665,.918],[1.03,2.064,.581,.844],[1.33,2.105,.487,.687],
		[1.65,2.054,.386,.589],[1.96,1.969,.312,.52],[2.39,1.883,.25,.435],
		[2.86,1.795,.184,.351],[3.48,1.662,.139,.252],[4.09,1.598,.092,.164],
		[4.61,1.584,.052,.092],[5.04,1.603,.019,.037],[5.2,1.62,.001,.001]
	],0,"body",0.,32,false,4)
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

func eye(x:float,y:float,z:float,w:float,h:float,d:float,paint:String) -> void:
	oval(x,y,z,w,h,d,paint,23 if x<0. else 24)

func oval(x:float,y:float,z:float,w:float,h:float,d:float,paint:String,bone := 3) -> void:
	var rows := []
	for i in 9:
		var a := i*PI/8
		rows.append([z-cos(a)*d,y,w*sin(a),h*sin(a)])
	ring(rows,bone,paint,x,12,false,1)


func head() -> void:
	# High nasal bridge. The cheeks flare out behind the tooth row.
	ring([[-3.735,2.46,.03,.03],[-3.66,2.51,.158,.097],[-3.536,2.559,.186,.125],
		[-3.39,2.618,.165,.156],[-3.242,2.69,.185,.187],[-3.118,2.738,.224,.22],
		[-3.014,2.738,.248,.256],[-2.911,2.729,.272,.299],[-2.78,2.736,.268,.308],
		[-2.63,2.765,.224,.274],[-2.516,2.787,.159,.187],[-2.466,2.795,.016,.015]],3,"skull",0.,24,false,3)
	# The paired nasal passages continue from above the nostrils into a
	# narrow, backwards swept crest. Its flattened end dips below the apex.
	ring([[-3.563,2.62,.023,.013],[-3.385,2.689,.101,.09],[-3.191,2.821,.149,.096],
		[-3.034,2.926,.196,.137],[-2.87,3.015,.21,.16],[-2.675,3.127,.178,.185],
		[-2.454,3.224,.141,.16],[-2.22,3.298,.111,.126],[-2.032,3.327,.095,.101],
		[-1.858,3.337,.082,.092],[-1.73,3.328,.077,.093],[-1.648,3.307,.047,.073],
		[-1.607,3.286,.002,.005]],3,"crest",0.,24,false,3)
	# Broad keratin cropping edge and the inset lower bill.
	ring([[-3.866,2.398,.005,.003],[-3.848,2.425,.159,.041],[-3.794,2.449,.234,.067],
		[-3.736,2.482,.235,.085],[-3.664,2.514,.199,.094],[-3.57,2.53,.183,.108],
		[-3.497,2.518,.162,.049],[-3.397,2.514,.114,.016]],3,"beak",0.,20,false,3)
	ring([[-3.811,2.368,.014,.003],[-3.778,2.367,.161,.039],[-3.698,2.383,.193,.05],
		[-3.54,2.408,.15,.058],[-3.406,2.434,.131,.064],[-3.265,2.457,.144,.083],
		[-3.14,2.467,.19,.115],[-3.015,2.467,.213,.127],[-2.879,2.49,.233,.15],
		[-2.737,2.523,.217,.153],[-2.626,2.539,.158,.117],[-2.592,2.54,.016,.006]],4,"jaw",0.,18)
	ring([[-3.82,2.39,.08,.008],[-3.734,2.422,.194,.011],[-3.541,2.451,.157,.021],
		[-3.411,2.47,.152,.026],[-3.26,2.493,.149,.022],[-3.096,2.528,.182,.032],
		[-2.962,2.565,.18,.027]],4,"361e1c",0.,14)
	ring([[-3.318,2.515,.02,.017],[-3.253,2.518,.099,.042],[-3.151,2.524,.143,.077],
		[-3.039,2.549,.18,.092],[-2.925,2.63,.181,.106],[-2.836,2.66,.029,.076]],3,"gums")
	for side in [-1.,1.]:
		# The lower orbit sits in a raised bony rim. Each eye can blink.
		oval(.236*side,2.791,-3.006,.04,.082,.099,"422d21")
		oval(.25*side,2.786,-3.006,.034,.069,.087,"211911")
		eye(.269*side,2.789,-3.006,.023,.049,.057,"da9133")
		eye(.284*side,2.789,-3.009,.013,.034,.035,"170f0b")
		eye(.295*side,2.805,-3.027,.004,.007,.009,"ffecbe")
		ring([[-3.16,2.802,.001,.001],[-3.095,2.837,.029,.026],[-3.008,2.857,.056,.035],
			[-2.924,2.855,.044,.031],[-2.796,2.859,.023,.022],[-2.743,2.851,.001,.001]],3,"fold",side*.23,12)
		# Swept cheekbone and lower rim of the orbit.
		ring([[-3.113,2.664,.001,.001],[-3.044,2.667,.049,.023],[-2.962,2.68,.071,.04],
			[-2.844,2.704,.072,.051],[-2.707,2.75,.048,.038],[-2.615,2.79,.001,.001]],3,"fold",side*.221,12)
		oval(.17*side,2.604,-3.483,.023,.041,.102,"96582c")
		oval(.188*side,2.604,-3.486,.012,.026,.066,"2b1c15")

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
