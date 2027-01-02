extends RefCounted
const Limbs=preload("res://scripts/spino/limbs.gd")
var vertices=PackedVector3Array()
var colors=PackedColorArray()
var uv=PackedVector2Array()
var wrap=PackedVector2Array()
var indices=PackedInt32Array()
var bones=PackedInt32Array()
var weights=PackedFloat32Array()
var normals=PackedVector3Array()

enum {BODY,LEG,ARM,JAW,GUM,TEETH,EYE,NOSTRIL,HORN,TOE,PALATE}

func triangle(a:int,b:int,c:int):
	indices.append_array(PackedInt32Array([a,b,c]))
	var normal=(vertices[c]-vertices[a]).cross(vertices[b]-vertices[a])
	for i in [a,b,c]:normals[i]+=normal

# Interpolate elliptical sections along the spine or down each limb.
# The narrow dorsal ridge shares vertices and weights with the back.
func loft(rows:Array,bone:int,part:int,x:=0.,sides:=16,limb:=false,subdivisions:=2):
	var begin=vertices.size()
	var segments=(rows.size()-1)*subdivisions
	for i in segments+1:
		@warning_ignore("integer_division")
		var j=mini(i/subdivisions,rows.size()-2)
		var c=Vector4.ZERO
		for k in 4:
			c[k]=cubic_interpolate(rows[j][k],rows[j+1][k],rows[maxi(0,j-1)][k],rows[mini(j+2,rows.size()-1)][k],float(i-j*subdivisions)/subdivisions)
		var start=vertices.size()
		for a in sides:
			var angle=TAU*a/sides
			var v=sin(angle)
			var w=cos(angle)
			var p=Vector3(x+w*maxf(.001,c.z),c.y+v*maxf(.001,c.w),c.x)
			if limb:p=Vector3(p.x,c.x,c.y+v*maxf(.001,c.w))
			var high=0.
			if part==BODY and bone==0:
				# Swept spines, fluted sail and laterally compressed tail fin.
				var z=p.z
				if z>-2.18 and z<3.65:
					var height=smoothstep(-2.18,-1.43,z)*(1.-smoothstep(1.74,3.65,z))
					high=pow(maxf(0.,v),24.)*height
					var y=4.55-.19*exp(-pow((z+.41)/.62,2.))+.34*exp(-pow((z-1.25)/.84,2.))
					var rib=cos(24.*z+sin(z*3.)*.37)
					# Worn web between prominent spines and two healed tears.
					var worn=.107*exp(-pow((z+.89)/.092,2.))+.158*exp(-pow((z-1.49)/.086,2.))
					p.y+=high*(y-c.y-c.w+.065*rib-worn)
					p.x*=1.-smoothstep(.76,.98,v)*height*(.58-.083*rib)
					p.z+=high*(.23+z*.065)
				if z>2.3:
					var fin=smoothstep(2.3,4.5,z)
					p.x*=1.-fin*(.62*smoothstep(.12,.87,absf(v))+.17*v)
					p.y+=fin*.018*sin(34.*z)*pow(maxf(0.,v),8.)
				if z<-3.3:
					# A flat palate meets the interlocking conical teeth.
					var muzzle=1.-smoothstep(-4.,-3.6,z)
					p.y-=muzzle*.48*c.w*maxf(0.,-v)*(1.-absf(v))*3.
					var brow=exp(-pow((z+3.69)/.215,2.))
					p.x*=1.+brow*(.23*exp(-pow((v-.55)/.14,2.))-.14*exp(-pow((v-.27)/.17,2.)))
					p.y+=.108*brow*smoothstep(.4,.9,v)
					p.y+=.084*pow(maxf(0.,v),28.)*exp(-pow((z+4.)/.32,2.))
					# Irregular paired ridges lead into the bony brow.
					var nasal=smoothstep(-5.1,-4.55,z)*(1.-smoothstep(-4.03,-3.68,z))
					p.y+=nasal*(.054+.018*cos(38.*z))*exp(-pow((absf(w)-.54)/.21,2.))
				elif z< -1.8:
					p.x*=1.+.036*sin(17.*z+v*7.)-.14*v
			# Seat each upper root beneath the lip and splay the crown.
			if part==TEETH and bone==3:
				p.x+=signf(x)*clampf((rows[2][0]+.012-p.y)*.24,-.033,.036)
			if part==LEG or part==ARM:
				var upper=smoothstep(1.86,3.04,p.y) if part==LEG else smoothstep(1.7,2.74,p.y)
				p.x-=signf(x)*(.49*upper-.022*sin(v*7.+p.y*3.)*smoothstep(.8,1.9,p.y))
			vertices.append(p)
			normals.append(Vector3.ZERO)
			colors.append(Color(.5+.5*v,high,.5+.5*w,part*.1))
			uv.append(Vector2(p.z,p.y))
			wrap.append(Vector2(p.x,smoothstep(.56,.95,absf(v))*(-1. if limb else 1.)))
			bind(p,bone,part,v)
		if i>0:
			for a in sides:
				var k=start+a
				var n=start+(a+1)%sides
				triangle(k-sides,k,n-sides)
				triangle(n-sides,k,n)
	var end=vertices.size()-sides
	for a in range(1,sides-1):
		triangle(begin,begin+a,begin+a+1)
		triangle(end,end+a+1,end+a)

func bind(p:Vector3,bone:int,part:int,v:float):
	var index=float(bone)
	var root=false
	if part==BODY and bone==0:
		index=smoothstep(1.58,2.21,-p.z)+smoothstep(2.21,2.76,-p.z)+smoothstep(2.76,3.33,-p.z)
		if p.z>1.35:
			index=4.+smoothstep(1.35,2.59,p.z)+smoothstep(3.42,4.82,p.z)
			root=index<5.
	if part==LEG:
		index+=smoothstep(-1.65,-1.17,-p.y)+smoothstep(-.9,-.6,-p.y)+smoothstep(-.26,-.135,-p.y)
	if part==ARM:
		index+=smoothstep(-1.64,-1.26,-p.y)+smoothstep(-1.22,-.94,-p.y)+smoothstep(-.88,-.69,-p.y)
	if part==GUM and bone==3:index+=1.-smoothstep(-.33,.31,v)
	var b=floori(index)
	var next=b+1
	var blend=fposmod(index,1.)
	if root:b=0
	if (part==LEG or part==ARM) and p.y>(2.03 if part==LEG else 1.84):
		b=0
		next=bone
		blend=1.-(smoothstep(2.03,2.82,p.y) if part==LEG else smoothstep(1.84,2.51,p.y))
	if blend==0.:next=b
	bones.append_array(PackedInt32Array([b,next,0,0]))
	weights.append_array(PackedFloat32Array([1.-blend,blend,0.,0.]))

func build()->ArrayMesh:
	loft([
		[-5.18,2.65,.008,.012],[-5.15,2.65,.116,.086],[-5.08,2.66,.185,.127],
		[-4.98,2.652,.22,.143],[-4.87,2.65,.212,.136],[-4.75,2.675,.17,.111],
		[-4.62,2.694,.151,.115],[-4.47,2.714,.152,.153],[-4.28,2.754,.173,.197],
		[-4.14,2.77,.197,.216],[-4.04,2.78,.217,.228],[-3.94,2.77,.247,.238],
		[-3.82,2.785,.288,.284],[-3.7,2.8,.313,.34],[-3.59,2.8,.33,.375],
		[-3.46,2.791,.351,.394],[-3.31,2.773,.347,.402],[-3.1,2.753,.335,.405],
		[-2.81,2.674,.358,.441],[-2.48,2.57,.426,.49],[-2.23,2.47,.516,.574],
		[-2.07,2.4,.569,.638],[-1.9,2.34,.629,.718],[-1.74,2.3,.698,.803],
		[-1.58,2.27,.737,.881],[-1.4,2.24,.79,.927],[-1.16,2.211,.819,.967],
		[-.87,2.18,.849,1.01],[-.6,2.164,.862,1.045],[-.31,2.16,.87,1.07],
		[0.,2.203,.883,1.058],[.27,2.265,.867,1.061],[.52,2.317,.838,1.03],
		[.79,2.389,.8,.996],[1.03,2.42,.751,.948],[1.28,2.422,.679,.886],
		[1.55,2.416,.609,.825],[1.81,2.383,.544,.773],[2.04,2.338,.493,.695],
		[2.29,2.302,.436,.64],[2.53,2.261,.377,.591],[2.83,2.227,.337,.537],
		[3.06,2.208,.296,.51],[3.32,2.19,.264,.496],[3.57,2.18,.235,.494],
		[3.95,2.176,.205,.534],[4.39,2.168,.166,.606],[4.91,2.146,.132,.633],
		[5.5,2.124,.102,.614],[6.12,2.1,.078,.559],[6.7,2.081,.064,.441],
		[7.19,2.052,.047,.297],[7.59,2.03,.031,.146],[7.8,2.03,.002,.002]
	],0,BODY,0.,64,false,4)
	head()
	for s in [-1.,1.]:
		rear(s,7 if s<0. else 11)
		front(s,15 if s<0. else 19)
	for i in normals.size():
		var n=normals[i].normalized()
		var part=roundi(colors[i].a*10.)
		if part==LEG or part==ARM:
			var p=vertices[i]
			var high=smoothstep(2.1,2.88,p.y) if part==LEG else smoothstep(1.81,2.64,p.y)
			var rib=Vector3(signf(p.x),.81*(p.y-2.3),.25*signf(p.z)).normalized()
			n=n.lerp(rib,high*.87).normalized()
		normals[i]=n
	var arrays=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=vertices
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_BONES]=bones
	arrays[Mesh.ARRAY_WEIGHTS]=weights
	arrays[Mesh.ARRAY_TEX_UV]=uv
	arrays[Mesh.ARRAY_INDEX]=indices
	arrays[Mesh.ARRAY_TEX_UV2]=wrap
	var mesh=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func head():
	loft([[-5.15,2.479,.008,.009],[-5.11,2.465,.12,.052],[-4.98,2.452,.198,.077],
		[-4.86,2.461,.186,.083],[-4.72,2.487,.144,.074],[-4.56,2.489,.128,.071],
		[-4.31,2.476,.157,.077],[-4.03,2.461,.198,.096],[-3.83,2.44,.26,.135],
		[-3.65,2.464,.293,.151],[-3.48,2.509,.293,.16],[-3.33,2.53,.178,.126],
		[-3.26,2.55,.018,.016]],4,JAW,0.,24,false,3)
	# Palate, tongue and elastic hinge behind the last tooth.
	loft([[-5.123,2.506,.064,.011],[-4.929,2.521,.184,.03],[-4.61,2.563,.132,.029],
		[-4.19,2.549,.151,.039],[-3.82,2.58,.237,.061],[-3.53,2.62,.181,.07]],4,GUM)
	loft([[-5.139,2.55,.046,.02],[-5.04,2.556,.147,.05],[-4.948,2.553,.168,.059],
		[-4.743,2.597,.132,.044],[-4.53,2.61,.104,.056],[-4.18,2.603,.159,.067],
		[-3.943,2.594,.193,.056],[-3.78,2.578,.179,.055]],3,PALATE)
	loft([[-4.1,2.55,.025,.012],[-3.94,2.535,.17,.08],[-3.76,2.55,.247,.123],
		[-3.51,2.61,.23,.146],[-3.38,2.64,.045,.047]],3,GUM)
	for s in [-1.,1.]:
		var eye=[]
		var nostril=[]
		# Lid folds follow the orbital rim while the eye retracts for a blink.
		loft([[-3.878,2.862,.002,.003],[-3.824,2.922,.03,.043],[-3.726,2.971,.061,.052],
			[-3.618,3.016,.077,.07],[-3.477,3.048,.05,.06],[-3.405,3.03,.008,.013]],3,BODY,.274*s,14,false,3)
		loft([[-3.863,2.847,.006,.004],[-3.756,2.812,.03,.024],[-3.654,2.817,.039,.022],
			[-3.517,2.868,.025,.028],[-3.46,2.872,.007,.007]],3,BODY,.278*s,12,false,2)
		for i in 13:
			var angle=i*PI/12.
			eye.append([-3.706-.094*cos(angle),2.891,.049*sin(angle),.06*sin(angle)])
			nostril.append([-4.236-.086*cos(angle),2.822,.022*sin(angle),.043*sin(angle)])
		loft(eye,23 if s<0 else 24,EYE,.275*s,16,false,1)
		loft(nostril,3,NOSTRIL,.17*s,14,false,1)
		# Enlarge the first teeth around the terminal rosette.
		for i in 15:
			var z=-5.123+.082*i+.005*sin(i*2.08)
			var rosette=exp(-pow((z+4.98)/.156,2.))
			var x=.115+.053*rosette+.055*smoothstep(-4.53,-3.96,z)-.048*maxf(0.,1.-i*.93)
			var h=.103+.078*rosette+.024*sin(i*1.67+.5*s)
			if i==9 and s>0.:h*=.43
			var lip=2.576-.041*rosette
			var radius=.025+.007*rosette+.003*sin(i*1.36)
			# Curve the crowns back and turn them slightly out over the jaw.
			loft([[lip+.131,z,.019,.018],[lip+.056,z,radius,radius*1.16],
				[lip-.006,z,radius,radius],[lip-.59*h,z+.009,.014,.017],
				[lip-h,z+.036,.002,.002]],3,TEETH,x*s,10,true,1)
			z+=.043
			loft([[lip+.042+rosette*.036,z+.018,.002,.002],[lip-.012,z,.015,.019],[lip-.067,z,.022,.026],
				[lip-.117,z,.011,.012]],4,TEETH,(x-.031)*s,9,true,1)

func rear(s:float,b:int):
	var x=Limbs.REAR*s
	loft([[3.02,.888,.021,.036],[2.889,.82,.192,.369],[2.68,.774,.324,.571],
		[2.45,.711,.406,.679],[2.1,.553,.427,.693],[1.84,.384,.382,.617],
		[1.58,.267,.322,.504],[1.364,.226,.274,.386],[1.238,.311,.264,.423],
		[1.122,.567,.248,.447],[1.007,.807,.22,.395],[.885,1.024,.174,.285],
		[.742,1.13,.143,.187],[.62,1.082,.14,.165],[.399,.917,.137,.163],
		[.228,.791,.203,.202],[.12,.701,.232,.239],[.038,.653,.159,.164],
		[.021,.62,.048,.05]],b,LEG,x,24,true,3)
	for toe in [-1.,0.,1.]:
		var offset=.135*absf(toe)
		var tx=x+toe*.153
		var first=vertices.size()
		loft([[.044+offset,.09,.053,.045],[.213+offset,.116,.112,.105],
			[.391+offset,.122,.124,.111],[.551+offset,.135,.128,.116],
			[.722,.134,.098,.091],[.814,.129,.016,.021]],b+3,TOE,tx,12)
		loft([[-.106+offset,.059,.007,.008],[-.019+offset,.102,.056,.049],
			[.093+offset,.114,.088,.074],[.19+offset,.098,.087,.067],
			[.244+offset,.082,.026,.027]],b+3,HORN,tx,12)
		for i in range(first,vertices.size()):
			var pivot=Vector3(tx,0.,.75)
			vertices[i]=pivot+(vertices[i]-pivot).rotated(Vector3.UP,-.272*toe)
			normals[i]=normals[i].rotated(Vector3.UP,-.272*toe)

func front(s:float,b:int):
	var x=s*Limbs.FRONT
	loft([[2.82,-1.331,.02,.027],[2.635,-1.36,.16,.29],[2.36,-1.33,.27,.401],
		[2.103,-1.258,.315,.427],[1.87,-1.083,.27,.366],[1.622,-.898,.229,.311],
		[1.445,-.814,.198,.259],[1.325,-.974,.183,.419],[1.239,-1.222,.192,.49],
		[1.14,-1.469,.154,.37],[1.039,-1.699,.126,.219],[.879,-1.838,.134,.171],
		[.736,-1.91,.153,.15],[.65,-1.93,.09,.087],[.618,-1.928,.03,.031]],b,ARM,x,20,true,3)
	# Rounded metacarpal pad carries the load while the fingers curl.
	loft([[-2.083,.71,.022,.013],[-2.03,.71,.14,.092],[-1.934,.71,.196,.119],
		[-1.829,.71,.153,.096],[-1.769,.71,.018,.013]],b+2,TOE,x,16,false,3)
	for finger in [-1.,0.,1.]:
		var tx=x+finger*s*.108
		var h=finger*.061
		var z=-1.894+.044*finger
		loft([[.769,z+.04,.039,.044],[.732,z,.078,.071],[.651+h*.36,z-.028,.073,.061],
			[.57+h*.57,z,.052,.074],[.54+h*.6,z+.006,.021,.028]],b+3,TOE,tx,12,true)
		loft([[.651,z-.04,.035,.058],[.576+h*.4,z-.011,.062,.053],[.449+h,z+.018,.048,.086],
			[.371+h,z+.104,.031,.072],[.327+h,z+.207,.009,.043],[.326+h,z+.279,.002,.002]],b+3,HORN,tx,12,true)
