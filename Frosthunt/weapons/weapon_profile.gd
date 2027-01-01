class_name WeaponProfile
extends Resource

@export_group("Identity")
@export var title="Rifle"
@export var view_model:PackedScene=preload("res://models/carbine/carbine.glb")
@export var world_model:PackedScene
@export_range(.05,5.,.01) var model_scale=.82
@export var rest_position=Vector3(.182,-.18,-.25)
@export var rest_rotation=Vector3(.076,-.167,0)
@export var sprint_yaw=0.29
@export var sight_position=Vector3(0,-.069,-.24)
@export var muzzle=Vector3(0,.022,-1.01)
@export var ejection_port=Vector3(.035,.059,-.154)
@export var action_node:NodePath=^"Bolt"
@export var action_travel=Vector3(0,0,.111)
@export var action_rotation=Vector3(0,0,1.16)

@export_group("Handling")
@export_range(.5,18.,.05) var weight_kg=3.7
## Relative game power. The standard carbine is 1.0.
@export_range(.1,3.,.05) var power=1.
@export_range(.3,2.,.01) var handling=1.
@export_range(15.,72.,1.) var aim_fov=47.
@export_range(0.,3.,.05) var recoil_gain=1.
@export_range(0.,2.,.05) var shake_gain=1.
@export_range(0.,.1,.0001) var hip_spread=.017
@export_range(0.,.05,.0001) var sight_spread=.001

@export_group("Action")
@export_range(1,100,1) var capacity=5
@export_range(.08,3.,.01) var interval=.91
@export var pistol_grip=false
## Hand anchors in the unscaled view model for grip-fed weapons.
@export var grip_offset=Vector3(.014,-.059,-.054)
@export var brace_offset=Vector3(.04,-.069,.58)
@export var rack_offset=Vector3(.025,.024,.58)
@export var manual_action=true
@export var eject_brass=true
@export var automatic=false
@export var single_load=true
@export_range(.1,6.,.01) var reload_first=.66
@export_range(.1,4.,.01) var reload_next=.56
@export_range(30.,1500.,1.) var projectile_speed=315.
@export_range(0.,200.,1.) var zero_distance=34.
@export_range(0.,2.,.01) var penetration=1.

@export_group("Sound")
@export var report:AudioStream=preload("res://weapons/crack.wav")
@export var low_end:AudioStream=preload("res://weapons/body.wav")
@export var reflection:AudioStream=preload("res://weapons/echo.wav")
@export var mechanism:AudioStream=preload("res://audio/weapons/bolt.wav")
@export_range(-24.,6.,.5) var volume_db=0.
@export_range(.5,1.5,.01) var pitch_scale=1.
@export_range(0.,250.,1.) var noise_radius=113.

func inertia()->float:
	return sqrt(clampf(weight_kg,.5,18.)/3.7)
func ads_time()->float:
	return clampf(.275*inertia()/maxf(.3,handling),.11,.9)
func draw_time()->float:
	return clampf(.41*inertia()/maxf(.3,handling),.18,1.25)
func impulse()->float:
	return clampf(power/pow(inertia(),1.34),.1,2.65)
func report_pitch()->float:
	return clampf(pitch_scale*pow(power,-.125)*pow(inertia(),-.14),.56,1.6)
func loudness()->float:
	return volume_db+clampf(linear_to_db(sqrt(power)),-9.,3.)
## Game mass in grams per projectile, including each separate pellet.
@export_range(.1,150.,.1) var projectile_grams=10.
@export_range(0.,.02,.0001) var drag_per_metre=.0012
func delivered_impulse(speed,metres,transfer):
	return projectile_grams*.001*speed*exp(-drag_per_metre*metres)*clampf(transfer,0.,1.)
# Exaggerate the shove for readability. Even a pass-through displaces
# tissue. Preserve the original transfer estimate for the rest of the hit.
func impact_strength(speed,metres,transfer):
	return impact_gain*delivered_impulse(speed,metres,lerpf(.38,1.,transfer))

# Gameplay velocity, with softer mass scaling than a literal collision.
static func knockback(momentum:Vector3,mass:float)->Vector3:
	var gain=2.85/pow(maxf(7.,mass),.36)
	var push=momentum*gain
	var lift=smoothstep(2.,10.,push.length())*1.85
	return push.limit_length(11.)+Vector3.UP*lift

func audible_range()->float:
	return hearing_metres if hearing_metres>=0. else noise_radius*sqrt(power)
func fresh_ammo()->int:
	return maxi(1,capacity)

@export_group("Optics and ammunition")
@export var scoped=false
@export_range(1,16,1) var projectiles=1
@export_range(0.,.16,.001) var cone=.0
@export_range(.01,1.,.01) var pellet_power=1.
@export var break_action=false
@export var closure:AudioStream
@export_range(.3,2.,.01) var brass_size=1.

@export_group("Trigger")
## One press fires this many rounds. Interval separates rounds within the burst.
@export_range(1,12,1) var burst_count=1
@export var burst_recovery=.32
@export var burst_climb=.011
@export var burst_scatter=.008
## A charged shot inherits the equipped model and uses its own shot profile.
@export var charge_profile:WeaponProfile
@export var charge_seconds=1.4
@export var windup:AudioStream
@export var windup_radius=48.
@export_range(1,100,1) var ammo_cost=1
@export var heat_per_shot=0.
@export var cooling_rate=.16
@export var vent_seconds=2.4
@export var vent_sound:AudioStream

@export_group("Impact and effects")
@export_range(.1,3.,.05) var impact_gain=1.
@export var energy_bolt=false
## Radius of thermal damage around first contact, in metres.
@export_range(.01,1.,.01) var burn_radius=.16
@export var gravity_scale=1.
@export var bleed_scale=1.
## Tissue damage can be tuned independently of depth and organ bonuses.
@export var tissue_damage_scale=1.
## Soft rounds stop at the skull and can wound only the first organ.
@export var soft_round=false
## Maximum HP lost to bleeding per wound. Negative means unlimited.
@export var bleed_limit=-1.
@export var stagger_seconds=0.
## A negative value preserves the traditional power-based calculation.
@export var damage_power=-1.
@export var hearing_metres=-1.
@export var mixed_report=false

func wound_power():
	return (damage_power if damage_power>=0. else power)*pellet_power


func valid_action()->bool:
	if capacity<ammo_cost or ammo_cost<1 or burst_count<1 or interval<=0. or projectile_speed<=0. or power<=0.:return false
	if burst_count>1 and (automatic or burst_recovery<=0. or charge_profile!=null):return false
	if vent_seconds<=0. or cooling_rate<0.:return false
	if charge_profile:
		if automatic or charge_seconds<=0. or charge_profile.charge_profile!=null:return false
		if charge_profile.ammo_cost>capacity or not charge_profile.valid_action():return false
	return true
