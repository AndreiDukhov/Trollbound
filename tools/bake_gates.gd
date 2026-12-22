# Rebuild with Godot --headless --script res://tools/bake_gates.gd.
# Work in front elevation (X across, Y up), then mount the meshes across local Z.
extends "res://tools/building_baker.gd"

var hinge: float
var post: float
var peak: float
var eave: float
var arch: bool
var pivot := 0.0
var flag_origin := 0.0

func _initialize() -> void:
	for level in range(1, 16):
		tier = level
		rng.seed = tier * 997
		hinge = 2.82 if tier < 3 else 2.64
		post = hinge + (0.32 if tier < 3 else 0.60)
		peak = [0.0,1.66,1.99,2.18,2.40,2.18,2.24,2.49,2.20,2.25,2.29,2.32,2.36,2.4,2.45,2.52][tier]
		eave = 1.88 + tier * 0.069 + (0.32 if tier>=3 else 0.0)
		arch = tier in [5,6] or tier >= 8
		pivot = hinge
		leaf()
		save_mesh("leaf")
		pivot = 0.0
		for sign_x: float in [-1.0, 1.0]:
			mirror = sign_x
			tower()
			if arch:
				bridge()
		mirror = 1.0
		if arch:
			for f: float in [-1.0,1.0]:
				crest(f)
		save_mesh("frame")
	quit()


func save_mesh(label: String) -> void:
	var mesh := baked_mesh()
	mesh.set_meta("hinge", hinge)
	mesh.set_meta("post", post)
	mesh.set_meta("eave", eave)
	mesh.set_meta("peak", peak)
	var err := ResourceSaver.save(mesh, "res://view/gates/%s_%02d.res" % [label, tier], ResourceSaver.FLAG_COMPRESS)
	assert(err == OK)
	print(label, tier, " triangles ", mesh.surface_get_array_index_len(0)/3)


func vertex(p: Vector3, normal: Vector3, color: Color, kind: int) -> void:
	vertices.append(Vector3(mirror * (p.x - pivot), p.y, p.z))
	normals.append(Vector3(mirror * normal.x, normal.y, normal.z))
	colors.append(color.srgb_to_linear())
	codes.append(Vector2(kind, clampf((p.x-flag_origin)*mirror, 0, 1) if flag_origin != 0.0 else 0.0))


func curve(x: float) -> float:
	var t := clampf(x/hinge,0,1)
	var rise := 0.22 if tier<4 else 0.49
	return peak-rise*(pow(t,1.65) if tier>=4 else sin(t*PI*0.5))


func leaf() -> void:
	var count := 6 if tier==1 else 9
	var step := (hinge-0.045)/count
	var thick := 0.16 if tier<=2 else 0.22
	for i in count:
		var x := 0.023 + step*(i+0.5)
		var w := step*(0.78 if tier==1 else 0.956)
		var h := curve(x)
		var timber := OAK.lerp(DARK, minf(0.43,tier*0.031))*rng.randf_range(0.88,1.13)
		if tier==1:
			h -= 0.19
			for f: float in [-1.0,1.0]:
				var p := Vector3(x,h,f*thick*0.5)
				face([p-X*w/2,p+X*w/2,p+Y*0.20],Z*f,timber,WOOD)
				face([p-X*w*0.5*f,p-X*w*0.5*f-Z*thick*f,p+Y*0.20-Z*thick*f,p+Y*0.20],Y,OAK_EDGE,WOOD)
		block(Vector3(x,(h+0.07)*0.5,0), Vector3(w,h-0.07,thick),timber,WOOD)
		if tier>=2:
			bar(Vector3(x-w/2,curve(x-w/2)-0.02,0), Vector3(x+w/2,curve(x+w/2)-0.02,0),0.065,thick+0.012,timber,WOOD)
	for f: float in [-1.0,1.0]:
		var z := f*(thick/2+0.034)
		var trim := OAK_EDGE if tier==2 else IRON
		var type := WOOD if tier==2 else METAL
		if tier==1:
			for y: float in [0.40,1.06]:
				block(Vector3(hinge*0.5,y,z),Vector3(hinge-0.05,0.135,0.095),OAK,WOOD)
				block(Vector3(hinge-0.46,y,z+f*0.06),Vector3(0.93,0.16,0.064),IRON)
				for x: float in [0.24,hinge-0.82,hinge-0.24]:
					pin(Vector3(x,y,z+f*(0.1 if x>1 else 0.05)),f,0.041)
			continue
		if tier in [2,5,6]:
			for d: float in [-1.0,1.0]:
				bar(Vector3(0.19,0.93-0.68*d,z),Vector3(hinge-0.18,0.93+0.68*d,z),0.135,0.067,OAK_EDGE if tier<6 else IRON,WOOD if tier<6 else METAL)
		if tier==6 or tier>=11:
			for x: float in [0.408,hinge-0.412]:
				var cap := curve(x)-0.098
				block(Vector3(x,0.5*cap,z),Vector3(0.132,cap-0.16,0.07),IRON if tier==6 else BRASS.darkened(0.37))
				for y in [0.41,1.33]:
					pin(Vector3(x,y,z+0.048*f),f,0.044,BRASS)
		if tier>=10:
			for i in 4:
				var x := 0.26+0.53*i
				bar(Vector3(x,0.26,z),Vector3(x+0.43,0.74,z),0.163,0.047,BRASS if tier<13 else IRON)
		var rails := [0.22,1.63] if tier==2 else [0.24,0.93]
		if tier>=10:
			rails=[0.205,0.80,1.66]
		elif tier==6:
			rails=[0.23,0.93,1.52]
		for y: float in rails:
			block(Vector3(hinge/2,y,z+f*0.036),Vector3(hinge-0.02,0.155,0.095),trim,type)
			for i in 6:
				pin(Vector3(0.33+i*0.395,y,z+f*0.092),f,0.032,EDGE if tier<10 else BRASS)
		for x: float in [0.133,hinge-0.145]:
			var h := curve(x)
			block(Vector3(x,0.5*h+0.035,z+f*0.058),Vector3(0.20,h-0.07,0.123),trim,type)
			for y: float in [0.23,0.48,0.93,h-0.17]:
				pin(Vector3(x,y,z+f*0.13),f,0.041,EDGE if tier<7 else BRASS)
		for i in 8:
			var a := i*hinge/8.0
			var b := (i+1)*hinge/8.0
			var offset := 0.12 if tier>2 else 0.075
			var p := Vector3(a,curve(a)-offset,z+f*0.025)
			var q := Vector3(b,curve(b)-offset,z+f*0.025)
			bar(p,q,0.185,0.102,trim if tier!=4 else OAK_EDGE,type)
			pin((p+q)*0.5+Z*f*0.05,f,0.03)
		if tier in [4,5,6,7]:
			var o := Vector3(0.34,1.11,z+f*0.121)
			pin(o,f,0.077,BRASS)
			o.y -= 0.117
			for i in 14:
				var a := TAU*i/14
				var b := TAU*(i+1)/14
				bar(o+0.14*(X*cos(a)+Y*sin(a)),o+0.14*(X*cos(b)+Y*sin(b)),0.035,0.046,BRASS)
		if tier>=14:
			for x in [0.12,hinge-0.14]:
				block(Vector3(x,1.14,z+f*0.118),Vector3(0.051,1.73,0.044),BRASS)
			if tier==15:
				for x in [0.4,hinge-0.41]:
					var p := Vector3(x,1.26,z+f*0.109)
					block(p,Vector3(0.245,0.245,0.068),GOLD,METAL,Basis(Z,PI*0.25))
					gem(p+Z*f*0.055,0.10)
		if tier>=13:
			runes(f,z+f*0.102)
	for y: float in [0.40,1.07 if tier==1 else 1.53]:
		disc(Vector3(hinge,y,0),Y,0.122,0.338,IRON,10)
		block(Vector3(hinge-0.144,y,0),Vector3(0.302,0.107,0.189),IRON)
		for d: float in [-1.0,1.0]:
			disc(Vector3(hinge,y+d*0.155,0),Y,0.14,0.06,BRASS if tier>4 else EDGE)
	if tier==7:
		for i in 5:
			var x := 0.27+i*0.51
			var o := Vector3(x,curve(x),0)
			disc(o,Y,0.106,0.085,BRASS,8)
			disc(o+Y*0.138,Y,0.092,0.23,IRON,8,METAL,0.006)


func runes(f: float, z: float) -> void:
	for i in range(tier-11):
		var p := Vector3(0.25+0.185*i,0.29,z+f*0.033)
		for k in 6:
			var q := p+Vector3(rng.randf_range(-0.09,0.19)+0.045*i,0.13+0.019*i,0)
			bar(p,q,0.021+0.006*(tier-13),0.012,ICE,RUNE)
			if k in [1,4]:
				bar(q,q+Vector3(0.18,0.07,0),0.017,0.012,ICE,RUNE)
			p=q

func tower() -> void:
	var o := X*post
	if tier<3:
		block(o+Y*eave/2,Vector3(0.47,eave,0.50),OAK,WOOD)
		block(o+Y*(eave-0.09),Vector3(0.57,0.17,0.57),OAK_EDGE,WOOD)
		disc(o+Y*(eave+0.087),Y,0.41,0.21,OAK_EDGE,4,WOOD,0.08)
		for y in [0.18,eave-0.14]:
			block(o+Y*y,Vector3(0.57,0.112,0.584),IRON)
			for f: float in [-1,1]:
				pin(o+Y*y+Z*f*0.305,f,0.043,BRASS)
		if tier==2:
			block(o+Y*0.215,Vector3(0.63,0.43,0.64),ROCK,STONE)
			for f: float in [-1,1]:
				lantern(o+Y*1.35+Z*f*0.43,f)
		return
	var mechanical := tier>=9
	var width := 1.04 if tier<9 else 1.15
	var bottom := eave-(0.64 if tier<9 else 0.96)
	block(o+Y*bottom/2,Vector3(width-0.072,bottom,width-0.056),DARK,STONE)
	var courses := 6 if tier<9 else 5
	var step := bottom/courses
	for i in courses:
		var w := width+(0.21 if i==0 else 0.07 if i==1 else 0.0)
		var count := 3 if i%2==0 else 2
		for j in count:
			var a := o+Y*((i+0.5)*step)+X*w*((j+0.5)/count-0.5)
			block(a,Vector3(w/count-0.012,step-0.012,w-0.026),ROCK*rng.randf_range(0.78,1.14),STONE)
		if tier>=11 and i<3:
			for f: float in [-1.0,1.0]:
				var brace := o+Y*0.54+X*0.496+Z*f*(0.583+0.061*i)
				if i==0:
					bar(brace+X*0.111-Y*0.49,brace-X*0.045+Y*0.45,0.222,0.21,IRON)
					bar(brace+X*0.111-Y*0.49+Z*f*0.11,brace-X*0.045+Y*0.45+Z*f*0.11,0.068,0.041,BRASS)
		if i<2 and tier>=11:
			block(o+X*0.702+Y*step*(i+0.5),Vector3(0.36,step-0.012,w),ROCK,STONE)
	for y: float in [bottom,eave]:
		if mechanical:
			disc(o+Y*y,Y,0.638,0.175,BRASS,16)
			for i in 12:
				var a := i*TAU/12
				var d := X*cos(a)+Z*sin(a)
				disc(o+Y*y+d*0.633,d,0.039,0.04,IRON,6)
		else:
			block(o+Y*y,Vector3(1.19,0.18,1.16),ROCK.lightened(0.12),STONE)
	if tier<9:
		block(o+Y*(bottom+0.32),Vector3(0.90,0.63,0.88),OAK.darkened(0.63),WOOD)
		for f: float in [-1,1]:
			var p := o+Y*(bottom+0.32)+Z*f*0.456
			block(p,Vector3(0.31,0.41,0.04),LIGHT,AMBER)
			for s: float in [-1,1]:
				block(p+X*s*0.344,Vector3(0.25,0.51,0.21),ROCK,STONE)
			for dir in [X,Y]:
				bar(p-dir*0.21+Z*f*0.035,p+dir*0.21+Z*f*0.035,0.035,0.04,IRON)
			if tier<6:
				lantern(p+Z*f*0.24-Y*0.36,f)
	else:
		var mid := o+Y*(bottom+0.48)
		if tier<12:
			disc(mid-Y*0.398,Y,0.525,0.16,IRON,16)
			disc(mid-Y*0.307,Y,0.453,0.042,LIGHT,16,AMBER)
		for i in 10:
			var a := i*TAU/10
			var d := X*cos(a)+Z*sin(a)
			disc(mid+d*0.54,Y,0.049,0.91,BRASS if tier>=11 else IRON,7)
			for s: float in [-1,1]:
				disc(mid+d*0.54+Y*s*0.335,Y,0.064,0.107,GOLD,8)
		if tier>=12:
			disc(mid,Y,0.497,0.77,ICE,16,MAGIC)
			if tier>=14:
				for f: float in [-1,1]:
					gem(mid+Z*f*0.57,0.221 if tier==14 else 0.275)
		pipe(o,bottom)
	for f: float in [-1,1]:
		banner(o+Z*f*(width*0.5+0.108)+Y*(bottom-0.133),f,bottom-0.36)
	if tier==6 or tier==7:
		for f: float in [-1,1]:
			for y: float in [0.09,0.542]:
				var p := o+Z*0.585*f+Y*y*bottom
				for s in [-1,1]:
					block(p+X*s*0.444,Vector3(0.31,0.143,0.13),IRON)
					pin(p+X*s*0.444+Z*f*0.07,f,0.04,BRASS)
	if tier>=11:
		disc(o+Y*(eave+0.147),Y,0.641,0.075,IRON,16)
	if mechanical:
		for i in 5:
			var a := i*PI/11
			var b := (i+1)*PI/11
			disc(o+Y*(eave+0.06+0.25*(sin(a)+sin(b))),Y,0.635*cos(a),0.50*(sin(b)-sin(a)),BLUE,16,TILE,0.635*cos(b))
			for j in 8:
				var u := X*cos(j*PI/4)+Z*sin(j*PI/4)
				bar(o+Y*(eave+0.06+0.5*sin(a))+u*0.637*cos(a),o+Y*(eave+0.06+0.5*sin(b))+u*0.637*cos(b),0.036,0.034,BRASS)
	else:
		var tile := BLUE if tier>=4 else ROCK
		for j in 3:
			var r := 0.776-j*0.208
			disc(o+Y*(eave+0.14+j*0.134),Y,r,0.16,tile.lightened(j*0.06),8,TILE,r-0.232)
		disc(o+Y*(eave+0.069),Y,0.779,0.075,IRON,8)
		for j in 8:
			var a := TAU*(j+0.5)/8
			var d := X*cos(a)+Z*sin(a)
			bar(o+d*0.773+Y*(eave+0.106),o+d*0.115+Y*(eave+0.518),0.027,0.026,IRON)
	disc(o+Y*(eave+0.56),Y,0.163,0.118,BRASS,10)
	disc(o+Y*(eave+0.685),Y,0.116,0.17,GOLD,6,METAL,0.006)
	if tier in [5,6]:
		var pole := o+Y*(eave+0.58)
		disc(pole+Y*0.275,Y,0.031,0.59,BRASS,8)
		disc(pole+Y*0.62,Y,0.062,0.093,GOLD,8,METAL,0.012)
		flag_origin=post
		for i in 12:
			var w := 0.079
			var h := 0.30 if i<10 else 0.30-(i-9)*0.07
			block(pole+X*mirror*(i+0.5)*w+Y*0.378,Vector3(w+0.006,h,0.036),BLUE,FLAG)
		for f: float in [-1,1]:
			sun(pole+X*mirror*0.33+Y*0.38+Z*f*0.023,0.072,f)
		flag_origin=0.0


func pipe(o: Vector3, bottom: float) -> void:
	var p := o+X*0.48+Y*(bottom+0.34)
	var bend := p+X*0.31
	disc(p+X*0.155,X,0.121,0.34,BRASS)
	disc(bend-Y*0.39,Y,0.122,0.80,BRASS)
	disc(bend,Y,0.134,0.22,BRASS,12,METAL,0.102)
	for y in [0.17,0.43,0.76]:
		disc(bend-Y*y,Y,0.153,0.075,IRON)
	if tier>=14:
		for f: float in [-1,1]:
			var strut := o+X*0.68+Z*f*0.41
			disc(strut+Y*0.91,Y,0.133,1.26,IRON,8)
			for y in [0.45,1.32,1.48]:
				disc(strut+Y*y,Y,0.152,0.07,BRASS,8)
	if tier>=10:
		for f: float in [-1,1]:
			var a := o-X*0.56+Y*1.18+Z*0.44*f
			disc(a,Y,0.098,1.42,BRASS,10)
			disc(a,Y,0.109,0.73,LIGHT if tier<13 else ICE,10,AMBER if tier<13 else MAGIC)
			for y in [-0.46,0.46]:
				disc(a+Y*y,Y,0.14,0.137,IRON,10)


func lantern(o: Vector3, f: float) -> void:
	disc(o,Y,0.115,0.34,LIGHT,6,AMBER,0.163)
	disc(o+Y*0.239,Y,0.207,0.154,IRON,6,METAL,0.03)
	disc(o-Y*0.18,Y,0.144,0.07,BRASS,6)
	disc(o+Y*0.359,Y,0.023,0.156,IRON,8)
	bar(o+Y*0.415,o+Y*0.415-Z*f*0.26,0.055,0.049,IRON)
	for i in 6:
		var d := X*cos(i*PI/3)+Z*sin(i*PI/3)
		bar(o+d*0.117-Y*0.175,o+d*0.167+Y*0.174,0.021,0.023,BRASS)


func banner(o: Vector3, f: float, length: float) -> void:
	disc(o,X,0.043,0.74,BRASS,8)
	for s: float in [-1,1]:
		disc(o+X*s*0.374,X,0.068,0.069,GOLD,8)
	for i in 2:
		var w := 0.306-0.032*i
		var p := o+Z*(0.024*i+0.013)*f-Y*0.025
		var h := length-0.06*i
		var col := GOLD if i==0 else BLUE
		face([p-X*w,p+X*w,p+X*w-Y*(h-0.16),p-Y*h,p-X*w-Y*(h-0.16)],Z*f,col,CLOTH)
	sun(o+Z*f*0.066-Y*length*0.473,0.139,f)


func sun(o: Vector3, r: float, f: float) -> void:
	disc(o,Z*f,r,0.041,GOLD,14)
	for i in 8:
		var a := i*PI/4
		var d := X*cos(a)+Y*sin(a)
		var c := d.cross(Z)*r*0.262
		face([o+d*r*1.05-c,o+d*r*1.05+c,o+d*r*1.86],Z*f,GOLD,METAL)


func gem(o: Vector3, r: float) -> void:
	for i in 6:
		var a := TAU*i/6
		var b := TAU*(i+1)/6
		var v := r*(X*cos(a)+Z*sin(a))
		var w := r*(X*cos(b)+Z*sin(b))
		for s: float in [-1,1]:
			face([o+v,o+w,o+Y*r*1.71*s],v+w,ICE,MAGIC)

func bridge() -> void:
	var count := 9
	var step := (hinge+0.21)/count
	for i in count:
		var x := i*step
		var p := Vector3(x,curve(x)+0.26,0)
		var q := Vector3(x+step,curve(x+step)+0.26,0)
		bar(p,q,0.343,0.53,ROCK*rng.randf_range(0.82,1.10),STONE)
		bar(p+Y*0.199,q+Y*0.199,0.084,0.57,BRASS if tier>=10 else EDGE)
		bar(p-Y*0.162,q-Y*0.162,0.089,0.55,IRON)
		for f: float in [-1,1]:
			var offset := Z*f*0.285
			bar(p+offset-Y*0.076,q+offset-Y*0.076,0.059,0.048,ICE if tier>=13 else IRON,RUNE if tier>=13 else METAL)
			if i%2==1:
				pin((p+q)*0.5+offset+Y*0.056,f,0.032,BRASS)
		if tier>=14:
			for f: float in [-1.0,1.0]:
				var shift := Z*f*0.292+Y*0.165
				bar(p+shift,q+shift,0.071,0.086,GOLD)
				if i%2==0:
					disc(p+shift,Z*f,0.059,0.109,BRASS,8)
		if tier>=11:
			bar(p+Y*0.282,q+Y*0.282,0.085,0.125,BRASS)
			if i%3==1:
				disc(p+Y*0.282,(q-p).normalized(),0.102,0.10,IRON,8)
	for f: float in [-1,1]:
		var o := Vector3(hinge,curve(hinge)+0.27,0.307*f)
		block(o,Vector3(0.30,0.55,0.12),IRON)
		pin(o+Z*0.064*f,f,0.093,BRASS)


func crest(f: float) -> void:
	var o := Vector3(0,peak+0.253,f*0.34)
	if tier<8:
		block(o,Vector3(0.39,0.58,0.196),BRASS)
		block(o+Z*f*0.114,Vector3(0.211,0.211,0.051),IRON,METAL,Basis(Z,PI*0.25))
		pin(o+Z*f*0.148,f,0.06,GOLD)
		return
	var radius := 0.391 if tier<15 else 0.475
	disc(o,Z*f,radius,0.19,BRASS,16)
	if f>0:
		disc(o-Z*0.34,Z,radius*0.918,0.52,IRON,16)
	disc(o+Z*f*0.098,Z*f,radius-0.059,0.074,DARK,16)
	for i in 10:
		var a := i*TAU/10
		var d := X*cos(a)+Y*sin(a)
		block(o+d*radius,Vector3(0.144,0.124,0.19),BRASS,METAL,Basis(Z,a))
		if tier<13:
			pin(o+d*radius*0.716+Z*f*0.157,f,0.027,GOLD)
	if tier<13:
		disc(o+Z*f*0.148,Z*f,0.178,0.105,BRASS,12)
		pin(o+Z*f*0.212,f,0.094,GOLD)
	else:
		var r: float = [0.222,0.273,0.342][tier-13]
		gem(o+Z*f*0.19,r)
		for d: float in [-1,1]:
			for s: float in [-1,1]:
				var a := o+Z*f*0.215+X*r*1.19*s
				var b := o+Z*f*0.215+Y*r*1.85*d
				bar(a,b,0.056,0.084,GOLD)





