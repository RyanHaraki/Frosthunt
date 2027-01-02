@abstract
extends RefCounted
# One behavior object per species per hunt. State that can differ between
# two individuals belongs in the entity, never in the behavior object.
var key:StringName
var title:String
var first=0
var count=0
var trace_radius=5.
var vision_scale=1.
var print_scale=1.
var survey_step=0. # Zero retains the sparse, irregular biped trail.
var print_flags=0
var exam_distance=5.38
var exam_pivot=Vector3(0,1.28,.42)
var caller_plate:Texture2D
var caller_sounds=[]
var caller_range=230.
var sniff_pitch=1.12
var body_radius=.51
var float_depth=1.60
var swim_speed=3.4
var max_grade_squared=INF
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
const Ragdoll=preload("res://scripts/animals/ragdoll.gd")
@abstract func new_ragdoll()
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
func record_feet(trails,d,now):
	trails.biped_step(d,now)

func survey_feet(survey,reader,land,d,p,yaw,side):
	survey.impression(reader,land,d,p,yaw,side,print_width(d.id))

func print_width(i):
	return print_scale*(.39+.085*float((i*17+3)%24)/23.)
func intimidate(_game,_d,_source):pass
func hear_alarm(_d,_source):pass
func bind_game(_game):pass
func on_death(_d):pass

# Each species owns one float per animal in the unreliable pose snapshot.
func encode_pose(d):
	return float(d.activity)
func decode_pose(d,value):
	d.activity=roundi(value)

func fall(game,body,vel):
	var r=body.model
	var wounds=body.wounds
	var cause=body.cause
	var valley=game.valley
	var rag:Ragdoll=new_ragdoll()
	rag.settled.connect(game.resting_animal.bind(body.serial))
	game.add_child(rag)
	if vel!=null:
		rag.setup(r,valley,vel)
		# Only the residual impulse survives into the fall. Delayed bleeding
		# must never replay an old shot.
		var momentum=Vector3.ZERO
		for w in wounds:
			if cause=="Blood loss" or w.age>=.16 or not w.has("contact"):continue
			var c=w.contact
			var impact=c[2]*(1.-w.age/.16)
			momentum+=impact
			rag.strike(c[0],c[1],impact)
		if cause!="Blood loss":rag.shove(momentum)
	else:rag.set_physics_process(false)
	body.rag=rag
func dispose_body(body):
	body.rag.queue_free()
func move_body(game,body,impacts):
	if body.rag.bodies.is_empty():body.rag.setup(body.model,game.valley,Vector3.ZERO)
	var momentum=Vector3.ZERO
	for contact in impacts:
		momentum+=contact[2]
		body.rag.strike(contact[0],contact[1],contact[2])
	body.rag.shove(momentum)
