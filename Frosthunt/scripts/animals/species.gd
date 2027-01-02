@abstract
extends RefCounted
# One behavior object per species per hunt. State that can differ between
# two individuals belongs in the entity, never in the behavior object.
var key:StringName
var title:String
var first=0
var count=0
var trace_radius=5.
var print_scale=1.
var print_flags=0
var exam_distance=5.38
var exam_pivot=Vector3(0,1.28,.42)
var caller_plate:Texture2D
var caller_sounds=[]
var caller_range=230.
var predator=false
var feeding_bones=false
var organs=[]
var sounds={}

# Required lifecycle. The editor rejects incomplete species at load time.
@abstract func roll(game)
@abstract func spawn(game,i)
@abstract func model(parent,reserve,live)
@abstract func think(game,d,dt)
@abstract func startled(game,d,id,incoming,shot,wounded)
@abstract func animate(game,d,r,base,tilt,bank,slope,distance,dt)
@abstract func landmarks(r)
@abstract func center(r)
@abstract func marks(r,hits)
@abstract func capture(r)
@abstract func restore(r,pose)
@abstract func fall(game,body,velocity)
var anatomy
func trace(r,origin,dir,dist):
	return anatomy.trace(r,origin,dir,dist)

func configure(item,offset):
	key=item.key
	title=item.title
	count=item.count
	first=offset
	return self

func setup_sites(game,anchors):
	for a in anchors:game.sites.append(game.valley.ground(a.x,a.y))

func survey_sites(_game,_points):pass
func hear_caller(_game,_d,_source):pass
func play_call(_game,_at,_kind,_listener,_take,_pitch):pass
func ambient(_game,_d):pass
func after_hit(_game,_d,_source):pass
func update_body(_body,_dt):pass
func move_body(_game,_body,_impacts):pass
func dispose_body(_body):pass
func print_width(i):
	return print_scale*(.39+.085*float((i*17+3)%24)/23.)
func hear_alarm(_d,_source):pass
func bind_game(_game):pass
func on_death(_d):pass

# Each species owns one float per animal in the unreliable pose snapshot.
func encode_pose(d):
	return float(d.activity)
func decode_pose(d,value):
	d.activity=roundi(value)
