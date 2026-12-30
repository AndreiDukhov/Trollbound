extends RefCounted

const TIMBER := Color("#513b2e")
const STONE := Color("#687677")
const TRIM := Color("#a3a79a")
const METAL := Color("#34494b")
const COPPER := Color("#e1ad63")
const BUILDING_SURFACE := preload("res://view/building_surface.gdshader")
const Sawmill := preload("res://view/sawmill/sawmill.gltf")
const SAWMILL_HEIGHT := 0.5791 # Height in the imported model at unit scale.
const GoldMine := preload("res://view/gold_mine/gold_mine.gd")
const TradeBuilding := preload("res://view/trade_art/trade_building.gd")
const TownHall := preload("res://view/town_hall/town_hall.gd")
const ResearchCenter := preload("res://view/research/research_center.gd")
const ArcherTower := preload("res://view/archer_tower/archer_tower.gd")
const CannonTower := preload("res://view/cannon_tower/cannon_tower.gd")
const ElementTower := preload("res://view/element_tower/element_tower.gd")
const Barracks := preload("res://view/barracks/barracks.gd")
const Gate := preload("res://view/gates/gate.gd")
const Landmark := preload("res://view/celestial/landmark.gd")
const EngineerBarracks := preload("res://view/engineer_barracks/workshop.gd")
const Shape := preload("res://view/model_geometry.gd")
const Figure := preload("res://view/characters/figure.gd")
const SuppliedActor := preload("res://view/characters/supplied_actor.gd")
const Forester := preload("res://view/characters/foresters/forester.gd")
const Character := preload("res://view/character_mesh.gd")
const Surface := preload("res://view/model_surface.gd")
const Finish := Surface.Finish
const BUILDING_MAPS := [preload("res://view/art/ashlar.jpg"), preload("res://view/art/timber.jpg"),
	preload("res://view/art/slate.jpg"), preload("res://view/art/linen.jpg"), preload("res://view/art/iron.jpg")]
const BUILDING_NORMALS := [preload("res://view/art/ashlar_normal.png"), preload("res://view/art/timber_normal.png"),
	preload("res://view/art/slate_normal.png"), preload("res://view/art/linen_normal.png"), preload("res://view/art/iron_normal.png")]
static var _round_mesh: SphereMesh
const ElfAppearance := preload("res://data/elf_appearance.gd")
static var _building_materials: Dictionary = {}


static func make_unit(parent: Node3D, height: float, team: Color, hunter: bool, appearance: Dictionary = {}) -> Node3D:
	var rig := Node3D.new()
	rig.name = "Troll" if hunter else "Builder"
	parent.add_child(rig)
	rig.scale = Vector3.ONE * height
	rig.rotation.y = PI
	var look := {} if hunter else ElfAppearance.normalize(appearance)
	var bones := Figure.mount(rig, hunter, look)
	var torso: Node3D = bones[&"Torso"]
	var legs: Array[Node3D] = [bones[&"ThighL"], bones[&"ThighR"]]
	var knees: Array[Node3D] = [bones[&"ShinL"], bones[&"ShinR"]]
	var arms: Array[Node3D] = [bones[&"UpperArmL"], bones[&"UpperArmR"]]
	var elbows: Array[Node3D] = [bones[&"ForearmL"], bones[&"ForearmR"]]
	bind_unit_pose(rig, torso, legs, knees, arms, elbows, 1.12 if hunter else 0.72)
	for suffix: String in ["L","R"]:
		var forearm: Node3D = bones["Forearm" + suffix]
		var hand: Node3D = bones["Hand" + suffix]
		var grip: Node3D = bones["Grip" + suffix]
		forearm.set_meta("grip_offset", hand.position + grip.position)
	if hunter:
		rig.set_meta("prowl", true)
		rig.set_meta("head_joint", bones[&"Head"])
		rig.set_meta("feet", [bones[&"FootL"], bones[&"FootR"]])
	else:
		rig.set_meta("appearance", look)
		_builder_details(bones, team, look)
	animate_unit(rig, Vector2.ZERO, Vector2.ZERO, 0)
	return rig


static func make_supplied_unit(parent: Node3D, height: float, team: Color, hunter: bool, look: Dictionary) -> SuppliedActor:
	var rig := SuppliedActor.new()
	rig.name = "Troll" if hunter else "Builder"
	rig.scale = Vector3.ONE * height
	parent.add_child(rig)
	rig.configure(hunter)
	if not hunter:
		rig.wardrobe = SuppliedActor.Wardrobe.new(rig)
		rig.wardrobe.apply(ElfAppearance.normalize(look), team)
	return rig


static func _builder_details(bones: Dictionary, team: Color, look: Dictionary) -> void:
	var torso: Node3D = bones[&"Torso"]
	var gear := Node3D.new()
	torso.add_child(gear)
	gear.position = Vector3(0,0.038,-0.030)
	gear.scale = Vector3(0.69,0.77,0.67)
	var cape_style: int = look["cape"]
	if cape_style < 3:
		var tint := ElfAppearance.cape_dye(look,team)
		_cloak(gear,[0.31,0.54,0.24][cape_style],[0.155,0.21,0.25][cape_style],tint)
	var pouch := _box(gear,Vector3(0.146,-0.044,-0.025),Vector3(0.084,0.103,0.087),Color("#8b6343"))
	Surface.paint(pouch,Finish.LEATHER)
	_box(pouch,Vector3(0,0.025,-0.048),Vector3(0.088,0.051,0.013),Color("#986e4e"))
	_box(pouch,Vector3(0.003,0.007,-0.058),Vector3(0.014,0.025,0.009),COPPER)
	for side: int in [-1,1]:
		var pin := _ellipsoid(gear,Vector3(side*0.119,0.254,-0.105),Vector3(0.032,0.032,0.013),COPPER)
		Surface.paint(pin,Finish.IRON)
		_ellipsoid(pin,Vector3(0,0,-0.007),Vector3(0.021,0.021,0.006),team)
	if look["outfit"] == 2:
		for i in range(6):
			_ellipsoid(gear,Vector3(0.025,0.019+i*0.04,-0.123),Vector3(0.016,0.017,0.012),COPPER)
	var hand: Node3D = bones[&"GripR"]
	var haft := _frustum(hand,Vector3(0,0.012,-0.067),0.010,0.013,0.24,Color("#886545"),20)
	haft.rotation.x = PI * 0.47
	Surface.paint(haft,Finish.TIMBER)
	var hammer := _box(hand,Vector3(0,0.022,-0.173),Vector3(0.119,0.052,0.048),Color("#8b9190"))
	hammer.rotation.z = -0.08
	Surface.paint(hammer,Finish.IRON)
	for side: int in [-1,1]:
		Surface.paint(_box(hammer,Vector3(side*0.052,0,0),Vector3(0.023,0.058,0.052),Color("#b8b8b1")),Finish.IRON)


static func make_forester(parent: Node3D, tier: int, team: Color) -> Forester:
	var rig := Forester.new()
	parent.add_child(rig)
	rig.setup(tier)
	var arm := rig.mount("LeftArm", Vector3(0, 0.102, 0))
	Surface.paint(_frustum(arm, Vector3.ZERO, 0.049, 0.055, 0.034, team, 16), Finish.LINEN)
	if not rig.has_saw():
		_equip_hatchet(rig, tier)
	var back := Vector3(0, -0.02, -0.28) if rig.has_saw() else Vector3(0, 0.025, -0.16)
	var cargo := rig.mount("Spine2", back)
	cargo.name = "CarriedTimber"
	make_timber_bundle(cargo)
	for side in [-1, 1]:
		var strap := _box(cargo, Vector3(side * 0.17, 0, 0.012), Vector3(0.032, 0.284, 0.166), Color("#5d3823"))
		Surface.paint(strap, Finish.LEATHER)
	cargo.hide()
	parent.set_meta("cargo", cargo)
	return rig


static func _equip_hatchet(rig: Forester, tier: int) -> void:
	var hand := rig.mount("RightHand", Vector3(0.006, 0.041 if tier == 1 else 0.053, 0.014))
	var axe := Node3D.new()
	hand.add_child(axe)
	axe.name = "Hatchet"
	# The first worker swings down, the second cuts across the trunk.
	var shaft := Vector3(0.80, 0.12, -0.58) if tier == 1 else Vector3(0.85, 0.26, -0.46)
	axe.basis = Basis.looking_at(-shaft, Vector3(0.0, 1.0, -0.25))
	# Reach the bark from the adjacent cell at each clip's point of contact.
	var reach := 0.40 if tier == 1 else 0.45
	_frustum(axe, Vector3(0, 0, reach * 0.5 - 0.025), 0.014, 0.017, reach + 0.14, TIMBER, 12).rotation.x = PI * 0.5
	_frustum(axe, Vector3(0, 0, -0.085), 0.019, 0.022, 0.027, COPPER).rotation.x = PI * 0.5
	var steel := Color("#8997a2")
	var blade := _gear_plate(axe, PackedVector2Array([Vector2(-0.027, -0.046), Vector2(0.025, -0.044),
		Vector2(0.038, 0.038), Vector2(0.057, 0.106), Vector2(-0.01, 0.116),
		Vector2(-0.088, 0.102), Vector2(-0.032, 0.045)]), 0.035, steel)
	blade.position.z = reach
	blade.basis = Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP)
	_box(axe, Vector3(0, 0.004, reach), Vector3(0.052, 0.066, 0.049), METAL)


static func make_worker(parent: Node3D, height: float, team: Color) -> Node3D:
	var rig := Node3D.new()
	parent.add_child(rig)
	rig.scale = Vector3(0.85, 1.03, 0.88) * height
	rig.rotation.y = PI
	var torso := Node3D.new()
	torso.position.y = 0.43
	rig.add_child(torso)
	var width := 0.37
	var skin := Color("#d8b293")
	var leather := Color("#66503e")
	var cloth := team.lerp(Color("#756448"), 0.60)
	var legs: Array[Node3D] = []
	var knees: Array[Node3D] = []
	var arms: Array[Node3D] = []
	var elbows: Array[Node3D] = []
	for side: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side * width * 0.24, 0.38, 0)
		rig.add_child(leg)
		legs.append(leg)
		Character.piece(leg, Vector3(0, -0.089, 0), Vector3(width * 0.33, 0.24, width * 0.37), "thigh", leather, Finish.LEATHER)
		var knee := Node3D.new()
		knee.position.y = -0.17
		leg.add_child(knee)
		knees.append(knee)
		Character.piece(knee, Vector3(0, -0.096, -0.016), Vector3(width*0.35, 0.214, 0.165), "boot", leather.darkened(0.18), Finish.LEATHER)
		var arm := Node3D.new()
		arm.position = Vector3(side * width * 0.49, 0.26, -0.016)
		torso.add_child(arm)
		arms.append(arm)
		Character.piece(arm, Vector3(0, -0.045, 0), Vector3(width*0.43, 0.165, width*0.48), "sleeve", cloth, Finish.LINEN)
		var upper_arm := _ellipsoid(arm, Vector3(0, -0.111, 0), Vector3(width * 0.30, 0.198, width * 0.36), cloth)
		Surface.paint(upper_arm, Finish.LINEN)
		var elbow := Node3D.new()
		elbow.position.y = -0.166
		arm.add_child(elbow)
		elbows.append(elbow)
		Character.piece(elbow, Vector3(0, -0.067, 0), Vector3(width*0.31, 0.146, width*0.32), "vambrace", leather, Finish.LEATHER)
		_hand(elbow, Vector3(0,-0.149,-0.013), width*0.237,side,skin,false)
	var chest := Character.piece(torso, Vector3(0, 0.143, 0.010), Vector3(width*1.04, 0.40, width*0.73), "jerkin", cloth, Finish.LINEN)
	chest.rotation.x = 0.04
	Character.piece(torso, Vector3(0, -0.035, 0), Vector3(width, 0.20, width*0.70), "skirt", cloth, Finish.LINEN)
	_ellipsoid(torso, Vector3(0, 0.003, 0), Vector3(width * 1.03, 0.08, width * 0.76), leather)
	_box(torso, Vector3(0, 0.002, -width * 0.37), Vector3(width * 0.22, 0.066, 0.025), COPPER)
	var strap := _box(torso, Vector3(0.005, 0.145, -width * 0.283), Vector3(0.055, 0.31, 0.025), leather.darkened(0.25))
	strap.rotation.z = -0.55
	var head := Node3D.new()
	head.position = Vector3(0, 0.408, -0.014)
	torso.add_child(head)
	var axes := Vector3(0.216, 0.26, 0.221)
	head.scale = Vector3.ONE * 0.77
	Character.skin_surface(_ellipsoid(torso, Vector3(0, 0.318, 0.006), Vector3(width*0.45, 0.15, width*0.46), skin),skin,false)
	Character.face(head, axes, skin, false)
	Character.hair_cap(head, axes, Color("#614530"))
	var cap := _ellipsoid(head, Vector3(-0.009, 0.087, 0.017), Vector3(0.224, 0.116, 0.23), cloth)
	Surface.paint(cap, Finish.LINEN)
	for side: float in [-1.0, 1.0]:
		_ellipsoid(head, Vector3(side * 0.102, -0.002, 0.001), Vector3(0.029, 0.061, 0.037), skin)
	var cape := _frustum(torso, Vector3(0, 0.07, 0.131), 0.124, 0.155, 0.29, team)
	cape.scale = Vector3(1.3, 1, 0.24)
	cape.rotation.x = -0.13
	_frustum(elbows[1], Vector3(0, -0.14, -0.135), 0.015, 0.017, 0.27, TIMBER).rotation.x = PI * 0.5
	var axe := _gear_plate(elbows[1], PackedVector2Array([Vector2(-0.025,-0.23), Vector2(0.03,-0.22), Vector2(0.105,-0.26), Vector2(0.118,-0.355), Vector2(0.025,-0.304), Vector2(-0.025,-0.283)]), 0.032, Color("#829096"))
	axe.position.y = -0.143
	bind_unit_pose(rig, torso, legs, knees, arms, elbows, 0.72)
	return rig


static func _hand(elbow: Node3D, at: Vector3, width: float, side: float, skin: Color, troll: bool) -> void:
	var palm := _ellipsoid(elbow,at,Vector3(width*0.76,width*0.83,width),skin)
	Character.skin_surface(palm,skin,troll)
	for finger in range(4):
		var length := width*(0.55 - absf(finger-1.0)*0.064)
		var knuckle := at + Vector3(-side*width*0.055,-width*0.29,(finger-1.5)*width*0.19)
		var tip := _ellipsoid(elbow,knuckle + Vector3(-side*width*0.065,-length*0.27,0),
			Vector3(width*0.26,length,width*0.22),skin)
		tip.rotation.z = -side*0.38
		Character.skin_surface(tip,skin,troll)
	var thumb := _ellipsoid(elbow,at+Vector3(-side*width*0.24,-width*0.08,-width*0.37),Vector3(width*0.29,width*0.54,width*0.29),skin)
	thumb.rotation.z = side*0.52
	Character.skin_surface(thumb,skin,troll)


static func bind_unit_pose(rig: Node3D, torso: Node3D, legs: Array[Node3D], knees: Array[Node3D],
		arms: Array[Node3D], elbows: Array[Node3D], weight: float) -> void:
	rig.set_meta("legs", legs)
	rig.set_meta("knees", knees)
	rig.set_meta("arms", arms)
	rig.set_meta("elbows", elbows)
	rig.set_meta("torso", torso)
	rig.set_meta("torso_height", torso.position.y)
	rig.set_meta("gait", 0.0)
	rig.set_meta("stride_weight", 0.0)
	rig.set_meta("pose_tick", 0.0)
	rig.set_meta("weight", weight)


static func _cloak(torso: Node3D, length: float, hem: float, tint: Color) -> void:
	var cloth := SurfaceTool.new()
	cloth.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in range(6):
		for step in range(18):
			for corner: Vector2i in [Vector2i(0,0),Vector2i(1,0),Vector2i(0,1),Vector2i(1,0),Vector2i(1,1),Vector2i(0,1)]:
				var u := float(step+corner.x)/18.0
				var v := float(row+corner.y)/6.0
				var yaw := (u-0.5)*3.05
				var width := lerpf(0.151,hem+0.042,v)
				var folds := 0.010*cos(yaw*11.0+v*1.6)+0.006*sin(yaw*6.0)
				cloth.set_uv(Vector2(u*1.8,v))
				cloth.add_vertex(Vector3(sin(yaw)*(width+folds),0.304-length*v-0.025*absf(sin(yaw)),
					0.035+cos(yaw)*(0.091+0.15*v+folds)))
	cloth.generate_normals()
	cloth.generate_tangents()
	var cape := _part(torso,cloth.commit(),Vector3.ZERO,tint.lerp(Color("#807665"),0.22))
	Surface.paint(cape,Finish.LINEN)
	(cape.material_override as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_DISABLED


static func update_troll_equipment(rig: SuppliedActor, damage: float, armor: float, inventory: Array[String] = []) -> void:
	rig.gear.equip(damage, armor, inventory)


static func _gear_plate(parent: Node3D, outline: PackedVector2Array, thickness: float, tint: Color) -> MeshInstance3D:
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var triangles := Geometry2D.triangulate_polygon(outline)
	var face_height := thickness * 0.5
	for index: int in triangles:
		var point := outline[index]
		mesh.set_uv(point * 2.0)
		mesh.add_vertex(Vector3(point.x, face_height, point.y))
	for index: int in range(triangles.size() - 1, -1, -1):
		var point := outline[triangles[index]]
		mesh.set_uv(point * 2.0)
		mesh.add_vertex(Vector3(point.x, -face_height, point.y))
	for index: int in range(outline.size()):
		var first := outline[index]
		var second := outline[(index + 1) % outline.size()]
		var a := Vector3(first.x, face_height, first.y)
		var b := Vector3(second.x, face_height, second.y)
		var thickness_vector := Vector3.UP * thickness
		for point: Vector3 in [a, b, b - thickness_vector, a, b - thickness_vector, a - thickness_vector]:
			mesh.set_uv(Vector2(point.x+point.y,point.z+point.y)*2.0)
			mesh.add_vertex(point)
	mesh.generate_normals()
	mesh.generate_tangents()
	var part := _part(parent, mesh.commit(), Vector3.ZERO, tint)
	Surface.paint(part, Finish.IRON)
	var metal := part.material_override as StandardMaterial3D
	metal.cull_mode = BaseMaterial3D.CULL_DISABLED
	metal.metallic = 0.46
	metal.roughness = 0.39
	return part


static func animate_unit(rig: Node3D, movement: Vector2, work_direction: Vector2, tick: float) -> void:
	var delta := clampf(tick - float(rig.get_meta("pose_tick")), 0, 3)
	rig.set_meta("pose_tick", tick)
	var moving := not movement.is_zero_approx()
	var heading := movement if moving else work_direction
	if not heading.is_zero_approx():
		rig.rotation.y = lerp_angle(rig.rotation.y, atan2(-heading.x, -heading.y), 1.0 - exp(-delta * 0.85))
	var weight := float(rig.get_meta("weight"))
	var gait := float(rig.get_meta("gait")) + delta * minf(1.45, movement.length() * 2.35 / weight)
	var blend := lerpf(float(rig.get_meta("stride_weight")), 1.0 if moving else 0.0, 1.0 - exp(-delta * 0.68))
	rig.set_meta("gait", gait)
	rig.set_meta("stride_weight", blend)
	var legs: Array = rig.get_meta("legs")
	var knees: Array = rig.get_meta("knees")
	var arms: Array = rig.get_meta("arms")
	var elbows: Array = rig.get_meta("elbows")
	var torso: Node3D = rig.get_meta("torso")
	var stride := sin(gait) * blend
	for i: int in range(2):
		var swing := stride if i == 0 else -stride
		legs[i].rotation.x = swing * 0.63
		knees[i].rotation.x = maxf(0.0, -swing) * 0.78
		arms[i].rotation = Vector3(-swing * 0.48, 0, 0)
		elbows[i].rotation.x = -0.24 - maxf(0.0, swing) * 0.45
	torso.position.y = float(rig.get_meta("torso_height")) + absf(stride) * 0.044 + sin(tick * 0.13) * 0.011 * (1.0 - blend)
	torso.rotation = Vector3(-blend * 0.16, stride * 0.12, stride * 0.06)
	if not moving and not work_direction.is_zero_approx():
		var swing := smoothstep(-0.8, 0.85, sin(tick * 0.54))
		arms[1].rotation.x = lerpf(-0.33, -2.14, swing)
		elbows[1].rotation.x = lerpf(-0.13, -0.85, swing)
		torso.rotation.x = lerpf(0.23, -0.16, swing)
	if rig.has_meta("prowl"):
		torso.rotation.x -= 0.13
		var head: Node3D = rig.get_meta("head_joint")
		head.rotation = Vector3(0.13 + blend * 0.08, -stride * 0.06, 0)
		var feet: Array = rig.get_meta("feet")
		for i in range(2):
			feet[i].rotation.x = -0.55 * legs[i].rotation.x - 0.42 * knees[i].rotation.x
		arms[0].rotation.x -= 0.19
		arms[1].rotation.x += 0.13
	Figure.apply_pose(rig)


static func arm_champion(rig: Node3D, heavy: bool) -> void:
	var torso: Node3D = rig.get_meta("torso")
	var arms: Array = rig.get_meta("elbows")
	var hand: Node3D = arms[1]
	var grip: Node3D = rig.find_child("GripR", true, false)
	if grip:
		for tool in grip.get_children():
			if tool is MeshInstance3D:
				tool.hide()
	_box(hand, Vector3(0, -0.14, -0.22), Vector3(0.047, 0.055, 0.32), TRIM)
	var tip := _frustum(hand, Vector3(0, -0.14, -0.40), 0.005, 0.031, 0.09, TRIM)
	tip.rotation.x = -PI * 0.5
	_box(hand, Vector3(0, -0.14, -0.13), Vector3(0.06, 0.12, 0.05), COPPER)
	var shield := _frustum(arms[0], Vector3(-0.10, -0.11, -0.05), 0.13, 0.135, 0.035, METAL, 8)
	shield.rotation.z = PI * 0.5
	if heavy:
		_box(torso, Vector3(0, 0.14, -0.12), Vector3(0.34, 0.21, 0.10), TRIM)
		_box(torso, Vector3(0, 0.18, -0.183), Vector3(0.08, 0.11, 0.022), COPPER)


static func make_rally_flag(parent: Node3D) -> Node3D:
	var flag := Node3D.new()
	flag.name = "RallyFlag"
	parent.add_child(flag)
	var base := TorusMesh.new()
	base.inner_radius = 0.30
	base.outer_radius = 0.36
	_part(flag, base, Vector3.UP * 0.06, COPPER)
	_frustum(flag, Vector3.UP * 0.73, 0.026, 0.036, 1.46, TIMBER, 8)
	_ellipsoid(flag, Vector3.UP * 1.49, Vector3.ONE * 0.13, COPPER)
	_box(flag, Vector3(0.23, 1.38, 0), Vector3(0.52, 0.046, 0.05), COPPER)
	var pennant := _box(flag, Vector3(0.245, 1.18, 0), Vector3(0.43, 0.34, 0.038), Color("#e0a045"))
	pennant.rotation.z = -0.07
	_box(flag, Vector3(0.245, 1.14, 0), Vector3(0.09, 0.085, 0.051), Color("#523631")).rotation.z = PI * 0.25
	flag.hide()
	return flag


static func make_wolf(parent: Node3D, leader := false) -> Node3D:
	var rig := Node3D.new()
	parent.add_child(rig)
	var fur := Color("#39363b") if leader else Color("#958e81")
	if leader:
		rig.scale = Vector3.ONE * 1.32
		rig.set_meta("pick_radius", 0.39)
		rig.set_meta("model_height", 1.39)
		var collar := _frustum(rig, Vector3(0,0.68,-0.41),0.212,0.23,0.115,Color("#843323"),16)
		collar.rotation.x = -0.84
		for side: int in [-1,1]:
			for i in range(3):
				var stud := _frustum(rig,Vector3(side*0.226,0.65+i*0.065,-0.474+i*0.065),0.004,0.05,0.136,Color("#ebbd74"),8)
				stud.rotation.z = -side*1.12
	var body_rows := [Vector4(0.50,0.12,0.18,0.13),Vector4(0.39,0.36,0.45,0.07),
		Vector4(0.22,0.48,0.52,0),Vector4(-0.02,0.48,0.46,0.01),Vector4(-0.22,0.35,0.33,0.07),
		Vector4(-0.36,0.43,0.40,0.04),Vector4(-0.48,0.30,0.31,0),Vector4(-0.50,0.07,0.10,0)]
	var chest := _part(rig,Shape.profile("wolf_trunk",body_rows),Vector3(0,0.56,0),fur)
	chest.scale = Vector3(0.42,1.00,0.45)
	chest.rotation.x = -PI*0.5
	Surface.paint(chest,Finish.FUR)
	var ruff := Character.piece(rig,Vector3(0,0.67,-0.36),Vector3(0.36,0.40,0.40),"thigh",fur,Finish.FUR)
	ruff.rotation.x = -0.75
	var skull := _ellipsoid(rig,Vector3(0,0.75,-0.57),Vector3(0.29,0.26,0.35),fur)
	Surface.paint(skull,Finish.FUR)
	var snout := Character.piece(rig,Vector3(0,0.70,-0.748),Vector3(0.192,0.28,0.15),"vambrace",fur.lightened(0.14),Finish.FUR)
	snout.rotation.x = PI*0.49
	var tail := Character.piece(rig,Vector3(0,0.41,0.59),Vector3(0.155,0.55,0.16),"sleeve",fur.darkened(0.12),Finish.FUR)
	tail.rotation.x = -0.85
	for side: int in [-1,1]:
		var ear := _frustum(rig,Vector3(side*0.09,0.90,-0.53),0.002,0.064,0.169,fur.darkened(0.25),8)
		ear.scale.z = 0.47
		ear.rotation.z = -side*0.13
		Surface.paint(ear,Finish.FUR)
		_ellipsoid(rig,Vector3(side*0.097,0.779,-0.684),Vector3(0.031,0.021,0.027),Color("#ffb431") if leader else Color("#8e7444"))
	_ellipsoid(rig,Vector3(0,0.705,-0.883),Vector3(0.12,0.074,0.077),Color("#272626"))
	var legs: Array[Node3D] = []
	for z: float in [-0.28,0.32]:
		for x: float in [-0.116,0.116]:
			var leg := Node3D.new()
			rig.add_child(leg)
			leg.position = Vector3(x,0.55,z)
			var hind := z > 0
			var upper := Character.piece(leg,Vector3(0,-0.123,-0.021 if hind else 0.017),
				Vector3(0.137 if hind else 0.108,0.30,0.18 if hind else 0.125),"thigh",fur,Finish.FUR)
			upper.rotation.x = 0.39 if hind else -0.16
			var shin := Character.piece(leg,Vector3(0,-0.343,0.014 if hind else 0.016),Vector3(0.084,0.23,0.089),"vambrace",fur,Finish.FUR)
			shin.rotation.x = -0.50 if hind else 0.14
			var foot := Character.piece(leg,Vector3(0,-0.469,0.044 if hind else -0.006),Vector3(0.082,0.150,0.12),"boot",fur.darkened(0.15),Finish.FUR)
			foot.rotation.x = 0.21 if hind else 0.0
			legs.append(leg)
	rig.set_meta("wolf_legs", legs)
	return rig


static func animate_wolf(rig: Node3D, movement: Vector2, facing: Vector2, tick: float, swing_tick: int) -> void:
	var attack := maxf(0.0, 1.0 - (tick - swing_tick) * 0.16)
	var direction := facing if attack > 0.0 else movement
	if not direction.is_zero_approx():
		rig.rotation.y = atan2(-direction.x, -direction.y)
	rig.rotation.x = -attack * 0.22
	var gait := sin(tick * 0.87) * 0.62 if movement.length_squared() > 0.0001 else 0.0
	var legs: Array = rig.get_meta("wolf_legs")
	for i: int in range(4):
		legs[i].rotation.x = gait if i == 0 or i == 3 else -gait


static func _ellipsoid(parent: Node3D, position: Vector3, axes: Vector3, color: Color) -> MeshInstance3D:
	if _round_mesh == null:
		_round_mesh = SphereMesh.new()
		_round_mesh.radius = 0.5
		_round_mesh.height = 1.0
		_round_mesh.radial_segments = 24
		_round_mesh.rings = 12
	var instance := _part(parent, _round_mesh, position, color)
	instance.scale = axes
	return instance


static func _frustum(parent: Node3D, position: Vector3, top: float, bottom: float, height: float, color: Color, sides: int = 8) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = top
	shape.bottom_radius = bottom
	shape.height = height
	shape.radial_segments = sides
	shape.rings = 1
	return _part(parent, shape, position, color)


static func make_building(parent: Node3D, kind: String, size: Vector3, color: Color, level: int = 1, shop: String = "attack") -> void:
	var height := size.y
	var width := size.x
	var depth := size.z
	match kind:
		"camp":
			TownHall.make(parent, size, color, level)
		"research":
			var center := ResearchCenter.new()
			center.name = "ResearchCenter"
			parent.add_child(center)
			center.assemble(level, minf(width, depth))
		"tower", "cannon", "frost", "fire", "arcane", "poison":
			_make_tower(parent, kind, size, level)
		"wall":
			_box(parent, Vector3(0, 0.19, 0), Vector3(width, 0.38, depth), STONE.darkened(0.25))
			_surface(_box(parent, Vector3(0, height * 0.50, 0), Vector3(width * 0.97, height * 0.56, depth * 0.97), STONE.lerp(color, 0.57)), 0)
			for x: float in [-0.32, 0.0, 0.32]:
				_box(parent, Vector3(x * width, height * 0.86, 0), Vector3(width * 0.29, height * 0.27, depth * 0.93), TRIM.lerp(color, 0.42))
			if level >= 3:
				for side: float in [-1, 1]:
					_surface(_box(parent, Vector3(side * width * 0.35, height * 0.35, 0), Vector3(width * 0.16, height * 0.76, depth * 1.01), STONE.lightened(0.10)), 0)
			if level >= 5:
				_box(parent, Vector3(0, height * 0.56, 0), Vector3(width * 0.95, 0.075, depth * 1.025), METAL.lerp(color, 0.25))
		"elf_shop", "watch":
			var landmark := Landmark.new()
			landmark.name = "Observatory" if kind == "watch" else "MagicShop"
			parent.add_child(landmark)
			landmark.assemble(kind, level, minf(width, depth))
		"repair":
			var workshop := EngineerBarracks.new()
			workshop.name = "EngineerBarracks"
			parent.add_child(workshop)
			workshop.assemble(level, minf(width, depth))
		"barracks":
			Barracks.make(parent, size, level)
		"mine":
			var mine := GoldMine.new()
			mine.name = "GoldMine"
			parent.add_child(mine)
			mine.assemble(level, minf(size.x, size.z))
		"mill":
			_make_sawmill(parent, size)
		"crystal", "shop", "hunter_camp":
			var trade := TradeBuilding.new()
			trade.name = "TradeBuilding"
			parent.add_child(trade)
			trade.assemble(kind, level, minf(width, depth), shop)


static func _crystal(parent: Node3D, origin: Vector3, radius: float, length: float, tint: Color, tilt := 0.0) -> Node3D:
	var shard := Node3D.new()
	shard.position = origin
	shard.rotation.z = tilt
	parent.add_child(shard)
	var body := _frustum(shard,Vector3.UP*length*0.32,radius,radius*0.80,length*0.64,tint,6)
	var tip := _frustum(shard,Vector3.UP*length*0.82,radius*0.016,radius,length*0.36,tint,6)
	tip.position.x = radius*0.045
	for piece: MeshInstance3D in [body,tip]:
		var mineral := ShaderMaterial.new()
		mineral.shader = preload("res://view/mineral.gdshader")
		mineral.set_shader_parameter("tint",tint)
		piece.material_override = mineral
	return shard


static func _beam(parent: Node3D, from: Vector3, to: Vector3, width: float, tint: Color) -> MeshInstance3D:
	var direction := to - from
	var beam := _box(parent, (from + to) * 0.5, Vector3(width, width, direction.length()), tint)
	var up := Vector3.RIGHT if absf(direction.normalized().dot(Vector3.UP)) > 0.95 else Vector3.UP
	beam.basis = Basis.looking_at(direction, up)
	return beam


static func _make_sawmill(parent: Node3D, size: Vector3) -> void:
	var workshop: Node3D = Sawmill.instantiate()
	workshop.scale = Vector3.ONE * minf(size.x, size.z)
	parent.add_child(workshop)
	var saw: MeshInstance3D = workshop.get_node("CircularSaw")
	var feed := Node3D.new()
	feed.name = "TimberFeed"
	feed.scale = Vector3(0.30, 0.30, 0.39)
	workshop.add_child(feed)
	var cut_wood := Color("#e0ad6b")
	var whole := _box(feed, Vector3.ZERO, Vector3(0.30, 0.16, 0.47), cut_wood)
	whole.name = "WholeBeam"
	_surface(whole, 1)
	var halves: Array[MeshInstance3D] = []
	for side: int in [-1, 1]:
		var half := _box(feed, Vector3(side * 0.075, 0, 0), Vector3(0.147, 0.16, 0.47), cut_wood.lightened(0.08))
		half.name = "LeftHalf" if side < 0 else "RightHalf"
		_surface(half, 1)
		halves.append(half)
	parent.set_meta("sawmill", {"saw": saw, "feed": feed, "whole": whole, "halves": halves})
	animate_sawmill(parent, 0.0)


static func animate_sawmill(parent: Node3D, seconds: float) -> void:
	var motion: Dictionary = parent.get_meta("sawmill")
	var saw: Node3D = motion["saw"]
	var feed: Node3D = motion["feed"]
	var whole: MeshInstance3D = motion["whole"]
	var halves: Array[MeshInstance3D] = motion["halves"]
	var cycle := fposmod(seconds, 3.4) / 3.4
	saw.rotation.x = fposmod(seconds * 19.0, TAU)
	var travel := minf(1.0, cycle / 0.9)
	var z := lerpf(-0.127, 0.490, travel)
	var dropping := smoothstep(0.80, 0.94, cycle)
	feed.position = Vector3(saw.position.x, lerpf(0.140, 0.122, travel) - dropping * 0.084, z)
	feed.rotation.x = dropping * 0.45
	feed.visible = cycle < 0.94
	whole.visible = z < saw.position.z
	var separation := smoothstep(saw.position.z, 0.415, z) * 0.066
	for index: int in range(halves.size()):
		var side := -1.0 if index == 0 else 1.0
		halves[index].visible = not whole.visible
		halves[index].position.x = side * (0.075 + separation)
		halves[index].rotation.y = side * separation * 1.8


static func town_hall_height(level: int, width: float = 1.98) -> float:
	return TownHall.height(level, width)


static func make_gate(body: StaticBody3D, size: Vector3, tint: Color, level: int) -> void:
	Gate.assemble(body, size.z, tint, level)


static func pose_gate(body: StaticBody3D, opening: float) -> void:
	body.set_meta("gate_opening", opening)
	var direction := float(body.get_meta("gate_swing_direction", 1.0))
	var leaves: Array[Node3D] = body.get_meta("gate_leaves")
	var pick_shapes: Array[CollisionShape3D] = body.get_meta("gate_pick_shapes")
	for i: int in range(leaves.size()):
		var hinge := leaves[i]
		var collider := pick_shapes[i]
		var side := -1.0 if i == 0 else 1.0
		var angle := -side * direction * (PI * 0.489) * opening
		hinge.rotation.y = angle
		collider.rotation.y = angle
		var offset: Vector3 = collider.get_meta("hinge_offset")
		collider.position = hinge.position + offset.rotated(Vector3.UP, angle)


static func tower_height(kind: String, level: int) -> float:
	var rank := float(level - 1)
	match kind:
		"tower":
			return ArcherTower.height(level)
		"cannon":
			return CannonTower.height(level)
		"frost", "fire", "arcane", "poison":
			return ElementTower.height(kind, level)
	return 2.52 + rank * 0.085


static func _make_tower(parent: Node3D, kind: String, size: Vector3, level: int) -> void:
	var model := Node3D.new()
	model.name = "TowerModel"
	model.scale = Vector3(size.x, 1, size.z)
	parent.add_child(model)
	match kind:
		"tower":
			ArcherTower.make(model, level)
		"cannon":
			CannonTower.make(model, level)
		"frost", "fire", "arcane", "poison":
			var elemental := ElementTower.new()
			elemental.name = "ElementTower"
			model.add_child(elemental)
			elemental.assemble(kind, level)
			parent.set_meta("element_tower", elemental)
	var muzzle := model.find_child("Muzzle", true, false) as Marker3D
	if muzzle != null:
		parent.set_meta("tower_muzzle", muzzle)
	for part: String in ["TowerWeapon", "RecoilSlide", "LoadedBolt"]:
		var moving_part := model.find_child(part, true, false) as Node3D
		if moving_part != null:
			parent.set_meta(part, moving_part)


static func _charged_tower_part(mesh: MeshInstance3D, power: float = 0.72) -> void:
	var material := mesh.material_override as StandardMaterial3D
	material.emission_enabled = true
	material.emission = material.albedo_color
	material.emission_energy_multiplier = power


static func make_lumber_load(rig: Node3D) -> Node3D:
	var cargo := Node3D.new()
	var torso: Node3D = rig.get_meta("torso")
	torso.add_child(cargo)
	cargo.name = "CarriedTimber"
	cargo.position = Vector3(0, 0.16, 0.24)
	make_timber_bundle(cargo)
	cargo.hide()
	return cargo


static func make_timber_bundle(parent: Node3D) -> void:
	var tint := Color("#c39358")
	for index: int in range(3):
		var position := Vector3(0, (index - 1) * 0.092, (index % 2) * 0.025)
		var beam := _box(parent, position, Vector3(0.68 - index * 0.043, 0.084, 0.13), tint.lightened(index * 0.12))
		beam.name = "Beam%d" % (index + 1)
		_surface(beam, 1)


static func make_stump(parent: Node3D) -> void:
	_frustum(parent, Vector3.UP * 0.14, 0.16, 0.23, 0.28, TIMBER, 9)
	_frustum(parent, Vector3.UP * 0.28, 0.153, 0.153, 0.027, Color("#bf9b68"), 9)
	_frustum(parent, Vector3.UP * 0.295, 0.087, 0.087, 0.009, Color("#a17a53"), 9)


static func _box(parent: Node3D, position: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	return _part(parent, Shape.bevel_box(size), position, color)


static func _part(parent: Node3D, mesh: Mesh, position: Vector3, color: Color) -> MeshInstance3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.88
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material
	if color in [TIMBER, Color("#78583e"), Color("#895f3e")]:
		instance.set_meta("base_tint", color)
		Surface.paint(instance, Finish.TIMBER)
	elif color in [METAL, COPPER, Color("#303e48"), Color("#8c9ca3"), Color("#bf9156")]:
		instance.set_meta("base_tint", color)
		Surface.paint(instance, Finish.IRON)
	instance.position = position
	parent.add_child(instance)
	return instance


static func _surface(part: MeshInstance3D, surface_kind: int) -> void:
	var base: StandardMaterial3D = part.material_override
	var color: Color = part.get_meta("base_tint", base.albedo_color)
	part.material_override = building_material(surface_kind, color)


static func building_material(surface_kind: int, color: Color) -> ShaderMaterial:
	var key := "%d:%s" % [surface_kind, color.to_html()]
	if not _building_materials.has(key):
		var material := ShaderMaterial.new()
		material.shader = BUILDING_SURFACE
		material.set_shader_parameter("surface_tint", color)
		material.set_shader_parameter("surface_kind", surface_kind)
		material.set_shader_parameter("swatch", BUILDING_MAPS[surface_kind])
		material.set_shader_parameter("relief", BUILDING_NORMALS[surface_kind])
		_building_materials[key] = material
	return _building_materials[key]


# One draw per finish, whether the pile contains two planks or fifty.
static func batch_blocks(parent: Node3D, transforms: Array, surface_kind: int, tint: Color) -> MultiMesh:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = Shape.bevel_box(Vector3.ONE)
	batch.instance_count = transforms.size()
	for i in transforms.size():
		batch.set_instance_transform(i, transforms[i])
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = batch
	instance.material_override = building_material(surface_kind, tint)
	parent.add_child(instance)
	return batch


static func tint_memory(node: Node) -> void:
	if node.has_meta("gate_effect"):
		node.hide()
		return
	if node is Light3D:
		node.hide()
		return
	if node is GPUParticles3D:
		node.emitting = false
		node.hide()
		return
	if node is AnimationPlayer:
		node.pause()
		return
	if node.has_meta("tree_mesh"):
		var tree: MeshInstance3D = node.get_meta("tree_mesh")
		tree.set_instance_shader_parameter("remembered", true)
		for i: int in range(tree.mesh.get_surface_count()):
			var source := tree.mesh.surface_get_material(i)
			if source is StandardMaterial3D:
				var bark := source.duplicate() as StandardMaterial3D
				bark.albedo_color = Color("#71808d")
				tree.set_surface_override_material(i, bark)
		tree.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return
	if node is MeshInstance3D:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var muted := StandardMaterial3D.new()
		muted.albedo_color = Color(0.48, 0.57, 0.63, 0.74)
		muted.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		node.material_override = muted
	for child: Node in node.get_children():
		tint_memory(child)


static func mark_shop(parent: Node3D, title: String, color: Color, height: float) -> void:
	var sign := _world_label(title, color.lightened(0.35), 28)
	sign.position.y = height + 1.06
	parent.add_child(sign)


static func make_outpost(parent: Node3D, center: Vector3, radius: float) -> void:
	var base := Node3D.new()
	base.position = center
	parent.add_child(base)
	TradeBuilding.make_hearth(base, radius)
	var circle := TorusMesh.new()
	circle.inner_radius = radius - 0.06
	circle.outer_radius = radius
	circle.rings = 64
	circle.ring_segments = 8
	var trim := MeshInstance3D.new()
	var tint := StandardMaterial3D.new()
	tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tint.albedo_color = Color("#82dcb0")
	trim.mesh = circle
	trim.material_override = tint
	trim.position.y = 0.075
	trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	base.add_child(trim)
	var label := _world_label("Лагерь тролля", Color("#c0e2c9"), 27)
	label.position = Vector3(0, 0.34, -radius * 0.62)
	base.add_child(label)
	var pit := Node3D.new()
	pit.name = "Campfire"
	base.add_child(pit)
	var light := OmniLight3D.new()
	light.position = Vector3.UP * 0.75
	light.light_color = Color("#ffa759")
	light.omni_range = 6.0
	pit.add_child(light)
	var pulse := pit.create_tween().set_loops()
	pulse.tween_method(func(phase: float) -> void:
		light.light_energy = 2.4 + sin(phase * 5.0) * 0.38 + cos(phase * 9.0) * 0.16,
		0.0, TAU, 1.85)


static func _world_label(text: String, color: Color, font_size: int) -> Label3D:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = font_size
	label.outline_size = 8
	label.pixel_size = 0.011
	label.modulate = color
	label.no_depth_test = false
	return label


static func animate_swing(rig: Node3D, direction: Vector2, phase: float, impact: float) -> void:
	var arms: Array = rig.get_meta("arms")
	var elbows: Array = rig.get_meta("elbows")
	var torso: Node3D = rig.get_meta("torso")
	var legs: Array = rig.get_meta("legs")
	var windup := smoothstep(0.0, impact * 0.72, phase)
	var strike := smoothstep(impact * 0.72, impact, phase)
	var recover := smoothstep(impact, 1.0, phase)
	var pull := windup * (1.0 - strike)
	var follow := strike * (1.0 - recover)
	if not direction.is_zero_approx():
		rig.rotation.y = atan2(-direction.x, -direction.y)
	torso.rotation = Vector3(0.27 * follow - 0.18 * pull, -0.54 * pull + 0.59 * follow, -0.10 * pull)
	torso.position.y -= 0.05 * follow
	arms[1].rotation = Vector3(-2.28 * pull + 0.71 * follow, 0.28 * pull, -0.39 * pull)
	arms[0].rotation.x = 0.42 * pull - 0.64 * follow
	elbows[1].rotation.x = -0.24 - 0.89 * pull - 0.21 * follow
	legs[0].rotation.x = -0.32 * follow
	legs[1].rotation.x = 0.29 * follow
	if rig.has_meta("prowl"):
		torso.rotation.x -= 0.13
		var head: Node3D = rig.get_meta("head_joint")
		head.rotation = Vector3(0.13 - 0.08 * follow, 0.20 * pull - 0.22 * follow, 0)
	Figure.apply_pose(rig)


static func animate_tower(parent: Node3D, target: Variant, phase: float, recoil: float) -> void:
	if parent.has_meta("element_tower"):
		var elemental: ElementTower = parent.get_meta("element_tower")
		elemental.sample(target, phase, recoil)
		return
	if not parent.has_meta("TowerWeapon"):
		return
	var weapon: Node3D = parent.get_meta("TowerWeapon")
	var pitch := 0.0
	if target is Vector3:
		var local := weapon.get_parent_node_3d().to_local(target) - weapon.position
		weapon.rotation.y = atan2(-local.x, -local.z)
		pitch = clampf(atan2(local.y, Vector2(local.x, local.z).length()), -0.43, 0.28)
	if parent.has_meta("RecoilSlide"):
		var barrel: Node3D = parent.get_meta("RecoilSlide")
		barrel.position.z = recoil * 0.095
		barrel.rotation.x = (maxf(-0.10, pitch) if target is Vector3 else CannonTower.REST_ANGLE) + recoil * 0.09
	else:
		weapon.rotation.x = pitch + recoil * 0.06
	if parent.has_meta("LoadedBolt"):
		var bolt: Node3D = parent.get_meta("LoadedBolt")
		bolt.visible = recoil < 0.42
		bolt.position.z = recoil * 0.13


static func tower_muzzle(parent: Node3D) -> Vector3:
	if parent.has_meta("tower_muzzle"):
		var muzzle: Marker3D = parent.get_meta("tower_muzzle")
		return muzzle.global_position
	return parent.global_position + Vector3.UP * 1.1
