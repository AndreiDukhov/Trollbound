# godot --headless --path . --script res://tools/bake_troll_gear.gd
# One indexed surface per moving piece, in the local coordinates of its socket.
extends "res://tools/forge_mesh.gd"

const DEST := "res://view/characters/troll_gear/"
enum { BLACK, IRON, STEEL, SILVER, EDGE, RUST, BRASS, GOLD, HIDE, WRAP, RED, BARK, WOOD,
	CUT, MAIL, BONE, IVORY, TEAL, AQUA, FIRE, MAGMA, BLOOD, RUBY, STORM, ICE }
const MODELS := ["log", "mace", "bearded_axe", "sword", "war_axe", "rune_axe", "caldera",
	"reaper", "thunder", "citadel", "winds", "jerkin", "hauberk", "cuirass", "hide_pad",
	"iron_pad", "horn_pad", "vambrace"]
var material := ShaderMaterial.new()


func _initialize() -> void:
	tints = [
		Color("#15141b"), Color("#34313c"), Color("#686779"), Color("#b5bfcb"), Color("#edf5ff"),
		Color("#70351d"), Color("#bf702e"), Color("#ffca65"), Color("#401f18"), Color("#994923"),
		Color("#992220"), Color("#60361e"), Color("#96502a"), Color("#e6a658"), Color("#a5a1a0"),
		Color("#936238"), Color("#e0c599"), Color("#075466"), Color("#1bffe9"), Color("#fa3a05"),
		Color("#ffae22"), Color("#861127"), Color("#ff183c"), Color("#225697"), Color("#47baff")]
	finishes = [
		Vector2(.29,.50),Vector2(.44,.40),Vector2(.46,.35),Vector2(.41,.28),Vector2(.38,.22),
		Vector2(.37,.45),Vector2(.44,.36),Vector2(.34,.26),Vector2(.02,1.81),Vector2(.04,1.62),
		Vector2(.04,1.64),Vector2(0,2.89),Vector2(0,2.77),Vector2(0,2.81),Vector2(.37,3.54),
		Vector2(.04,.69),Vector2(.03,.52),Vector2(.42,.27),Vector2(-1.22,.21),Vector2(-1.3,.27),
		Vector2(-1.8,.21),Vector2(.39,.34),Vector2(-1.56,.25),Vector2(.44,.24),Vector2(-1.47,.22)]
	material.shader = preload("res://view/characters/troll_gear/forged.gdshader")
	var maps := {"steel":"iron.jpg", "relief":"iron_normal.png", "timber":"timber.jpg", "mail":"mail.jpg",
			"leather":"leather.jpg", "mail_relief":"mail_normal.png"}
	for key in maps:
		material.set_shader_parameter(key,load("res://view/art/" + maps[key]))
	for model in MODELS:
		center = Vector3.ZERO
		mirror = Vector3.ONE
		surface = SurfaceTool.new()
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
		surface.set_material(material)
		match model:
			"log", "mace": _club(model == "mace")
			"bearded_axe", "war_axe", "rune_axe": _axe(model != "bearded_axe", model == "rune_axe")
			"sword", "reaper": _sword(model == "reaper")
			"caldera": _hammer()
			"thunder": _glove()
			"citadel": _shield()
			"winds": _greave()
			"jerkin", "hauberk", "cuirass": _torso(MODELS.find(model) - MODELS.find("jerkin") + 1)
			"hide_pad", "iron_pad", "horn_pad": _shoulder(MODELS.find(model) - MODELS.find("hide_pad") + 1)
			"vambrace": _bracer()
		surface.index()
		var mesh := _finish_mesh(surface.commit())
		mesh.resource_name = model
		if MODELS.find(model) < MODELS.find("thunder"):
			# Contact samples only. No physics collider is added to the weapon.
			mesh.set_meta("contact_hull", mesh.create_convex_shape(true, false).points)
		var err := ResourceSaver.save(mesh, DEST + model + ".res", ResourceSaver.FLAG_COMPRESS)
		if err != OK:
			push_error(error_string(err))
			quit(1)
			return
		print(model, " ", mesh.surface_get_array_index_len(0) / 3)
	quit()


# Offline contact shading for the overlapping plates, studs and inlays. Average
# adjacent normals only along gentle curves, preserving the honed edges.
func _finish_mesh(source: ArrayMesh) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var neighbors := {}
	var keys := PackedVector3Array()
	var tree := source.generate_triangle_mesh()
	for i in points.size():
		var key := (points[i] * 100000).round()
		keys.append(key)
		if not neighbors.has(key):
			neighbors[key] = []
		neighbors[key].append(normals[i])
	var samples := PackedVector3Array()
	for k in 28:
		var y := (k+.5)/28.0
		samples.append(Vector3(sqrt(1-y*y),y,0).rotated(Vector3.UP,2.399963*k))
	for i in points.size():
		var n := normals[i]
		var smooth := Vector3.ZERO
		for other: Vector3 in neighbors[keys[i]]:
			if n.dot(other) > .86:
				smooth += other
		n = smooth.normalized()
		normals[i] = n
		if uv[i].x < 0:
			continue
		var axis := Basis(Quaternion(Vector3.UP,n))
		var start := points[i]+n*.0008
		var occluded := 0.0
		for ray in samples:
			var hit := tree.intersect_segment(start, start+axis*ray*.064)
			if not hit.is_empty():
				occluded += 1.0 - smoothstep(.003,.064,start.distance_to(hit.position))
		var ambient := pow(1.0-.76*occluded/samples.size(),1.7)
		var c := colors[i]
		colors[i] = Color(c.r*ambient,c.g*ambient,c.b*ambient)
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	result.surface_set_material(0,material)
	return result


func _stud(at: Vector3, normal: Vector3, r: float, color := GOLD) -> void:
	_turn([[-r*.34,r],[0,r,BLACK],[r*.24,r*.84,BRASS],[r*.51,r*.59,color],[r*.56,0,color]],
		8,at,Basis(Quaternion(Vector3.UP,normal.normalized())))


func _band(y: float, r: float, w: float, face := IRON, rim := BRASS, count := 8) -> void:
	_turn([[y-w*.6,r-12],[y-w*.49,r-2,BLACK],[y-w*.37,r,rim],[y+w*.37,r,face],
		[y+w*.49,r-2,rim],[y+w*.6,r-12,BLACK]],24)
	for i in count:
		var n := Vector3.RIGHT.rotated(Vector3.UP,TAU*i/count)
		_stud(n*r+Vector3.UP*y,n,minf(w*.28,9.0))


func _haft(length: float, radius: float, color := WRAP) -> void:
	_turn([[-171,0],[-162,radius*.92,BRASS],[-149,radius*1.22,STEEL],[-140,radius*1.22,IRON],
		[-124,radius,BRASS],[119,radius,HIDE],[140,radius,WOOD],[length,radius*1.25,WOOD],
		[length+5,0,BARK]],20)
	for i in range(-6,6):
		var y := 20*i
		_turn([[y,radius-1],[y+2,radius+4,HIDE],[y+17,radius+3,color],[y+20,radius-1,HIDE]],18)
	for y in [-127,118]:
		_band(y,radius+9,17,BRASS,GOLD,0)


func _club(spiked: bool) -> void:
	if spiked:
		_haft(416,39)
		_turn([[161,34],[202,60,WOOD],[312,89,BARK],[510,117,WOOD],[590,109,BARK],[602,94,WOOD],
			[603,80,CUT],[603,74,WOOD],[604,52,CUT],[604,47,WOOD],[605,0,CUT]],22)
		for y in [209,332,487,571]:
			_band(y, minf(126,46+y*.17), 38, IRON,STEEL)
		for row in 2:
			for i in 7:
				var n := Vector3.RIGHT.rotated(Vector3.UP,(i+row*.5)*TAU/7)
				_turn([[-20,27],[0,29,IRON],[6,25,BRASS],[10,21,STEEL],[76,0,SILVER]],7,
					n*(83+row*24)+Vector3.UP*(268+row*143),Basis(Quaternion(Vector3.UP,(n+Vector3.UP*.16).normalized())))
	else:
		_turn([[-90,0],[-89,49,CUT],[-75,54,BARK],[90,52,WOOD],[161,99,BARK],[460,110,WOOD],
			[487,94,BARK],[488,82,CUT],[489,78,WOOD],[489,52,CUT],[490,49,WOOD],[491,24,CUT],
			[492,20,WOOD],[492,0,CUT]],32)
		for i in 19:
			var n := Vector3.RIGHT.rotated(Vector3.UP,i*TAU/19)
			_turn([[0,0],[69,18,BARK],[257,15,WOOD if i%3==0 else BARK],[370-i%4*11,0,BARK]],
				7,n*91+Vector3.UP*119,Basis(Quaternion(Vector3.UP,(Vector3.UP+n*.04).normalized())))
		for i in 2:
			var n := Vector3.RIGHT.rotated(Vector3.UP,i*3.65)
			_turn([[0,41],[72,27,BARK],[79,24,WOOD],[80,0,CUT]],13,n*80+Vector3.UP*(220+126*i),
				Basis(Quaternion(Vector3.UP,(n+Vector3.UP*.42).normalized())))
		for i in 5:
			_turn([[61+i*14,52],[64+i*14,59+i*5,HIDE],[72+i*14,60+i*5,WRAP],[76+i*14,55+i*5,HIDE]],20)


# A row of the blade gives the two faces, their offset and the finish toward the tip.
func _section(a: Array, b: Array, colors: Array) -> void:
	for i in range(1,a.size()):
		_quad(a[i-1],a[i],b[i],b[i-1],colors[i-1])


func _axe(large: bool, charged: bool) -> void:
	var y := 674 if large else 488
	var accent := AQUA if charged else BRASS
	var core := TEAL if charged else IRON
	_haft(y+64,37 if large else 31,RED if large else WRAP)
	_band(y-124,56,35)
	_band(183,49,26)
	if large:
		for i in 4:
			_band(254+i*65,48,36,HIDE,BRASS,0)
	_turn([[y-92,40],[y-76,69,BRASS],[y+77,69,IRON],[y+89,59,GOLD],[y+98,39,IRON],[y+162,0,SILVER]],12)
	if not large:
		_turn([[0,56],[84,41,IRON],[95,46,BRASS],[112,46,STEEL],[118,0,SILVER]],8,
			Vector3(0,y,0),Basis(Vector3.BACK,PI*.5))
	for face in [-1,1]:
		mirror.z = face
		for wing in ([1,-1] if large else [1]):
			mirror.x = wing
			center.y = y
			_axe_wing(large,charged)
			_plate([33,-57,94,-68,159,-127,122,-42,102,0,126,60,158,103,84,66,33,60],26,53,6,core,BRASS)
			_plate([46,-25,92,-8,120,59,76,29,46,24],52,57,2,accent,GOLD if not charged else TEAL)
			_stud(Vector3(81,-34,53),Vector3.BACK,10)
		mirror.x = 1
		_plate([0,-116,70,-46,70,53,0,116,-70,53,-70,-46],0,70,8,IRON,STEEL)
		_boss(0,0,[[58,61],[76,66,RUST],[85,57,GOLD],[85,46,BRASS],[89,43,BLACK],
			[96,31,core],[111,22,accent],[118,0,accent]],10)
		center.y = 0


func _axe_wing(large: bool, charged: bool) -> void:
	var prev := []
	for i in 33:
		var v := i/16.0 - 1.0
		var bow := v*v
		var x := 318 - 99*bow
		var y := 215*v - 34*bow
		var bite := 17 if i in [3,11,12,24] else 0
		var row := [
			Vector3(30,58*v,47),
			Vector3(109-24*bow,71*v,43),
			Vector3(163-13*bow,102*v-4*bow,38),
			Vector3(x-77+15*bow, y*.91,30),
			Vector3(x-64+13*bow, y*.93,32),
			Vector3(x-39+8*bow, y*.96,28),
			Vector3(x-10-bite,y*.993,7),
			Vector3(x-bite,y,0)]
		if not large:
			for k in row.size():
				row[k] *= Vector3(.82,.71,.88)
		if i>0:
			_section(prev,row,[IRON,STEEL,TEAL if charged else IRON,AQUA if charged else BRASS,
				STEEL,SILVER,AQUA if charged else EDGE])
		if i==0 or i==32:
			for k in range(1,row.size()):
				var a:Vector3=row[k-1] if i==0 else row[k]
				var b:Vector3=row[k] if i==0 else row[k-1]
				_quad(a,a*Vector3(1,1,0),b*Vector3(1,1,0),b,STEEL)
		prev=row
	if large:
		for i in range(-1,2):
			var x := 189-15*i*i
			var y := i*59
			_plate([x-21,y-20,x+7,y-14,x+26,y,x+7,y+14,x-21,y+20,x-2,y],26,41,2,
				AQUA if charged else BRASS,TEAL if charged else GOLD)


func _sword(reaper: bool) -> void:
	_haft(206,31, RED if reaper else HIDE)
	var accent := RUBY if reaper else GOLD
	var field := BLOOD if reaper else IRON
	for face in [-1,1]:
		mirror.z=face
		# Offset profiles taper the fuller, spine and cutting bevels independently.
		var prev := []
		var rows := [[142,0,68,31],[231,0,89,29],[288,0,78,26],[506,0,77,24],
			[649,0,85,21],[747,0,48,13],[843,0,0,0]]
		if reaper:
			rows = [[146,0,63,31],[227,0,88,31],[311,1,68,29],[468,8,86,26],[529,21,74,26],
				[640,58,98,23],[728,110,123,20],[793,164,92,16],[926,313,0,0]]
		for section: Array in rows:
			var row := []
			for point:Vector2 in [Vector2(-1,0),Vector2(-.76,.81),Vector2(-.36,1),Vector2(-.22,.7),
					Vector2(.22,.7),Vector2(.36,1),Vector2(.76,.81),Vector2(1,0)]:
				row.append(Vector3(section[1]+section[2]*point.x,section[0],section[3]*point.y))
			if not prev.is_empty():
				_section(prev,row,[SILVER,field,STEEL,BLACK,STEEL,field,EDGE])
			prev=row
		for i in 4:
			var x := (i*i*3 if reaper else 0)
			var y := 299+84*i
			_plate([x,y-34,x+13,y,x,y+34,x-13,y],13,24,2,accent,RUST)
		for wing in [-1,1]:
			mirror.x=wing
			_plate([-1,90,90,107,146,153,177,223,105,182,55,178,-1,207],0,37,8,field,BRASS)
			_plate([53,123,128,160,161,201,101,166,43,160],32,42,3,BRASS,GOLD)
			_stud(Vector3(99,149,42),Vector3.BACK,10,SILVER)
		mirror.x=1
		_plate([0,72,77,141,0,263,-77,141],0,47,7,BRASS,GOLD)
		_plate([0,91,57,145,0,225,-57,145],45,54,4,field,BLACK)
		_boss(0,148,[[49,34],[58,39,BRASS],[65,31,GOLD],[71,27,field],[89,0,accent]],8)


func _hammer() -> void:
	_haft(724,39,RED)
	for y in [160,370,475,532]:
		_band(y,60,34)
	center.y = 699
	_turn([[-147,51],[157,51,IRON],[173,59,BRASS],[193,47,STEEL],[198,0,IRON]],10)
	for side in [-1,1]:
		mirror.x=side
		_turn([[-1,147],[89,147,IRON],[105,161,BRASS],[124,161,STEEL],[132,143,BLACK],
			[162,143,FIRE],[167,162,BLACK],[190,162,STEEL],[200,142,RUST],[213,142,MAGMA],
			[223,178,IRON],[264,178,STEEL],[282,156,SILVER],[282,105,IRON],[285,80,BRASS],
			[286,66,FIRE],[307,60,IRON],[316,45,SILVER],[317,0,STEEL]],8,Vector3.ZERO,
			Basis(Vector3.FORWARD,PI*.5)*Basis(Vector3.UP,PI/8))
		for i in 8:
			var n:=Vector3.UP.rotated(Vector3.RIGHT,TAU*i/8)
			_stud(n*164+Vector3.RIGHT*245,n,16)
			_turn([[0,25],[27,23,STEEL],[51,0,SILVER]],6,n*117+Vector3.RIGHT*278,Basis(Vector3.FORWARD,PI*.5))
	for side in [-1,1]:
		mirror=Vector3(1,1,side)
		_plate([0,-169,117,-89,117,89,0,169,-117,89,-117,-89],0,152,11,IRON,BRASS)
		_boss(0,0,[[151,104],[165,104,RUST],[174,95,GOLD],[174,84,BRASS],[177,81,BLACK],
			[182,68,FIRE],[190,55,IRON],[200,36,FIRE],[204,0,MAGMA]],10)
		for i in 8:
			var p:=Vector2.from_angle(i*TAU/8)*55
			_stud(Vector3(p.x,p.y,189),Vector3.BACK,10,STEEL)


# Horizontal sections of a shell. The last parameter lowers the centre of the
# breastplate relative to the arm holes, producing overlapping chevrons.
func _shell(rows: Array, steps := 40) -> void:
	var prev := []
	for i in steps+1:
		var theta := TAU*i/steps
		var x := signf(cos(theta))*pow(absf(cos(theta)),.83)
		var z := signf(sin(theta))*pow(absf(sin(theta)),.83)
		var row := []
		for j in rows.size():
			var s: Array = rows[j]
			row.append(Vector3(x*s[1],s[0]-s[4]*(1-absf(x)),z*s[2]))
			if i>0 and j>0:
				_quad(prev[j-1],prev[j],row[j],row[j-1],s[3])
		prev=row


func _torso(tier:int) -> void:
	var leather := tier==1
	var rim := BONE if leather else BRASS
	var edge := WRAP if leather else GOLD
	var field:int = [0,WRAP,MAIL,IRON][tier]
	center.z=9
	_shell([[-128,142,146,0,9],[-121,161,169,HIDE,10],[-110,167,174,rim,10],
		[-100,165,175,HIDE,10],[-48,178,176,field,7],[20,187,172,field,12],
		[65,158,157,field,32],[77,151,154,rim,34],[81,137,138,HIDE,35],[35,96,98,HIDE,36]])
	# Overlapping lames, with much more exposed mail on the middle tier.
	var layers := 3 if tier==3 else 1
	for j in layers:
		var y := 16-j*40
		var w := 194-j*6
		var d := 189-j*4
		_shell([[y-6,w-21,d-20,0,36],[y,w,d,BLACK,36],[y+7,w+3,d+2,edge,36],
			[y+12,w,d+1,rim,36],[y+41,w-8,d-7,STEEL if tier==3 else HIDE,33],
			[y+52,w-19,d-17,field,32]],32)
	for face in [-1,1]:
		mirror.z=face
		for side in [-1,1]:
			mirror.x=side
			# Straps sweep around the chest and disappear below the shoulder caps.
			var last := []
			for s: Array in [[21,-107,178],[69,-67,169],[103,-22,159],[123,27,147],[130,86,117],[127,127,83]]:
				var next := []
				for t in [-24,-21,-17,17,21,24]:
					next.append(Vector3(s[0]+t, s[1]-t*.29, s[2]-t*.54+(6 if absi(t)==17 else 0)))
				if not last.is_empty():
					_section(last,next,[BLACK,rim,RED if tier>1 else WRAP,rim,BLACK])
				last=next
				_stud(Vector3(s[0],s[1],s[2]+5),Vector3(.4,.1,1),8)
			if tier==3:
				_plate([28,-80,104,-54,76,-90,26,-114],140,174,5,IRON,BRASS)
				_stud(Vector3(61,-83,174),Vector3.BACK,8)
		mirror.x=1
		_plate([0,-145,53,-94,56,-48,0,-13,-56,-48,-53,-94],162,190,6,RUST,edge)
		_plate([0,-130,43,-88,43,-53,0,-25,-43,-53,-43,-88],189,198,4,RED if leather else BLACK,rim)
		if tier==3:
			_skull(-77,198)
		else:
			_boss(0,-76,[[197,28],[205,30,BRASS],[208,23,GOLD],[208,19,RUST],[217,0,edge]],8)


func _skull(y:float, depth:float) -> void:
	var start := center
	center.y += y
	_plate([-28,3,-23,22,-11,28,12,28,24,20,28,1,18,-9,12,-24,-12,-24,-18,-9],
		depth-2,depth+10,4,IVORY,BONE)
	for side in [-1,1]:
		mirror.x=side
		_plate([4,3,22,10,19,-2,7,-5],depth+9,depth+12,1,BLACK,RUST)
		_plate([15,-7,31,2,26,-17,18,-34],depth+7,depth+15,2,IVORY,BONE)
	mirror.x=1
	_plate([-5,-14,0,-4,5,-14],depth+8,depth+12,1,BLACK,RUST)
	center=start


# Tapered, curved tusks with bronze sockets. The tip follows the growing tangent.
func _tusk(at:Vector3, out:Vector3, curve:Vector3, radius:float, metal:=false) -> void:
	var axis := Basis(Quaternion(Vector3.UP,out.normalized()))
	_turn([[-radius,radius*.98],[-5,radius*1.25,BLACK],[0,radius*1.29,BRASS],
		[8,radius*1.17,GOLD],[11,radius*.95,RUST]],12,at,axis)
	var last := []
	for j in 9:
		var t:=j*.125
		var base:=at+out*t+curve*t*t
		var turn:=Basis(Quaternion(out.normalized(),(out+curve*t*2).normalized()))*axis
		var row:=[]
		for i in 12:
			var dir:=Vector3.RIGHT.rotated(Vector3.DOWN,i*TAU/12)
			row.append(base+turn*dir*radius*pow(1-t,.74))
		if j>0:
			for i in 12:
				_quad(last[i-1],row[i-1],row[i],last[i],(STEEL if j<3 else SILVER) if metal else (BONE if j<3 else IVORY))
		last=row


func _shoulder(tier:int) -> void:
	var heavy:=tier==3
	var leather:=tier==1
	var w:int=[0,107,121,138][tier]
	var d:=w+12
	var rim:=BONE if leather else BRASS
	var edge:=WRAP if leather else GOLD
	var field:=WRAP if leather else IRON
	for i in range(1 if leather else tier):
		var y:=-5-i*35
		var r:=w-i*11
		var s:=d-i*12
		_shell([[y-8,r-24,s-25,0,19],[y-4,r-3,s-3,BLACK,19],[y+3,r,s,rim,19],
			[y+8,r,s,edge,19],[y+14,r-2,s-2,field,19],[y+46,r-18,s-15,field,14],
			[y+51,r-40,s-36,STEEL,10]],40)
	_shell([[13,w-3,d-3,0,20],[42,w-9,d-10,field,10],[57,w-19,d-17,field,8],
		[70,w-36,d-33,STEEL if not leather else HIDE,8],[77,w-57,d-55,field,6],[87,0,0,field,0]],40)
	for i in 16:
		var angle := i*TAU/16
		var n := Vector3.RIGHT.rotated(Vector3.DOWN,angle)
		var flat := Vector3(signf(n.x)*pow(absf(n.x),.83),0,signf(n.z)*pow(absf(n.z),.83))
		_stud(flat*Vector3(w-3,0,d-3)+Vector3.UP*(18-15*(1-absf(flat.x))),n,7)
	# Reinforce the outer face with a layered, pointed cheek guard.
	if not leather:
		var offset:=Vector3(w-8,-21,0)
		_turn([[-18,38],[3,40,BRASS],[8,37,GOLD],[8,30,RUST],[13,26,IRON],[19,12,STEEL],[20,0,BRASS]],
			12,offset,Basis(Vector3.FORWARD,PI*.5))
	for face in [-1,1]:
		mirror.z=face
		_plate([0,-44,39,4,26,34,0,57,-26,34,-39,4],d-54,d+3,4,HIDE if leather else STEEL,rim)
		_boss(0,6,[[d,23],[d+7,22,BRASS],[d+11,16,edge],[d+16,0,RED if heavy else IRON]],8)
		if heavy:
			_tusk(Vector3(62,61,83),Vector3(62,41,46),Vector3(-23,33,-7),23)
	mirror.z=1
	if heavy:
		_tusk(Vector3(2,85,4),Vector3(48,85,0),Vector3(-39,19,-15),33)
		_tusk(Vector3(131,36,3),Vector3(79,20,0),Vector3(-12,33,0),23)
	elif tier==2:
		for i in range(-1,2):
			_tusk(Vector3(47,71-i*i*8,i*61),Vector3(31,60-abs(i)*18,i*25),Vector3.ZERO,17,true)


func _bracer() -> void:
	_turn([[24,65],[32,96,BLACK],[38,102,BRASS],[57,100,IRON],[115,95,STEEL],[134,90,IRON],
		[142,71,BLACK],[134,57,HIDE]],32)
	for y in [43,90,127]:
		_band(y,104 if y==43 else 98,19,IRON,BRASS)
	for i in 8:
		var n:=Vector3.RIGHT.rotated(Vector3.DOWN,(i+.5)*TAU/8)
		_turn([[-9,14],[1,15,BLACK],[4,13,BRASS],[9,9,IRON],[16,0,SILVER]],6,n*98+Vector3.UP*67,
			Basis(Quaternion(Vector3.UP,n)))


func _glove() -> void:
	_turn([[-26,50],[-13,88,BLACK],[0,94,STEEL],[79,99,IRON],[115,90,STORM],[139,70,STEEL],[144,0,BLACK]],24)
	for y in [-7,82,117]:
		_band(y,99 if y<100 else 91,22,IRON,BRASS if y<0 else ICE)
	_turn([[17,94],[22,99,IRON],[48,100,STORM],[56,98,STEEL]],24)
	for i in 6:
		var n:=Vector3.RIGHT.rotated(Vector3.DOWN,i*TAU/6)
		_turn([[0,19],[15,17,STEEL],[21,13,BRASS],[26,0,ICE]],6,n*94+Vector3.UP*61,Basis(Quaternion(Vector3.UP,n)))
	for i in range(-1,2):
		var x:=47*i
		_tusk(Vector3(x,121,-49),Vector3(i*13,106,-19),Vector3(0,-6,53),22,true)
		_turn([[54,20],[89,27,STEEL],[111,25,IRON],[117,22,BRASS],[133,15,STORM],[139,0,ICE]],
			8,Vector3(x,0,-59))
	mirror.z=-1
	_plate([0,-19,53,22,38,92,0,122,-38,92,-53,22],67,102,6,STEEL,BRASS)
	_plate([0,-8,42,26,29,84,0,112,-29,84,-42,26],100,108,5,STORM,IRON)
	_plate([4,3,23,3,6,43,23,43,-17,99,-4,58,-20,58],107,112,1,ICE,SILVER)


func _shield() -> void:
	# Boss, layered kite shield and reinforced central spine.
	var outline:=[0,-212,119,-65,159,99,97,163,0,193,-97,163,-159,99,-119,-65]
	_plate(outline,0,24,12,IRON,SILVER)
	mirror.z=-1
	_plate(outline,0,24,8,HIDE,IRON)
	_turn([[-111,22],[111,22,WRAP]],12,Vector3(0,0,74))
	for y in [-97,97]:
		_boss(0,y,[[19,31],[69,31,IRON],[78,25,BRASS],[79,0,IRON]],12)
	mirror.z=1
	_plate([0,-184,104,-55,138,94,87,145,0,171,-87,145,-138,94,-104,-55],23,34,6,STORM,BRASS)
	_plate([0,-179,40,-61,32,93,0,162,-32,93,-40,-61],33,51,7,STEEL,EDGE)
	for side in [-1,1]:
		mirror.x=side
		_plate([0,-88,102,-9,127,83,81,56,0,24],31,46,6,IRON,BRASS)
		_plate([30,-63,98,-2,114,52,87,33],45,53,3,STORM,ICE)
		for p in [Vector3(92,118,35),Vector3(87,-52,35),Vector3(121,31,34)]:
			_stud(p,Vector3.BACK,12)
	mirror.x=1
	_boss(0,20,[[42,71],[60,68,IRON],[72,63,GOLD],[73,54,BRASS],[81,43,STORM],[105,0,ICE]],8)


func _greave() -> void:
	_turn([[-117,69],[-101,90,BLACK],[-72,91,IRON],[3,86,STEEL],[24,70,BLACK]],20)
	for y in [-94,-20]:
		_band(y,94,19,IRON,BRASS)
	_plate([0,-125,61,-78,71,7,0,64,-71,7,-61,-78],53,103,7,IRON,BRASS)
	_plate([0,-102,28,-27,0,29,-28,-27],100,114,5,STORM,GOLD)
	_boss(0,-24,[[110,20],[121,17,BRASS],[131,0,ICE]],6)
	for side in [-1,1]:
		mirror.x=side
		for i in 3:
			var y:=21-29*i
			_plate([37,y-47,72,y-34,124-i*9,y+48,65,y+7],22,51,6,STEEL if i==1 else SILVER,GOLD)

