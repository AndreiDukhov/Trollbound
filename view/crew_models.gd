extends RefCounted

const CompanyActor := preload("res://view/characters/company/actor.gd")
const LONGSWORD := preload("res://view/characters/company/longsword.res")
const POWER_AXE := preload("res://view/characters/company/power_axe.res")
const Details := preload("res://view/scene_details.gd")
const Character := preload("res://view/character_mesh.gd")
const Surface := preload("res://view/model_surface.gd")
const Finish := Surface.Finish
const SKIN := Color("#d3aa88")
const LEATHER := Color("#664b3b")
const DARK_IRON := Color("#303e48")
const STEEL := Color("#8c9ca3")
const BRASS := Color("#bf9156")
const GOLD := Color("#efb657")
const WOOD := Color("#78583e")

const ENGINEERS := ["Joiner", "Artificer", "RepairMech"]
const INFANTRY := ["Militia", "Swordsman", "SiegeKnight", "CitadelGuardian"]
const PROFILES := {
	"Joiner": {"height": 1.09, "radius": 0.30, "weight": 0.78},
	"Artificer": {"height": 1.32, "radius": 0.28, "weight": 0.80},
	"RepairMech": {"height": 1.47, "radius": 0.43, "weight": 1.24},
	"Militia": {"height": 1.27, "radius": 0.26, "weight": 0.70},
	"Swordsman": {"height": 1.36, "radius": 0.31, "weight": 0.92},
	"SiegeKnight": {"height": 1.62, "radius": 0.43, "weight": 1.48},
	"CitadelGuardian": {"height": 2.19, "radius": 0.47, "weight": 1.68},
	"Goblin": {"height": 0.79, "radius": 0.24, "hip": 0.34, "stance": 0.09, "knee": 0.155, "shoulder": Vector2(0.145, 0.23), "elbow": 0.14, "weight": 0.6}
}


static func make(parent: Node3D, engineer: bool, tier: int, team: Color) -> CompanyActor:
	var roster := ENGINEERS if engineer else INFANTRY
	var rank := clampi(tier,1,roster.size())
	var model: String = roster[rank-1]
	var rig := CompanyActor.new()
	rig.name = model
	parent.add_child(rig)
	rig.setup(engineer,rank,team,PROFILES[model])
	if not rig.machine:
		if engineer:
			_repair_hammer(rig.weapon,rank)
		else:
			_equip_soldier(rig,team)
	return rig


# Equipment has its own grip so it can move independently of the glove.
static func _repair_hammer(grip: Node3D, rank: int) -> void:
	grip.name = "RepairHammer"
	if rank == 2:
		var hammer := MeshInstance3D.new()
		hammer.mesh = preload("res://view/characters/company/artificer_mallet.res")
		hammer.rotation.y = -PI*.5
		grip.add_child(hammer)
		return
	var length := .235
	Details._frustum(grip,Vector3.UP*(length-.072)*.5,.015,.013,length+.072,WOOD,10)
	Details._frustum(grip,Vector3.DOWN*.006,.019,.018,.118,LEATHER,10)
	Details._frustum(grip,Vector3.DOWN*.073,.023,.019,.021,BRASS,10)
	var head := _mount(grip,Vector3.UP*length,"Head")
	Details._box(head,Vector3.ZERO,Vector3(.080,.090,.145),WOOD)
	for side: int in [-1,1]:
		var cap := Details._frustum(head,Vector3(0,0,side*.079),.054,.064,.03,STEEL,8)
		cap.rotation.x = side*PI*.5
		var metal := cap.material_override as StandardMaterial3D
		metal.albedo_color = Color(1.63,1.68,1.76)
		metal.metallic = .41
		metal.roughness = .36
		var band := Details._frustum(head,Vector3(0,0,side*.056),.06,.06,.012,GOLD.darkened(.13),8)
		band.rotation.x = PI*.5


static func _equip_soldier(rig: CompanyActor, team: Color) -> void:
	var grip := rig.weapon
	var shield := rig.shield
	match rig.tier:
		1:
			grip.name = "Spear"
			Details._frustum(grip,Vector3.UP*.100,.011,.014,.89,WOOD,10)
			Details._frustum(grip,Vector3.UP*.537,.018,.014,.068,BRASS,10)
			Details._frustum(grip,Vector3.DOWN*.338,.016,.010,.048,DARK_IRON,8)
			_panel(grip, Vector3.UP*.625,.092,.164,[Vector2(0,.5),Vector2(.49,-.08),Vector2(.21,-.5),
				Vector2(-.21,-.5),Vector2(-.49,-.08)],STEEL.lightened(.22),.018)
			shield.name = "Buckler"
			Details._frustum(shield,Vector3.ZERO,.121,.121,.028,GOLD,24).rotation.x = PI*.5
			var disk := Details._frustum(shield,Vector3.BACK*.014,.110,.110,.018,team.darkened(.25),24)
			disk.rotation.x = PI*.5
			Surface.paint(disk,Finish.TIMBER)
			_sun(shield,.084,.026,false)
			return
		2:
			grip.name = "Sword"
			var guard := _mount(grip,Vector3.ZERO,"Hilt")
			guard.rotation.x = PI*.5
			_blade(guard,.37,.068,STEEL.lightened(.19))
			Details._frustum(guard,Vector3(0,0,.129),.028,.018,.035,GOLD.darkened(.12),8).rotation.x = PI*.5
			Details._ellipsoid(guard,Vector3(0,0,-.082),Vector3(.052,.073,.052),GOLD)
		3,4:
			grip.name = "Longsword" if rig.tier == 3 else "PowerAxe"
			var weapon := MeshInstance3D.new()
			weapon.name = "Hilt"
			weapon.mesh = LONGSWORD if rig.tier == 3 else POWER_AXE
			# Model +X is the cutting edge. The rig strikes towards +Z.
			weapon.rotation.y = -PI * .5
			grip.add_child(weapon)
	shield.name = "KiteShield" if rig.tier == 2 else "TowerShield"
	var guard := _mount(shield,Vector3.ZERO,"ShieldFace")
	guard.rotation.y = PI
	_shield(guard,.247 if rig.tier == 2 else .294,.390 if rig.tier == 2 else .476,team,rig.tier)


static func _sun(parent: Node3D, radius: float, z: float, crystal: bool) -> void:
	var outline := PackedVector2Array()
	for i in 16:
		var ray := Vector2.from_angle(i*TAU/16.0)
		outline.append(ray*radius*(1.0 if i%2 == 0 else .44))
	var badge := Details._gear_plate(parent,outline,.009,GOLD)
	badge.rotation.x = PI*.5
	badge.position.z = z
	var mat := badge.material_override as StandardMaterial3D
	mat.albedo_texture = null
	mat.albedo_color = GOLD
	mat.metallic = .23
	var orb := Details._ellipsoid(parent,Vector3.BACK*(z+.006),Vector3(.8,.8,.41)*radius,Color("#49dfff") if crystal else GOLD.lightened(.24))
	var polish := orb.material_override as StandardMaterial3D
	polish.roughness = .26
	polish.metallic = .31
	if crystal:
		polish.emission_enabled = true
		polish.emission = Color("#008ed0")


static func make_raid(parent: Node3D, amount: int, tier: int) -> Node3D:
	var troop := _mount(parent, Vector3.ZERO, "GoblinRaid")
	troop.set_meta("pick_radius", 0.52)
	troop.set_meta("model_height", 1.15)
	for index: int in range(amount):
		var rig := _jointed_model(troop, "Goblin%d" % index, PROFILES["Goblin"])
		var angle := index * TAU / amount
		rig.position = Vector3(sin(angle), 0.0, -cos(angle)) * 0.34
		var torso: Node3D = rig.get_meta("torso")
		var vest := Color("#6b4935") if tier == 5 else Color("#5d3537")
		_human_limbs(rig, PROFILES["Goblin"], LEATHER, DARK_IRON, 0.084)
		Details._frustum(torso, Vector3(0, 0.115, 0), 0.105, 0.132, 0.29, vest, 6).scale.z = 0.75
		var skin := Color("#9ba869")
		var head := _mount(torso, Vector3(0, 0.327, -0.044), "GoblinHead")
		Character.face(head, Vector3(0.197, 0.180, 0.175), skin, true)
		Details._frustum(head, Vector3(0, 0.067, 0.012), 0.029, 0.110, 0.118, DARK_IRON if tier == 6 else WOOD, 6)
		for side: int in [-1, 1]:
			var ear := Details._frustum(head, Vector3(side * 0.124, 0.016, 0), 0.005, 0.037, 0.131, skin, 4)
			ear.rotation.z = -side * 1.02
		var weapon := _hand(rig, PROFILES["Goblin"], 1, "RaidBlade")
		_blade(weapon, 0.27, 0.068, BRASS if tier == 6 else STEEL)
	return troop


static func animate_raid(troop: Node3D, motion: Vector2, facing: Vector2, tick: float, swing: int) -> void:
	for index: int in range(troop.get_child_count()):
		var goblin := troop.get_child(index) as Node3D
		Details.animate_unit(goblin, motion, facing, tick + index * 0.58)
		var age := tick - swing - index * 0.54
		if age >= 0.0 and age < 8.0:
			Details.animate_swing(goblin, facing, clampf((age + 1.5) / 8.0, 0.0, 1.0), 0.30)


static func _jointed_model(parent: Node3D, model: String, profile: Dictionary) -> Node3D:
	var rig := _mount(parent, Vector3.ZERO, model)
	rig.rotation.y = PI
	var hip: float = profile["hip"]
	var shoulder: Vector2 = profile["shoulder"]
	var torso := _mount(rig, Vector3.UP * hip, "Torso")
	var legs: Array[Node3D] = []
	var knees: Array[Node3D] = []
	var arms: Array[Node3D] = []
	var elbows: Array[Node3D] = []
	for side: int in [-1, 1]:
		var suffix := "Left" if side < 0 else "Right"
		var leg := _mount(rig, Vector3(side * float(profile["stance"]), hip, 0), suffix + "Hip")
		legs.append(leg)
		knees.append(_mount(leg, Vector3.DOWN * float(profile["knee"]), suffix + "Knee"))
		var arm := _mount(torso, Vector3(shoulder.x * side, shoulder.y, 0), suffix + "Shoulder")
		arms.append(arm)
		elbows.append(_mount(arm, Vector3.DOWN * float(profile["elbow"]), suffix + "Elbow"))
	Details.bind_unit_pose(rig, torso, legs, knees, arms, elbows, float(profile["weight"]))
	rig.set_meta("pick_radius", profile["radius"])
	rig.set_meta("model_height", profile["height"])
	return rig


static func _human_limbs(rig: Node3D, profile: Dictionary, sleeves: Color, pants: Color, width: float) -> void:
	var legs: Array = rig.get_meta("legs")
	var knees: Array = rig.get_meta("knees")
	var arms: Array = rig.get_meta("arms")
	var elbows: Array = rig.get_meta("elbows")
	var knee: float = profile["knee"]
	var shin: float = profile["hip"] - knee
	var elbow: float = profile["elbow"]
	for index: int in range(2):
		Character.piece(legs[index], Vector3.DOWN*knee*0.49, Vector3(width*1.24,knee*1.05,width*1.26),"thigh",pants,Finish.LINEN)
		Character.piece(knees[index],Vector3(0,-shin*0.49,-0.01),Vector3(width*1.27,shin,width*1.75),"boot",LEATHER.darkened(0.18),Finish.LEATHER)
		Character.piece(arms[index],Vector3.DOWN*elbow*0.44,Vector3(width*1.19,elbow*1.09,width*1.20),"sleeve",sleeves,Finish.LINEN)
		Character.piece(elbows[index],Vector3.DOWN*elbow*0.38,Vector3(width*0.91,elbow*0.80,width*0.93),"vambrace",LEATHER,Finish.LEATHER)
		Details._ellipsoid(elbows[index], Vector3.DOWN * elbow * 0.83, Vector3(width * 0.74, width * 0.93, width * 0.78), SKIN)


static func _hand(rig: Node3D, profile: Dictionary, index: int, name: String) -> Node3D:
	var elbows: Array = rig.get_meta("elbows")
	return _mount(elbows[index], Vector3.DOWN * float(profile["elbow"]) * 0.82, name)


static func _mount(parent: Node3D, at: Vector3, name: String) -> Node3D:
	var node := Node3D.new()
	node.name = name
	node.position = at
	parent.add_child(node)
	return node


static func _panel(parent: Node3D, at: Vector3, width: float, height: float, points: Array, tint: Color,
		thickness: float = 0.034) -> MeshInstance3D:
	var outline := PackedVector2Array()
	for point: Vector2 in points:
		outline.append(Vector2(point.x * width, point.y * height))
	var panel := Details._gear_plate(parent, outline, thickness, tint)
	panel.position = at
	panel.rotation.x = -PI * 0.5
	# These panels also represent leather and fabric, with a matte surface.
	var material := panel.material_override as StandardMaterial3D
	material.roughness = 0.78
	material.metallic = 0.20
	return panel


static func _blade(grip: Node3D, length: float, width: float, tint: Color) -> void:
	# Roll the entire hilt around the blade axis so its edge leads the swing.
	grip.rotate_object_local(Vector3.BACK, PI * 0.5)
	Details._beam(grip, Vector3(0, 0, 0.136), Vector3(0, 0, -0.09), 0.036, LEATHER)
	Details._box(grip, Vector3(0, 0, -0.082), Vector3(width * 1.55, 0.059, 0.048), BRASS)
	var edge := Details._gear_plate(grip, PackedVector2Array([Vector2(-width * 0.42, 0), Vector2(-width * 0.55, -length * 0.74),
		Vector2(0, -length), Vector2(width * 0.48, -length * 0.77), Vector2(width * 0.48, 0)]), width * 0.31, tint)
	edge.position.z = -0.105
	var mat := edge.material_override as StandardMaterial3D
	mat.albedo_color = Color(1.96,2.1,2.32)
	mat.metallic = .36
	mat.roughness = .32
	Details._beam(grip, Vector3(0, 0.015, -0.114), Vector3(0, 0.014, -length * 0.91), width * 0.19, STEEL)


static func _shield(parent: Node3D, width: float, height: float, team: Color, tier: int) -> void:
	var border := [Vector2(-0.5, 0.42), Vector2(0, 0.50), Vector2(0.5, 0.42), Vector2(0.43, -0.19),
		Vector2(0, -0.5), Vector2(-0.43, -0.19)]
	if tier == 3:
		border = [Vector2(-.5,.4),Vector2(-.36,.5),Vector2(.36,.5),Vector2(.5,.4),Vector2(.5,-.4),
			Vector2(.37,-.5),Vector2(-.37,-.5),Vector2(-.5,-.4)]
	_panel(parent,Vector3.ZERO,width,height,border,DARK_IRON,.043)
	var rim := _panel(parent,Vector3.FORWARD*.023,width*.97,height*.98,border,GOLD,.012)
	var trim := rim.material_override as StandardMaterial3D
	trim.albedo_texture = null
	trim.albedo_color = GOLD if tier == 4 else STEEL.lightened(.32)
	trim.roughness = .38
	_panel(parent,Vector3.FORWARD*.032,width*.855,height*.91,border,team.darkened(.24),.012)
	var crest := _mount(parent,Vector3.UP*(.0 if tier==3 else .042),"Sun")
	crest.rotation.y = PI
	_sun(crest,width*.348,.044,tier==4)
	for side: int in [-1,1]:
		Details._frustum(parent,Vector3(side*width*.38,height*.332,-.042),.012,.014,.011,GOLD,6).rotation.x = -PI*.5
