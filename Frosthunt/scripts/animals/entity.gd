extends RefCounted
const Navigation=preload("res://scripts/animals/navigation.gd")
# Keep the dictionary contract used by hunters, diagnostics and the range.
# Allocate fresh wounds, tracks, perception and movement for every life.
static func create(i,kind,p,state):
	return {navigation=Navigation.new(),activity=0,swim=0.,wade=0.,p=p,waypoint=p,steering=Vector3.ZERO,home=p,
		a=randf()*TAU,hp=100,wounds=[],mobility=1.,goal=p,mem=0.,speed=0.,cool=0.,
		charge=0.,side=1 if i%2 else -1,arc=randf_range(.075,.155),steer=0.,phase=0.,dead=0.,cry=0.,id=i,species=kind.key,kind=kind,partner=-1,
		prey=0,life=0,fury=0.,lunge=0.,reaction=0.,stun=0.,avoid=0.,traces={},look=0.,pause9=0.,track=Vector3.ZERO,fresh=0.,
		attack=-1,check=0.,commit=0.,hunt=state,
		print_step=0,last_print=Vector3.INF,print_gap=0.,last_drop=Vector3.INF,drop_gap=0.,drip=.16,since_drop=1.,
		sneak=0.,flinch=Vector3.ZERO,flinch_time=0.}
