# Offline hard-surface parts. Each moving piece has its origin on its own hinge.
extends "res://tools/forge_mesh.gd"

const DEST := "res://view/characters/company/"
enum { IRON, STEEL, EDGE, BRONZE, GOLD, LIGHT, BLUE, COPPER, GLOW, HIDE, WRAP, LINEN }
const PALETTE := ["201c22","504f55","b3b0ac","915329","df9e46","ffde92","204489","af5830","ff911e","411f19","82432a","d6b088"]

func _initialize() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://view/characters/company/weapon.gdshader")
	mat.set_shader_parameter("steel", preload("res://view/art/iron.jpg"))
	mat.set_shader_parameter("relief", preload("res://view/art/iron_normal.png"))
	for color in PALETTE:
		tints.append(Color(color))
		finishes.append(Vector2(.38,.36))
	finishes[BLUE] = Vector2(.19,.42)
	finishes[GLOW] = Vector2(-2.8,.24)
	finishes[LINEN] = Vector2(.0,.85)
	finishes[HIDE] = Vector2(.02,.82)
	finishes[WRAP] = Vector2(.02,.68)
	for part in ["boiler","upper","lower","pincer","mallet","sleeve","bearing"]:
		surface = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(mat)
		mirror = Vector3.ONE
		match part:
			"boiler": _tank()
			"upper": _link(320,BLUE)
			"lower": _link(405,STEEL)
			"pincer": _claw()
			"mallet": _hammer()
			"sleeve": _turn([[-63,0],[-45,42,HIDE],[-28,55,LINEN],[-12,62,LINEN],[9,65,LINEN],[32,60,LINEN],[51,45,LINEN],[65,0,LINEN]],24)
			"bearing": _turn([[-58,0],[-47,37,STEEL],[-28,54,IRON],[-9,60,STEEL],[8,60,BRONZE],[17,58,GOLD],[32,53,STEEL],[48,34,IRON],[58,0,STEEL]],24)
		surface.index()
		var mesh := surface.commit()
		var err := ResourceSaver.save(mesh,DEST+"artificer_"+part+".res",ResourceSaver.FLAG_COMPRESS)
		if err != OK:
			push_error(error_string(err))
			quit(1)
			return
		print(part," ",mesh.surface_get_array_index_len(0))
	quit()

# Outward face is +Z. Position the hot glass proud of the curved cylinder.
func _tank() -> void:
	_turn([[-137,0],[-137,81,IRON],[-129,100,BRONZE],[-118,106,GOLD],[-114,106,LIGHT],
		[-108,102,BRONZE],[76,102,BLUE],[80,106,BRONZE],[92,106,GOLD],[96,105,LIGHT],
		[98,101,BRONZE],[111,95,COPPER],[128,76,COPPER],[136,51,COPPER],[138,0,BRONZE]],32)
	for x in [-42,42]:
		var h := 179 if x>0 else 156
		_turn([[116,26],[135,26,BRONZE],[138,26,GOLD],[140,19,LIGHT],[h-9,19,COPPER],
			[h-8,23,BRONZE],[h,23,GOLD],[h+2,20,LIGHT],[h+2,15,GOLD],[h-9,15,IRON],[h-9,0,IRON]],18,Vector3(x,0,0))
	_boss(0,4,[[70,70],[102,70,BRONZE],[110,66,GOLD],[112,61,LIGHT],[112,54,GOLD],
		[109,52,BRONZE],[110,48,IRON],[113,46,COPPER],[113,0,HIDE]],32)
	for i in 10:
		var v := Vector2.from_angle(i*TAU/10)*60
		_boss(v.x,4+v.y,[[111,4],[114,4,BRONZE],[116,2,LIGHT],[116,0,GOLD]],8)
	for i in [-1,0,1]:
		var h := 41 if i==0 else 25
		_turn([[-23,9],[-18,9,GOLD],[-17,7,BRONZE],[h,7,GLOW],[h+2,9,GOLD],[h+6,7,BRONZE],[h+9,0,GOLD]],12,Vector3(i*23,0,113))
	_plate([-51,-72,51,-72,51,-116,-51,-116],78,104,4,BRONZE,GOLD)
	for y in [-82,-94,-106]:
		_plate([-40,y-4,40,y-4,40,y+4,-40,y+4],103,106,1,IRON,LIGHT)
	for side in [-1,1]:
		_turn([[70,42],[122,42,STEEL],[128,38,GOLD],[145,29,BRONZE],[145,0,STEEL]],16,Vector3.ZERO,Basis(Vector3.BACK,side*PI/2))
		var x: int = side*60
		_plate([x-15,-104,x+15,-104,x+15,107,x-15,107],-131,-60,4,HIDE,WRAP)

func _joint(y: int) -> void:
	_boss(0,y,[[0,38],[22,38,IRON],[26,37,BRONZE],[34,37,GOLD],[37,34,LIGHT],
		[37,28,GOLD],[35,26,BRONZE],[35,20,BRONZE],[39,20,GOLD],[41,17,LIGHT],[41,0,GOLD]],20)

# Local +Y along the link, +Z points out of the hinge.
func _link(length: int, enamel: int) -> void:
	for side in [-1,1]:
		mirror.z = side
		_plate([-28,0,28,0,28,length,-28,length],0,18,4,STEEL,EDGE)
		_plate([-21,24,21,24,21,length-24,-21,length-24],17,20,2,enamel,IRON)
		for y in [40,length-40]:
			_plate([-32,y-9,32,y-9,32,y+9,-32,y+9],0,24,3,GOLD,LIGHT)
			for x in [-18,18]:
				_boss(x,y,[[23,4],[26,4,BRONZE],[27,0,LIGHT]],8)
		if enamel == BLUE:
			_joint(0)
			_joint(length)
		else:
			_joint(length)

func _claw() -> void:
	for side in [-1,1]:
		mirror.z = side
		_plate([0,-5,65,32,118,12,118,30,69,62,0,22],0,15,3,STEEL,EDGE)
		for i in 5:
			var x := 80+i*7
			var y := 33-(x-65)*.38
			_plate([x-4,y+2,x+4,y-1,x,y-6],0,12,1,IRON,EDGE)

func _hammer() -> void:
	_turn([[-85,0],[-85,18,BRONZE],[-81,21,GOLD],[-71,21,GOLD],[-68,16,LIGHT],
		[145,16,WRAP],[151,22,BRONZE],[160,22,GOLD],[226,22,BRONZE],[230,0,LIGHT]],20)
	for i in 9:
		var y := -68+i*15
		_turn([[y,16],[y+2,19,HIDE],[y+13,19,WRAP],[y+15,16,HIDE]],14)
	for side in [-1,1]:
		mirror.z = side
		_plate([-65,153,65,153,74,162,74,216,65,225,-65,225,-74,216,-74,162],0,34,6,STEEL,EDGE)
		for x in [-54,54]:
			_plate([x-4,152,x+4,152,x+4,226,x-4,226],0,35,2,GOLD,LIGHT)
		var star := []
		for i in 24:
			var p := Vector2.from_angle(i*TAU/24)*(32 if i%2==0 else 17)
			star.append_array([p.x,189+p.y])
		_plate(star,33,38,1,GOLD,LIGHT)
		_boss(0,189,[[37,16],[40,14,BRONZE],[43,11,LIGHT],[45,0,GOLD]],16)
