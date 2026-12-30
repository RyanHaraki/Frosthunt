# Bake from outputs/ with godot --headless --script art/maps/cover.gd
# Alpha measures the distance into each blade. The cutout can follow
# the central vein when the camera moves inside overlapping foliage.
extends SceneTree
const SIZE=512
var rng=RandomNumberGenerator.new()
var tex=Image.create(SIZE,SIZE,false,Image.FORMAT_RGBA8)
func paint(x,y,edge,light,pigment):
	if x<0 or y<0 or x>=SIZE or y>=SIZE or edge<=0.:return
	var alpha=minf(1.,.42+.58*edge)
	if tex.get_pixel(x,y).a>alpha:return
	var rgb=pigment*(light+rng.randf_range(-.033,.033))
	tex.set_pixel(x,y,Color(rgb,alpha))

func fern():
	for side in [-1,1]:
		for i in 14:
			var row=i/14.
			var base=446.-i*28.5+rng.randf_range(-7.,7.)
			var reach=216.*pow(sin(.61+row*2.47),.67)*rng.randf_range(.86,1.06)
			var rise=rng.randf_range(39.,112.)*(1.-row*.49)
			var width=rng.randf_range(16.,22.)*(1.-.41*row)
			var arch=rng.randf_range(-7.,15.)
			var pigment=Color("50722e").lerp(Color("a7b942"),row*.5+rng.randf_range(-.15,.12))
			for j in int(reach):
				var t=j/reach
				var x=256+side*j
				var mid=base-rise*(.38*t+.62*t*t)-arch*sin(PI*t)
				var radius=width*pow(1.-t,.53)*(.76+.38*sin(PI*t))*(1.+.052*sin(1.1*j))
				for y in range(floori(mid-radius),ceili(mid+radius)):
					var u=(y-mid)/radius
					var vein=.065*cos(1.04*j+abs(u)*5.)+.27*exp(-abs(u)*16.)
					paint(x,y,(1.-abs(u))*(1.-t*t*(.10+.08*sin(i*3.8))),.8-.14*u+.16*t+vein,pigment)
	for y in range(12,SIZE):
		var w=2.25+4.5*y/SIZE
		for x in range(-7,8):
			paint(256+x,y,1.-pow(absf(x)/w,2.),.91+.14*x/w,Color("899541"))

func reeds():
	rng.seed=5149
	for i in 39:
		var foot=rng.randf_range(36.,476.)
		var tilt=rng.randf_range(-114.,114.)
		var length=rng.randf_range(294.,510.)
		var width=rng.randf_range(6.,13.)
		var curl=rng.randf_range(-30.,30.)
		var pigment=Color("546626").lerp(Color("b2a740"),rng.randf())
		for j in int(length):
			var t=j/length
			var mid=foot+tilt*t+curl*t*t
			var radius=width*pow(1.-t,.57)
			for x in range(floori(mid-radius),ceili(mid+radius)):
				var u=(x-mid)/radius
				var ridge=.22*exp(-abs(u)*18.)+.05*cos(u*16.)
				paint(x,SIZE-1-j,1.-abs(u),.55+.49*t+.16*u+ridge,pigment)

func _initialize():
	rng.seed=9781
	for kind in ["fern","reeds"]:
		tex.fill(Color.TRANSPARENT)
		call(kind)
		tex.save_png("Frosthunt/textures/foliage/basin_"+kind+".png")
	quit()
