extends RefCounted

# Loft the skin in rest space. Each contour describes [axis, center, width, depth].
# For a limb the axis is height and the center follows the leg in Z.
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
			var paint := shade(p,v,style)
			if bone>=23:paint.a=.075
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

func triangle(a:int,b:int,c:int) -> void:
	indices.append_array(PackedInt32Array([a,b,c]))
	var normal := (vertices[c]-vertices[a]).cross(vertices[b]-vertices[a])
	for i in [a,b,c]:
		normals[i] += normal

func shade(p:Vector3,v:float,style:String) -> Color:
	var z := p.z
	var y := p.y
	var amber := Color("ad8049")
	var cream := Color("ddc999")
	var bark := Color("503f34")
	var dark := Color("302720")
	var moss := Color("77754b")
	var stripe := sin(9.*z+1.23*sin(2.6*z)+2.3*y+.44*sin(9.*y+z))
	match style:
		"body":
			var level := v+.064*sin(12.*z)+.04*sin(y*14.+z)
			var base := cream.lerp(amber,smoothstep(-.61,-.25,level))
			base = base.lerp(moss,smoothstep(-.13,.42,level))
			var band := smoothstep(.18,.69,stripe)*smoothstep(-.28,.38,level+.15*sin(z*16.))
			base = base.lerp(bark,maxf(band,smoothstep(.65,.96,level)))
			base = base.lerp(cream,.87*smoothstep(.53,.94,cos(z*14.+y*1.2))*(1.-smoothstep(.018,.136,absf(level-.08))))
			base = base.lerp(Color("a9522d"),smoothstep(.96,1.,v)*.76)
			base = base.lerp(bark,(1.-smoothstep(-2.78,-2.47,z))*.48)
			return base
		"leg":
			var leg := bark.lerp(amber,smoothstep(.12,1.19,y)).lerp(moss,smoothstep(1.59,2.13,y))
			var bands := smoothstep(.18,.69,stripe)*smoothstep(1.24,2.26,y)
			return leg.lerp(bark,bands)
		"gums":
			return Color("662c28")
		"skull":
			var base := cream.lerp(amber,smoothstep(2.50,2.71,y))
			base = base.lerp(bark,smoothstep(2.66,2.76,y)*(1.-smoothstep(2.86,2.92,y)))
			return base.lerp(Color("bc582d"),smoothstep(2.91,3.03,y))
		"crest":
			var base := Color("b84826").lerp(Color("f39240"),smoothstep(-.35,.81,v))
			base = base.lerp(bark,smoothstep(-2.20,-2.04,z))
			return base.lerp(cream,smoothstep(-1.96,-1.89,z))
		"beak":
			return dark.lerp(Color("85735a"),smoothstep(-.62,.82,v))
		"jaw":
			return cream.lerp(amber,smoothstep(-.15,.66,v)).lerp(Color("655444"),1.-smoothstep(-3.64,-3.46,z))
		"toes":
			return bark.lerp(Color("89633e"),smoothstep(-.33,.81,v))
		"claw":
			return Color("312921").lerp(Color("8d7965"),smoothstep(-.62,.87,v))
	return Color(style)

func build() -> ArrayMesh:
	ring([
		[-3.05,2.77,.02,.03],[-2.87,2.72,.195,.218],[-2.67,2.62,.251,.31],
		[-2.43,2.47,.31,.356],[-2.13,2.29,.34,.421],[-1.9,2.15,.365,.476],
		[-1.61,1.99,.437,.53],[-1.27,1.856,.526,.627],[-.91,1.79,.579,.761],
		[-.45,1.78,.673,.858],[.16,1.82,.716,.89],[.66,1.93,.66,.869],
		[.96,1.989,.566,.761],[1.31,2.04,.44,.558],[1.77,1.994,.35,.46],
		[2.28,1.887,.256,.36],[2.86,1.704,.204,.282],[3.51,1.534,.14,.211],
		[4.1,1.398,.096,.153],[4.66,1.349,.048,.084],[5.2,1.37,.002,.003]
	],0,"body",0.,26,false,4)
	# Cheek, upper bill and hinged lower jaw.
	ring([[-3.66,2.54,.04,.024],[-3.54,2.56,.135,.089],[-3.36,2.61,.137,.134],
		[-3.18,2.69,.17,.177],[-3.05,2.722,.23,.241],[-2.93,2.746,.251,.275],
		[-2.8,2.78,.239,.241],[-2.65,2.83,.146,.14],[-2.6,2.84,.022,.014]],3,"skull",0.,20, false,3)
	ring([[-3.816,2.48,.006,.004],[-3.788,2.49,.154,.032],[-3.72,2.51,.207,.06],
		[-3.60,2.532,.184,.078],[-3.49,2.538,.146,.071],[-3.39,2.54,.054,.024]],3,"beak",0.,18)
	ring([[-3.764,2.434,.006,.002],[-3.694,2.430,.177,.036],[-3.53,2.437,.147,.043],
		[-3.38,2.459,.13,.046],[-3.15,2.479,.162,.072],[-2.96,2.526,.207,.112],
		[-2.79,2.615,.172,.095],[-2.7,2.683,.032,.015]],4,"jaw",0.,18)
	ring([[-3.75,2.452,.012,.002],[-3.65,2.459,.148,.013],[-3.38,2.496,.117,.017],[-3.,2.55,.17,.03]],4,"733c3c")
	ring([[-3.23,2.511,.001,.006],[-3.195,2.518,.067,.026],[-3.138,2.523,.118,.042],
		[-3.038,2.574,.137,.082],[-2.92,2.625,.016,.043]],3,"gums")
	ring([[-3.1,2.91,.042,.028],[-2.99,2.947,.165,.115],[-2.814,3.039,.171,.15],
		[-2.57,3.154,.134,.142],[-2.31,3.264,.109,.13],[-2.06,3.339,.096,.126],
		[-1.922,3.367,.082,.107],[-1.845,3.368,.057,.075],[-1.81,3.363,.003,.003]],3,"crest",0.,16,false,3)
	for s in [-1.,1.]:
		oval(.225*s,2.795,-3.006,.031,.085,.098,"352319")
		eye(.25*s,2.789,-3.006,.02,.045,.054,"c7792b")
		eye(.268*s,2.789,-3.01,.009,.033,.032,"110f0c")
		eye(.275*s,2.803,-3.028,.004,.007,.008,"fff5dc")
		oval(.211*s,2.858,-2.99,.041,.034,.132,"b58855")
		oval(.127*s,2.618,-3.44,.023,.031,.092,"754529")
		oval(.146*s,2.614,-3.444,.01,.018,.063,"241912")
		ring([[-2.98,2.954,.003,.01],[-2.82,3.044,.023,.019],[-2.58,3.156,.011,.011],[-2.55,3.172,.001,.001]],3,"723320",s*.139,8)
		leg(s,true,7 if s<0. else 11)
		leg(s,false,15 if s<0. else 19)
	for i in normals.size():
		normals[i] = normals[i].normalized()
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

func leg(s:float,rear:bool,b:int) -> void:
	var x := s*(.463 if rear else .425)
	if rear:
		ring([[2.38,.69,.01,.014],[2.266,.72,.163,.29],[2.13,.682,.251,.423],
		[1.86,.57,.329,.474],[1.54,.366,.295,.407],[1.24,.23,.241,.295],
		[1.082,.273,.201,.244],[.906,.563,.199,.303],[.741,.788,.166,.224],
		[.57,.94,.129,.149],[.46,.89,.116,.118],[.27,.765,.139,.138],
		[.158,.724,.172,.159],[.064,.706,.166,.156],[.038,.655,.09,.022]],b,"leg",x,16,true)
	else:
		ring([[2.179,-.971,.01,.012],[1.966,-.993,.135,.202],[1.7,-1.069,.172,.235],
		[1.389,-.992,.166,.216],[1.124,-.848,.151,.163],[.91,-.83,.138,.146],
		[.686,-.969,.113,.136],[.414,-1.118,.084,.102],[.247,-1.18,.103,.096],
		[.121,-1.193,.124,.12],[.026,-1.21,.115,.108],[.022,-1.22,.02,.02]],b,"leg",x,14,true)
	var z := .704 if rear else -1.19
	var size := 1. if rear else .643
	for toe in [-1.,0.,1.]:
		var dx:float = x+toe*.136*size
		var dz:float = z+absf(toe)*.069*size
		ring([[dz-.439*size,.074*size,.018*size,.016*size],[dz-.322*size,.089*size,.084*size,.078*size],
			[dz-.14*size,.119*size,.103*size,.108*size],[dz,.119*size,.077*size,.099*size],[dz+.081*size,.11*size,.01,.01]],b+3,"toes",dx,10)
		ring([[dz-.495*size,.062*size,.007*size,.007*size],[dz-.447*size,.072*size,.065*size,.054*size],
			[dz-.363*size,.085*size,.067*size,.067*size],[dz-.32*size,.084*size,.009,.009]],b+3,"claw",dx,10)
