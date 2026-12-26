extends Node2D
var reader
var yaw=0.
var radius=0.
const GOLD=Color("ffb344")
const FAINT=Color("855c2c")
const PALE=Color("ffe29d")
func label(x,y,s,size,ink):
	draw_string(ThemeDB.fallback_font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,ink)
func _draw():
	draw_rect(Rect2(0,0,320,260),Color("181b14"))
	draw_rect(Rect2(0,0,320,36),Color("47341c"))
	label(11,27,"FH  /  LIDAR",24,PALE)
	label(235,27,"%d M" % int(reader.RANGE),22,GOLD)
	var c=Vector2(160,130)
	for r in [40.,80.]:draw_arc(c,r,0.,TAU,60,FAINT,2.,true)
	for i in 24:
		var dir=Vector2.UP.rotated(i*TAU/24.)
		draw_line(c+dir*74.,c+dir*80.,GOLD if i%6==0 else FAINT,2.)
	if reader.direction!=null:
		var angle=yaw-reader.direction
		var half=deg_to_rad([0.,38.,24.,12.][reader.samples])
		var fan=PackedVector2Array([c])
		for j in 19:fan.append(c+Vector2.UP.rotated(angle+half*(j/9.-1.))*79.)
		draw_colored_polygon(fan,Color("f09d2255"))
		draw_arc(c,79.,angle-PI/2.-half,angle-PI/2.+half,24,GOLD,5.,true)
		draw_line(c,c+Vector2.UP.rotated(angle)*66.,PALE,4.,true)
	if radius<reader.RANGE:draw_arc(c,80.*radius/reader.RANGE,0.,TAU,52,GOLD,2.)
	draw_circle(c,5.,PALE)
	for j in 3:
		draw_rect(Rect2(17,180-j*20,22,12),GOLD if reader.samples>j else FAINT)
	var status="SWEEP" if radius<reader.RANGE else "NO PRINTS"
	if reader.samples>0:status="TRAIL   %03d°" % posmod(roundi(-rad_to_deg(reader.direction)),360)
	label(13,248,status,28,PALE)
	for y in range(0,260,4):draw_line(Vector2(0,y),Vector2(320,y),Color("00000022"))
