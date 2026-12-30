# godot --headless --path . --script res://tools/bake_company_weapons.gd
# Weapons are forged once in thousandths of the wearer's height. +X is the
# leading edge, +Y the shaft, +Z the outside face. The origin is the palm.
extends "res://tools/forge_mesh.gd"

const DEST := "res://view/characters/company/"
enum { BLACK, GUNMETAL, BLUE, STEEL, SILVER, EDGE, BRONZE, GOLD, GILT, HIDE, WRAP, GEM, ARC, CORE }
const TINT := [
	Color("#182035"), Color("#3d495b"), Color("#204481"), Color("#8398b3"),
	Color("#bbcfe0"), Color("#effaff"), Color("#965329"), Color("#efa53f"),
	Color("#ffe393"), Color("#311c1c"), Color("#663d2b"), Color("#1473ce"),
	Color("#00beff"), Color("#8dfaff")
]
const FINISH := [
	Vector2(.29,.48), Vector2(.42,.36), Vector2(.34,.28), Vector2(.45,.32),
	Vector2(.39,.26), Vector2(.30,.22), Vector2(.42,.40), Vector2(.39,.31),
	Vector2(.34,.22), Vector2(.02,.85), Vector2(.04,.67), Vector2(.17,.18),
	Vector2(-1.35,.27), Vector2(-2.2,.19)
]

var material := ShaderMaterial.new()


func _initialize() -> void:
	tints = TINT
	finishes = FINISH
	material.shader = preload("res://view/characters/company/weapon.gdshader")
	material.set_shader_parameter("steel", preload("res://view/art/iron.jpg"))
	material.set_shader_parameter("relief", preload("res://view/art/iron_normal.png"))
	for weapon in ["longsword", "power_axe"]:
		surface = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(material)
		if weapon == "longsword":
			_sword()
		else:
			_axe()
		surface.index()
		var mesh := surface.commit()
		mesh.resource_name = weapon
		var err := ResourceSaver.save(mesh, DEST + weapon + ".res", ResourceSaver.FLAG_COMPRESS)
		if err != OK:
			push_error(error_string(err))
			quit(1)
			return
		print(weapon, " triangles ", mesh.surface_get_array_index_len(0) / 3, " bounds ", mesh.get_aabb())
	quit()


func _handle(radius: float, count: int, finish: int) -> void:
	for i in range(-count, count):
		var y := 13 * i
		_turn([[y,radius-2], [y+2,radius,HIDE], [y+10,radius,finish], [y+13,radius-2,HIDE]], 20)


func _sword() -> void:
	_turn([[-159,0],[-154,14,GILT],[-138,24,GOLD],[-127,25,BRONZE],[-112,18,GOLD],
		[-109,19,GILT],[-104,16,BRONZE],[78,16,HIDE],[84,21,GOLD],[100,21,BRONZE]], 12)
	_handle(18, 6, WRAP)
	for y in [-98,-82,76]:
		_turn([[y-4,15],[y-2,20,BRONZE],[y+2,20,GOLD],[y+4,15,GILT]], 24)
	for side in [-1,1]:
		mirror.z = side
		_boss(0,-133,[[18,12],[23,14,BRONZE],[26,12,GOLD],[26,9,GILT],[30,5,GEM],[31,0,BLUE]], 8)
		for wing in [-1,1]:
			mirror.x = wing
			_sword_edge()
			# Swept quillons with a gilded fillet and a sapphire at each tip.
			_plate([-2,76, 52,80, 104,98, 137,128, 138,156, 108,135, 49,115, -2,113], 0,20,4, GUNMETAL,SILVER)
			_plate([34,90, 67,94, 106,110, 132,139, 94,120, 66,110, 36,106], 19,23,1.8, GOLD,GILT)
			_plate([97,98, 120,89, 134,113, 141,159, 110,140], 0,23,3, BRONZE,GOLD)
			_boss(119,119,[[22,11],[25,11,GOLD],[27,8,GILT],[30,5,GEM],[31,0,BLUE]], 8)
			_plate([0,95, 55,104, 49,163, 30,144, 0,193], 11,22,3, BLUE,GOLD)
			_plate([0,105, 38,127, 0,181], 21,25,2, GUNMETAL,GILT)
		mirror.x = 1
		_plate([0,53, 42,99, 0,158, -42,99], 0,28,5, GOLD,GILT)
		_plate([0,65, 30,99, 0,142, -30,99], 27,32,3, BLACK,BRONZE)
		_boss(0,100,[[30,19],[34,21,GOLD],[38,17,GILT],[38,14,BRONZE],[44,9,GEM],[46,0,BLUE]], 8)
	mirror = Vector3.ONE


func _sword_edge() -> void:
	# Blade stations describe height, half-width and spine thickness. The fuller
	# is recessed between two ridges. Each cutting bevel converges to a fine apex.
	var rows := [[104,43,16],[149,56,16],[174,47,15],[194,50,15],[218,47,14],
		[302,45,13],[430,42,12],[530,39,11],[591,36,10],[626,32,9],[666,19,6],[708,0,0]]
	var previous: Array[Vector3] = []
	for row in rows:
		var y: float = row[0]
		var w: float = row[1]
		var h: float = row[2]
		var line: Array[Vector3] = [Vector3(0,y,h*.64),Vector3(w*.18,y,h*.64),
			Vector3(w*.28,y,h),Vector3(w*.52,y,h*.88),Vector3(w*.85,y,h*.38),
			Vector3(w*.96,y,h*.17),Vector3(w,y,0)]
		if not previous.is_empty():
			for j in range(line.size()-1):
				_quad(previous[j],previous[j+1],line[j+1],line[j], [GUNMETAL,STEEL,SILVER,STEEL,SILVER,EDGE][j])
		previous = line
	# Inlaid spear and lozenges along the groove.
	_plate([0,169, 5,197, 2,337, 0,404], 7,10.6,.6, GOLD,GILT)
	for y in [432,468,504]:
		_plate([0,y-12, 4,y, 0,y+12], 5,8.5,.4, GOLD,GILT)


func _axe() -> void:
	_turn([[-152,0],[-141,24,GOLD],[-134,29,GUNMETAL],[-127,29,ARC],[-121,29,GUNMETAL],
		[-114,23,GOLD],[-102,21,BLACK],[103,21,BLACK],[111,28,BRONZE],[118,28,GOLD],
		[130,22,STEEL],[232,22,GUNMETAL],[251,33,BLACK],[282,33,GOLD],[296,37,STEEL],
		[481,37,GUNMETAL],[490,38,GOLD],[497,29,GILT],[506,29,BLACK],[513,26,ARC],
		[519,28,BRONZE],[529,21,GOLD],[571,0,SILVER]], 16)
	_handle(22, 8, GUNMETAL)
	for y in [132,226,259,281]:
		_turn([[y-6,21],[y-4,31,BRONZE],[y+3,31,GOLD],[y+6,21,GILT]], 24)
	for i in 6:
		var rail := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 6) * 22
		_turn([[133,7],[147,8,BLACK],[151,8,SILVER],[207,8,ARC],[212,8,SILVER],[224,7,BLACK]], 10, rail)
	center.y = 394
	for face in [-1,1]:
		mirror.z = face
		for wing in [-1,1]:
			mirror.x = wing
			_axe_edge()
			# Clamp, bus bar and energy feed between the rotor and cutting edge.
			_plate([0,-56, 83,-43, 123,-66, 156,-28, 155,36, 124,63, 76,50, 0,66],0,35,6,GUNMETAL,STEEL)
			_plate([31,-40, 113,-28, 142,-46, 151,-26, 151,27, 128,47, 114,33, 38,39],34,40,4,BLUE,GOLD)
			_plate([49,-21, 143,-16, 149,0, 143,16, 49,21],39,43,3,BLACK,STEEL)
			for y in [-7,7]:
				_plate([50,y-4, 137,y-4, 141,y, 137,y+4, 50,y+4],42,45,1,ARC,CORE)
			for y in [-44,44]:
				_boss(123,y,[[34,10],[40,11,BRONZE],[43,8,GILT],[44,6,BLACK],[45,3,STEEL],[45,0,GUNMETAL]], 8)
			_plate([64,-53, 87,-56, 98,-33, 98,34, 88,58, 64,53, 75,30, 75,-29],31,49,4,GOLD,GILT)
			for y in [-28,0,28]:
				_boss(85,y,[[48,5],[51,5,BLACK],[52,3,SILVER],[52,0,STEEL]], 6)
		mirror.x = 1
		# Castellated gearbox with a crystal lens, visible from both sides.
		var gear := []
		for i in 12:
			for k in 4:
				var p := Vector2.from_angle((i + [.0,.13,.53,.66][k]) * TAU / 12) * (89 if k in [1,2] else 76)
				gear.append_array([p.x,p.y])
		_plate(gear,0,48,3,BRONZE,GOLD)
		_boss(0,0,[[45,75],[50,76,BLACK],[57,70,GOLD],[57,62,GILT],[59,59,BLACK],
			[59,53,ARC],[55,48,STEEL],[55,0,GUNMETAL]], 48)
		for i in 10:
			var p := Vector2.from_angle(i * TAU / 10) * 66
			_boss(p.x,p.y,[[56,4],[59,4,BLACK],[60,0,STEEL]], 6)
		_boss(0,0,[[54,47],[61,46,GUNMETAL],[66,41,SILVER],[66,36,GOLD],
			[63,33,BRONZE],[74,25,GEM],[80,14,ARC],[81,0,CORE]], 12)
	mirror = Vector3.ONE
	center = Vector3.ZERO


func _axe_edge() -> void:
	# Both crescents flare out from a thick spine into a hollow-ground edge.
	var previous: Array[Vector3] = []
	var finishes := [GOLD, GUNMETAL, BLUE, GOLD, BLACK, ARC, CORE, STEEL, SILVER, EDGE]
	for i in 65:
		var t := (i - 32) / 32.0
		var y := 164.0*t - 14.0*t*t
		var inner := 86.0 + 44.0*absf(t)
		var w := 248.0 - 118.0*t*t - inner
		var h := 32.0 * pow(1.0 - t*t, .62)
		var line: Array[Vector3] = [Vector3(inner,y,0), Vector3(inner+w*.07,y,h),
			Vector3(inner+w*.19,y,h*.82), Vector3(inner+w*.48,y,h*.91),
			Vector3(inner+w*.54,y,h*.8), Vector3(inner+w*.62,y,h*.68),
			Vector3(inner+w*.71,y,h*.68), Vector3(inner+w*.74,y,h*.68),
			Vector3(inner+w*.79,y,h*.58), Vector3(inner+w*.94,y,h*.12), Vector3(inner+w,y,0)]
		if not previous.is_empty():
			for j in finishes.size():
				_quad(previous[j],previous[j+1],line[j+1],line[j], finishes[j])
		previous = line
