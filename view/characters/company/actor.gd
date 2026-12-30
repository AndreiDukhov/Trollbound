extends Node3D

# Rig and skin are generated once by tools/bake_companies.gd. The source GLBs
# face +Z, while the old multipart models used for goblin raids face -Z.
const Unit := preload("res://simulation/unit_state.gd")
const RepairSparks := preload("res://view/characters/company/repair_sparks.gd")
const InfantryMotion := preload("res://view/characters/company/infantry_motion.gd")
const ENGINEERS := [
	preload("res://view/characters/company/engineer1.scn"),
	preload("res://view/characters/company/engineer2.scn"),
	preload("res://view/characters/company/engineer3.scn"),
]
const INFANTRY := [
	preload("res://view/characters/company/infantry1.scn"),
	preload("res://view/characters/company/infantry2.scn"),
	preload("res://view/characters/company/infantry3.scn"),
	preload("res://view/characters/company/infantry4.scn"),
]
const REPAIR_PERIOD := .68

var unit: Unit
var skeleton: Skeleton3D
var weapon: Node3D
var shield: Node3D
var tier: int
var engineer: bool
var machine: bool
var weight: float
var _bones := {}
var _phase := 0.0
var _stride := 0.0
var _last_time := -1.0
var _started_work := -1.0
var _last_contact := -1
var _ground: Vector3
var _side: float
var _falling := false
var _deploy := 0.0
var _tool_cycle := 0.0
const ArtificerPack := preload("res://view/characters/company/artificer_pack.gd")
var _pack: ArtificerPack
var _panel_inset := 0.0
var _sparks: RepairSparks
var _combat: InfantryMotion


func setup(is_engineer: bool, rank: int, team: Color, profile: Dictionary) -> void:
	engineer = is_engineer
	tier = rank
	machine = engineer and tier == 3
	weight = profile.weight
	set_meta("model_height", profile.height)
	set_meta("pick_radius", profile.radius)
	var pool := ENGINEERS if engineer else INFANTRY
	skeleton = pool[rank-1].instantiate()
	add_child(skeleton)
	skeleton.scale = Vector3.ONE * float(profile.height)
	for index in skeleton.get_bone_count():
		_bones[skeleton.get_bone_name(index)] = index
	_ground = skeleton.get_bone_rest(_bones.Root).origin
	_side = 1.0 if get_instance_id()%2 else -1.0
	var model: MeshInstance3D = skeleton.get_node("Model")
	model.set_instance_shader_parameter("heraldry", team)
	model.extra_cull_margin = .45
	if engineer and tier >= 2:
		_sparks = RepairSparks.new()
		skeleton.add_child(_sparks)
	if engineer and tier == 2:
		_pack = ArtificerPack.new(skeleton)
	if not machine:
		weapon = Node3D.new()
		skeleton.add_child(weapon)
		if not engineer:
			shield = Node3D.new()
			skeleton.add_child(shield)
			_combat = InfantryMotion.new(skeleton,_bones,weapon,shield,tier)
			_combat.animate(0,0,0,false,-1.0,INF,0)
			return
	_pose(0,0,0,0)


func _turn(bone: String, axis: Vector3, angle: float) -> void:
	skeleton.set_bone_pose_rotation(_bones[bone], Quaternion(axis,angle))


# Motion comes from the interpolated simulation, never from animation root motion.
# Returns true on a hammer contact so the local sound follows the tool.
func advance(movement: Vector2, work: Vector2, facing: Vector2, seconds: float, swing_age: float, recessed_panel := false, until_hit := INF) -> bool:
	if _falling:
		return false
	var dt := clampf(seconds-_last_time,0,.16) if _last_time >= 0.0 else 0.0
	_last_time = seconds
	var moving := not movement.is_zero_approx()
	var working := not moving and not work.is_zero_approx()
	var strike := not engineer and swing_age >= 0.0 and swing_age < .26
	var heading := movement if moving else work
	if not engineer and not facing.is_zero_approx() and (strike or (not moving and until_hit < .35)):
		heading = facing
	if not heading.is_zero_approx():
		var desired := atan2(heading.x,heading.y)
		rotation.y = desired if dt <= 0.0 else lerp_angle(rotation.y,desired,1.0-exp(-dt*(36.0 if strike else 20.0)))
	if _combat:
		_combat.animate(seconds,dt,unit.speed if unit else 4.5,moving,swing_age,until_hit,unit.health if unit else 0.0)
		return false
	_stride = move_toward(_stride,1.0 if moving else 0.0,dt*13.0)
	if moving:
		var speed := unit.speed if unit != null else 4.5
		_phase = fmod(_phase+dt*TAU*speed/(1.55+weight*.65),TAU)
	var contact := false
	var pull := 0.0
	var push := 0.0
	if working:
		if _started_work < 0:
			_started_work = seconds
			_last_contact = -1
		var cycles := (seconds-_started_work)/REPAIR_PERIOD
		_tool_cycle = fposmod(cycles,2.0)
		var t := fposmod(cycles,1.0)
		pull = smoothstep(0,.35,t)*(1.0-smoothstep(.35,.55,t))
		push = smoothstep(.35,.55,t)*(1.0-smoothstep(.56,1,t))
		var hit := floori(cycles-.55)
		if hit > _last_contact:
			_last_contact = hit
			contact = true
	else:
		_started_work = -1.0
	if engineer and tier >= 2:
		_deploy = move_toward(_deploy,1.0 if working else 0.0,dt*(5.2 if working else 6.0))
		if not machine:
			# The closed gate leaf sits inside the footprint.
			if working:
				_panel_inset = move_toward(_panel_inset,.105 if recessed_panel else 0.0,dt)
			elif _deploy <= 0.0:
				_panel_inset = 0.0
	_pose(seconds,pull,push,0)
	if _sparks:
		if not working or _deploy < 1:
			_sparks.stop()
		elif machine:
			_sparks.hammer(_tool_cycle,skeleton.get_bone_global_pose(_bones.Ram).origin)
		else:
			_sparks.hammer(_tool_cycle,weapon.transform*Vector3(0,.189,.074))
	return contact


func _pose(seconds: float, pull: float, push: float, drop: float) -> void:
	var walk := sin(_phase)*_stride
	var breath := sin(seconds*2.7+_side)*.009*(1.0-_stride)
	var root := _ground
	root.y += breath*.5 + absf(walk)*.021 - push*.024 - drop*.27
	# Brace over the lead foot for the swing. Compensate at the hips below.
	var lunge := 0.0
	if _pack:
		lunge = (.055+.61*_panel_inset)*push
		root.z += lunge
		root.y -= lunge*lunge
	skeleton.set_bone_pose_position(_bones.Root,root)
	var twist := .092*walk+.36*pull-.43*push
	var lean := .12*_stride-.12*pull+.215*push+.36*drop
	var deployed := smoothstep(0,1,_deploy)*(1.0-drop)
	if machine:
		twist = .065*walk+.045*pull-.057*push
		lean = .1*_stride+.053*deployed-.043*pull+.058*push+.36*drop
	elif engineer and tier == 2:
		twist *= -.39
		lean = .12*_stride+.05*deployed-.068*pull+(.19+.93*_panel_inset)*push+.36*drop
	var spine := Quaternion.from_euler(Vector3(lean,twist,walk*.042))
	skeleton.set_bone_pose_rotation(_bones.Spine,spine)
	if not machine:
		skeleton.set_bone_pose_rotation(_bones.Head, Quaternion.from_euler(Vector3(-lean*.48+breath,-twist*.58,0)))
	for side: int in [-1,1]:
		var suffix := "R" if side < 0 else "L"
		var step := walk*side
		var lift := maxf(0.0,cos(_phase)*side)*_stride
		var hip := -.49*step-.28*lift-.14*push*side-drop*.92+2.55*lunge
		var knee := lift*.67+drop*1.35
		_turn("Hip"+suffix,Vector3.RIGHT,hip)
		_turn("Knee"+suffix,Vector3.RIGHT,knee)
		_turn("Foot"+suffix,Vector3.RIGHT,-hip-knee+lift*.19)
		var swing := step*.30 + breath
		var reach := .89
		var spread := 1.30 if weight < 1.1 else 1.22
		if machine:
			spread = 1.16
			reach = 1.21
			# Raise the two cylinders into a parallel working stance. The
			# left arm holds steady while the right shoulder absorbs recoil.
			var brace := .82 if side < 0 else .7
			swing = lerpf(swing,brace,deployed)
			spread += .12*deployed
			if side < 0:
				swing += -.15*pull+.097*push
		elif _pack:
			if side > 0:
				# The prosthetic holds the hammer. Wind up high, strike forwards.
				swing += .23*deployed+1.65*pull+1.32*push
				reach += .13*deployed+.32*pull-.73*push
				spread -= .21*pull
			else:
				swing += .21*push-.32*pull
				reach -= .29
		elif side < 0:
			swing += 1.42*pull+.54*push
			reach += .21*pull-.26*push
			spread -= .19*pull
		else:
			swing += .17*push-.24*pull
		var shoulder := Quaternion(Vector3.RIGHT,-swing)*Quaternion(Vector3.BACK,-side*(spread-drop*.43))
		skeleton.set_bone_pose_rotation(_bones["Arm"+suffix], shoulder)
		var elbow := Quaternion(Vector3.UP,-side*reach)
		if machine and deployed > 0.0:
			# Keep the faces square to the wall while the upper arms brace.
			var aim := Vector3(-side*.215,.045 if side < 0 else .16,1).normalized()
			var local := (spine*shoulder).inverse()*aim
			var align := Quaternion(elbow*Vector3(side,0,0),local)
			elbow = Quaternion.IDENTITY.slerp(align,deployed)*elbow
		skeleton.set_bone_pose_rotation(_bones["Elbow"+suffix],elbow)
		if not machine:
			var holding := side > 0 if _pack else side < 0
			_turn("Grip"+suffix,Vector3.UP,-side*(1.18 if holding else .44))
			_turn("Fingers"+suffix,Vector3.UP,-side*(1.52 if holding else .52))
	if machine:
		_pneumatics(deployed)
		return
	if _pack:
		var back := skeleton.get_bone_global_pose(_bones.Spine)*skeleton.get_bone_global_rest(_bones.Spine).affine_inverse()
		_pack.pose(back,deployed,_tool_cycle,seconds,_panel_inset)
		var grip := skeleton.get_bone_global_pose(_bones.GripL)
		weapon.position = grip.origin+grip.basis.x*.017
		weapon.rotation = Vector3(.28-.35*walk-1.42*pull+.34*push,twist,.06-.13*pull)
		return
	# Keep handle and guard upright relative to the hand during pronation.
	var palm := skeleton.get_bone_global_pose(_bones.GripR).origin
	var angle := .37+.11*walk-.85*pull+1.29*push
	var yaw := twist
	var roll := -.08+.20*pull
	weapon.position = palm+Vector3(.005,0,.012)
	weapon.rotation = Vector3(angle,yaw,roll)


func _pneumatics(deployed: float) -> void:
	# The main impact is at .55, the same instant that advance emits sound.
	var t := fposmod(_tool_cycle,1.0)
	var load_up := smoothstep(.06,.43,t)*(1.0-smoothstep(.43,.55,t))
	var drive := smoothstep(.435,.55,t)*(1.0-smoothstep(.575,.77,t))
	var rebound := smoothstep(.58,.68,t)*(1.0-smoothstep(.68,.92,t))
	var stroke := .102*drive-.033*load_up-.017*rebound
	var rest := skeleton.get_bone_rest(_bones.Ram).origin
	skeleton.set_bone_pose_position(_bones.Ram,rest+Vector3.LEFT*stroke*deployed)
	# Alternate the wrist's turn each stroke. Lock the jaws through impact.
	var turn := smoothstep(.02,.38,t)+.27*smoothstep(.71,.95,t)
	var angle := (turn-.635)*(1.0 if _tool_cycle < 1.0 else -1.0)
	_turn("GripL",Vector3.RIGHT,angle*1.77*deployed)
	var squeeze := smoothstep(.20,.41,t)*(1.0-smoothstep(.67,.89,t))
	var jaw := (.095-.248*squeeze)*deployed
	_turn("JawTop",Vector3.BACK,jaw)
	_turn("JawBottom",Vector3.BACK,-jaw)


func fall() -> void:
	if _falling:
		return
	_falling = true
	if _sparks:
		_sparks.stop()
	var tween := create_tween()
	tween.tween_method(_sink,0.0,1.0,.62)
	tween.tween_interval(.47)
	tween.tween_property(self,"position:y",position.y-float(get_meta("model_height"))*.51,.43)
	tween.tween_callback(queue_free)


func _sink(t: float) -> void:
	_stride = 0.0
	var drop := smoothstep(0.0,.8,t)
	if _combat:
		_combat.collapse(drop,_side)
	else:
		_pose(_last_time,0,0,drop)
	var tip := smoothstep(.22,1.0,t)
	rotation.z = _side * tip * 1.50
	skeleton.position.y = float(get_meta("model_height")) * tip * (.21 if machine else .095)

