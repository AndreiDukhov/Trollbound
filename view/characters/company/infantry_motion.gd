extends RefCounted

# The four meshes share a T-pose, but have different limb lengths. All
# distances below are in standing heights, prior to the actor's world scale.
const STRIDE := [1.50, 1.48, 1.30, 1.18]
const WIND_UP := [.18, .16, .245, .29]
const CUT := [.088, .091, .124, .143]
const RECOVER := [.48, .43, .56, .64]
const AxeWake := preload("res://view/characters/company/axe_wake.gd")

var _sk: Skeleton3D
var _bones: Dictionary
var _weapon: Node3D
var _shield: Node3D
var _tier: int
var _index: int
var _root: Vector3
var _thigh: Vector3
var _calf: Vector3
var _upper: float
var _forearm: float
var _phase := 0.0
var _run := 0.0
var _prepare := 0.0
var _primed := 0.0
var _hit_time := -INF
var _alternate := false
var _previous_health := 0.0
var _hurt_time := -INF
var _breath_offset: float
var _axe: MeshInstance3D
var _wake: AxeWake
var _fall_pose: Array[Quaternion] = []
var _fall_root: Vector3
var _fall_weapon: Quaternion
var _fall_shield: Quaternion


func _init(sk: Skeleton3D, bones: Dictionary, weapon: Node3D, shield: Node3D, tier: int) -> void:
	_sk = sk
	_bones = bones
	_weapon = weapon
	_shield = shield
	_tier = tier
	_index = tier - 1
	_root = sk.get_bone_rest(bones.Root).origin
	_thigh = sk.get_bone_rest(bones.KneeR).origin
	_calf = sk.get_bone_rest(bones.FootR).origin
	_upper = sk.get_bone_rest(bones.ElbowR).origin.length()
	_forearm = sk.get_bone_rest(bones.GripR).origin.length()
	_breath_offset = fposmod(float(sk.get_instance_id() % 101) * 2.4, TAU)
	if tier == 4:
		_wake = AxeWake.new()
		sk.add_child(_wake)


func animate(seconds: float, dt: float, speed: float, moving: bool, age: float, until_hit: float, health: float) -> void:
	var cycle: float = STRIDE[_index]
	_run = move_toward(_run, 1.0 if moving else 0.0, dt * 12.0)
	if moving:
		_phase = fposmod(_phase + dt * speed / (cycle * _sk.scale.y), 1.0)
	if health > 0.0 and health < _previous_health:
		_hurt_time = seconds
	_previous_health = health
	var since_hit := seconds - _hurt_time
	var flinch := smoothstep(0,.048,since_hit) * (1.0-smoothstep(.048,.29,since_hit))

	# A fresh attack starts on the hit stamp. On subsequent swings the
	# cooldown gives us time to draw back before the stamp arrives.
	var attacking: bool = age >= 0.0 and age < RECOVER[_index]
	if attacking and absf(seconds - age - _hit_time) > .04:
		_alternate = not _alternate if seconds - _hit_time < 2.0 else false
		_hit_time = seconds - age
		_primed = _prepare
		_prepare = 0.0
	var load_up := 0.0
	var contact := 0.0
	var through := 0.0
	if attacking:
		var cut: float = CUT[_index]
		var draw := cut * .76 * (1.0-_primed)
		var hit := draw + cut * (1.0-.20*_primed)
		var end := hit + cut * .94
		var swing := smoothstep(draw, hit, age)
		var follow := smoothstep(hit, end, age)
		load_up = lerpf(_primed,1.0,smoothstep(0,maxf(.001,draw),age)) * (1.0-swing)
		contact = swing * (1.0-follow)
		through = follow * (1.0-smoothstep(end,RECOVER[_index],age))
	else:
		var anticipate := 0.0
		if not moving and until_hit >= 0.0 and until_hit < WIND_UP[_index]:
			anticipate = 1.0 - smoothstep(0,WIND_UP[_index],until_hit)
		_prepare = move_toward(_prepare,anticipate,dt*11.0)
		load_up = _prepare
	var second := _alternate if attacking else (not _alternate and seconds-_hit_time < 2.0)
	_pose(seconds,load_up,contact,through,second,flinch)
	if _wake:
		_wake.sample(seconds,_weapon.transform,contact > .018)


func _pose(seconds: float, draw: float, hit: float, follow: float, second: bool, flinch: float) -> void:
	var idle := 1.0 - maxf(_run,draw+hit+follow)
	var breath := sin(seconds*2.85+_breath_offset)*idle
	var sway := sin(seconds*1.52+_breath_offset)*idle
	var heavy := _tier >= 3
	var thrust := _tier == 1 or (_tier == 2 and second)
	var wave := cos(TAU*(_phase+.11))*_run
	var brace := hit+.65*follow
	var dip := (.021 if heavy else .014) * draw + (.052 if heavy else .039)*brace
	var root := _root
	root.y -= .016 + dip + _run*(.049-.023*cos(2.0*TAU*(_phase-.14))) - .005*breath
	root.x += .015*wave+.009*sway-.027*draw+.021*brace
	root.z += (.089 if thrust else .065)*brace-.037*draw-.035*flinch
	_sk.set_bone_pose_position(_bones.Root,root)
	_leg("L",1,root,_phase,brace)
	_leg("R",-1,root,fposmod(_phase+.5,1.0),brace)

	var twist := -.11+.126*wave+.045*sway-.40*draw+.47*hit+.67*follow
	var lean := .058+.17*_run+.016*breath-.105*draw+.20*brace-.165*flinch
	var roll := .048*wave+.088*draw-.074*follow+.075*flinch
	var chest := Quaternion.from_euler(Vector3(lean,twist,roll))
	_sk.set_bone_pose_rotation(_bones.Spine,chest)
	_sk.set_bone_pose_rotation(_bones.Head,Quaternion.from_euler(Vector3(
		-.72*lean-.12*flinch,-.78*twist+.11*sway,-.58*roll)))
	# Lead with the shield while drawing back. Clear the cutting arc, then
	# bring the guard up again. A hit reaction never cancels a real swing.
	var block := minf(1.0,draw+.85*flinch)
	var guard := Vector3(.019,-.154,.22) + Vector3(.02*wave,.034*wave,-.052*wave)
	guard += Vector3(-.109,.106,.045)*block + Vector3(.079,-.04,-.086)*brace
	_shield.rotation = Vector3(-.10+.083*wave-.11*block,.31+.24*brace-.28*block,-.11+.15*block)
	_arm("L",1,chest,guard,_shield.basis)
	_shield.position = _sk.get_bone_global_pose(_bones.GripL).origin + _shield.basis.z*.056

	var hand := Vector3(-.055,-.176,.176) + Vector3(-.012*wave,-.036*wave,.090*wave)
	var pitch := .45+.115*wave+.025*breath
	var yaw := -.21
	var bank := .17
	if thrust:
		# A spear stays couched beside the buckler. The short sword only
		# levels for its second attack, then returns to the high guard.
		if _tier == 1:
			pitch += .46-.24*_run
		hand *= 1.0-draw-hit-follow
		hand += Vector3(-.121,-.135,-.054 if _tier == 1 else .018)*draw
		hand += Vector3(.082,-.034 if second else -.092,.323)*hit
		hand += Vector3(.037,-.10,.218)*follow
		pitch += (1.44-pitch)*draw + ((1.38 if second else 1.57)-pitch)*hit + (1.54-pitch)*follow
		yaw += .38*draw+.27*hit+.22*follow
		bank *= 1.0-draw-hit-follow
	else:
		# Rotate the entire cutting plane, keeping the edge tangent to the
		# arc. Heavy weapons finish low and need more time to recover.
		var axe := _tier == 4
		var slope := .63 if _tier == 2 else (.84 if _tier == 3 else .22)
		if second:
			slope = .27 if _tier == 3 else .65
		if heavy:
			bank += .19 if axe else .09
			pitch -= .24
			yaw -= .26 if axe else .045
		hand *= 1.0-draw-hit-follow
		hand += Vector3(-.156,.168 if axe else .065,.052)*draw
		hand += Vector3(.064,.006 if axe else -.031,.305)*hit
		hand += Vector3(.146,-.147,.19)*follow
		bank += (slope-bank)*(draw+hit+follow)
		pitch += ((-.85 if axe else -.43)-pitch)*draw + (1.37-pitch)*hit + ((2.20 if heavy else 2.04)-pitch)*follow
		yaw += (-.12-yaw)*draw + (.074-yaw)*hit + (.22-yaw)*follow
	_weapon.basis = Basis(Vector3.BACK,bank)*Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,pitch)
	_arm("R",-1,chest,hand,_weapon.basis)
	_weapon.position = _sk.get_bone_global_pose(_bones.GripR).origin+_weapon.basis*Vector3(.013,0,.021)
	if _tier == 4:
		if not _axe:
			_axe = _weapon.get_node_or_null("Hilt")
		if _axe:
			_axe.set_instance_shader_parameter("strike_charge",.44*draw+hit+.32*follow)


# Solve the arm in chest space, keeping the elbow outboard and the hand
# on the intended line even as the torso twists behind the weapon.
func _arm(suffix: String, side: int, chest: Quaternion, offset: Vector3, handle: Basis) -> void:
	var direction := chest.inverse()*offset.normalized()
	var distance := clampf(offset.length(),.065,_upper+_forearm-.001)
	var axis := Vector3(side,0,0)
	var pole := chest.inverse()*Vector3(.77*side,-1,-1.16)
	var bend := (pole-direction*pole.dot(direction)).normalized()
	var along := (_upper*_upper-_forearm*_forearm+distance*distance)/(2.0*distance)
	var elbow := direction*along+bend*sqrt(maxf(0,_upper*_upper-along*along))
	var upper := Quaternion(axis,elbow.normalized())
	var forearm := upper.inverse()*(direction*distance-elbow).normalized()
	var rest := _sk.get_bone_rest(_bones["Grip"+suffix]).origin.normalized()
	var lower := Quaternion(rest,forearm)
	# In the exported rest pose the palm faces down, thumb along +Z.
	# Keep it wrapped around the hilt as the cutting plane changes.
	var palm := Basis(side*handle.z,side*handle.x,handle.y).get_rotation_quaternion()
	var fist := (chest*upper).inverse()*palm
	# Share pronation with the forearm instead of twisting the glove alone.
	var aligned := Quaternion(fist*rest,forearm)*fist
	lower = lower.slerp(aligned,.53)
	var wrist := (chest*upper*lower).inverse()*palm
	_sk.set_bone_pose_rotation(_bones["Arm"+suffix],upper)
	_sk.set_bone_pose_rotation(_bones["Elbow"+suffix],lower)
	_sk.set_bone_pose_rotation(_bones["Grip"+suffix],wrist)
	_sk.set_bone_pose_rotation(_bones["Fingers"+suffix],Quaternion(Vector3.BACK,-side*1.82))


# During stance the foot moves back at the unit's own speed. The ankle
# target then arcs forward while the knee folds under the thigh.
func _leg(suffix: String, side: int, root: Vector3, phase: float, brace: float) -> void:
	const STANCE := .28
	var recovery := clampf((phase-STANCE)/(1.0-STANCE),0,1)
	var arc := sin(PI*recovery)
	var step := .5 - phase/STANCE if phase < STANCE else -.5+smoothstep(0,1,recovery)
	var offset := lerpf(side*(.049+.066*brace),step*STANCE*STRIDE[_index],_run)
	var z := offset - root.z
	var height := -_thigh.y-_calf.y+root.y-_root.y - _run*arc*(.102*arc+.071)
	var a := _thigh.length()
	var b := _calf.length()
	var d := clampf(Vector2(height,z).length(),.08,a+b-.0001)
	var hip := -atan2(z,height)-acos(clampf((a*a+d*d-b*b)/(2*a*d),-1,1))
	var knee := PI-acos(clampf((a*a+b*b-d*d)/(2*a*b),-1,1))
	hip += atan2(_thigh.z,-_thigh.y)
	knee += atan2(_calf.z,-_calf.y)-atan2(_thigh.z,-_thigh.y)
	var foot := _run*arc*(.43+.64*cos(PI*recovery))
	_sk.set_bone_pose_rotation(_bones["Hip"+suffix],Quaternion(Vector3.RIGHT,hip))
	_sk.set_bone_pose_rotation(_bones["Knee"+suffix],Quaternion(Vector3.RIGHT,knee))
	_sk.set_bone_pose_rotation(_bones["Foot"+suffix],Quaternion(Vector3.RIGHT,foot-hip-knee))


func collapse(t: float, side: float) -> void:
	if _fall_pose.is_empty():
		for i in _sk.get_bone_count():
			_fall_pose.append(_sk.get_bone_pose_rotation(i))
		_fall_root = _sk.get_bone_pose_position(_bones.Root)
		_fall_weapon = _weapon.quaternion
		_fall_shield = _shield.quaternion
		if _axe:
			_axe.set_instance_shader_parameter("strike_charge",0.0)
			_wake.hide()
	var buckle := smoothstep(0,.72,t)
	_sk.set_bone_pose_position(_bones.Root,_fall_root.lerp(_root+Vector3(0,-.254,-.062),buckle))
	_fade("Spine",Vector3(.56,-side*.21,side*.18),t)
	_fade("Head",Vector3(.34,side*.26,0),t)
	for suffix in ["R","L"]:
		var sign_x := -1 if suffix == "R" else 1
		_fade("Hip"+suffix,Vector3(-1.07+.22*sign_x,0,0),buckle)
		_fade("Knee"+suffix,Vector3(1.86-.21*sign_x,0,0),buckle)
		_fade("Foot"+suffix,Vector3(-.53,0,0),buckle)
		_fade("Arm"+suffix,Vector3(-.46,0,-1.13*sign_x),t)
		_fade("Elbow"+suffix,Vector3(0,-sign_x*.84,0),t)
	_weapon.position = _sk.get_bone_global_pose(_bones.GripR).origin
	_shield.position = _sk.get_bone_global_pose(_bones.GripL).origin
	_weapon.quaternion = _fall_weapon.slerp(Quaternion(Vector3.RIGHT,1.59),t)
	_shield.quaternion = _fall_shield.slerp(Quaternion(Vector3.UP,1.45),t)


func _fade(bone: String, target: Vector3, t: float) -> void:
	var i: int = _bones[bone]
	_sk.set_bone_pose_rotation(i,_fall_pose[i].slerp(Quaternion.from_euler(target),t))

