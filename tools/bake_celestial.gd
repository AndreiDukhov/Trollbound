# Godot --headless --script res://tools/bake_celestial.gd
# One indexed mesh per tier. UV.x selects the finish, UV.y the moving assembly.
extends "res://tools/building_baker.gd"

const BRONZE := Color("#a65c29")
const WALNUT := Color("#63341e")
const LIME := Color("#c5af97")
const INDIGO := Color("#18295b")
const ENAMEL := Color("#26519e")
const PLUM := Color("#452061")
const VIOLET := Color("#8347bd")
const LILAC := Color("#d283ff")
const TEAL := Color("#36ffe1")
const ROSE := Color("#ff437b")
const CREAM := Color("#ffde97")
const NIGHT := Color("#14132b")
enum { STILL, DOME, TELESCOPE, ECLIPTIC, PLANETS, ELIXIR, HALO, SIGN }
var moving := STILL
var joint := Vector3.ZERO
var focus := Vector3.ZERO

func _initialize() -> void:
	for kind: String in ["shop", "watch"]:
		for level in range(1,7):
			tier = level
			rng.seed = 197 + level
			moving = STILL
			joint = Vector3.ZERO
			focus = Vector3.ZERO
			if kind == "shop":
				shop()
			else:
				observatory()
			shade_recesses()
			var model := baked_mesh()
			model.set_meta("joint", joint)
			model.set_meta("focus", focus)
			var path := "res://view/celestial/%s_%d.res" % [kind, tier]
			if ResourceSaver.save(model, path, ResourceSaver.FLAG_COMPRESS) != OK:
				quit(1)
				return
			print(kind, tier, " triangles ", model.surface_get_array_index_len(0)/3, " size ", model.get_aabb().size)
	quit()


# Bake short-range ambient occlusion into the vertex colors. Isolate moving
# assemblies so the scope doesn't leave its shadow behind when it turns.
func shade_recesses() -> void:
	var groups := {}
	for i in indices:
		var part := int(codes[i].y)
		if not groups.has(part):
			groups[part] = PackedVector3Array()
		groups[part].append(vertices[i])
	var surfaces := {}
	for part in groups:
		var surface := TriangleMesh.new()
		surface.create_from_faces(groups[part])
		surfaces[part] = surface
	var directions := PackedVector3Array()
	for i in 32:
		var y := (i+0.5)/16.0-1.0
		directions.append(ray(2.399963*i)*sqrt(1.0-y*y)+Y*y)
	for i in vertices.size():
		if codes[i].x >= AMBER:
			continue
		var surface: TriangleMesh = surfaces[int(codes[i].y)]
		var normal := normals[i]
		var point := vertices[i]+normal*0.006
		var shadow := 0.0
		for d in directions:
			var weight := d.dot(normal)
			if weight <= 0.0:
				continue
			var hit := surface.intersect_segment(point,point+d*0.31)
			if not hit.is_empty():
				shadow += weight*(1.0-point.distance_to(hit.position)/0.31)
		var value := clampf(1.0-0.123*shadow,0.29,1.0)
		colors[i] *= Color(value,value,value,1.0)


func vertex(p: Vector3, normal: Vector3, color: Color, kind: int) -> void:
	super.vertex(p, normal, color, kind)
	codes[codes.size()-1] = Vector2(kind, moving)


func ray(angle: float) -> Vector3:
	return Vector3(sin(angle),0,cos(angle))


func tube(a: Vector3,b: Vector3,r: float,col: Color,sides:=8,kind:=METAL) -> void:
	disc((a+b)*0.5,b-a,r,a.distance_to(b),col,sides,kind)


func sphere(o: Vector3, r: float, col: Color, kind:=METAL, sides:=12) -> void:
	for j in 6:
		var a := PI*(j/6.0-0.5)
		var b := a+PI/6
		var h := r*(sin(b)-sin(a))
		disc(o+Y*r*(sin(a)+sin(b))*0.5, Y, maxf(0.001,r*cos(a)), h, col, sides, kind, maxf(0.001,r*cos(b)))


# A continuous metal band in the plane spanned by u and v.
func hoop(o: Vector3,u: Vector3,v: Vector3,r: float,w: float,depth: float,col: Color,kind:=METAL,n:=32) -> void:
	var axis := u.cross(v).normalized()
	var k := axis * depth*0.5
	for j in n:
		var a := TAU*j/n
		var b := TAU*(j+1)/n
		var d := u*cos(a)+v*sin(a)
		var e := u*cos(b)+v*sin(b)
		var p := o+d*r
		var q := o+e*r
		var s := p-d*w
		var t := q-e*w
		face([p-k,q-k,q+k,p+k],d+e,col,kind)
		face([s-k,t-k,t+k,s+k],-d-e,col.darkened(0.25),kind)
		face([s-k,t-k,q-k,p-k],-axis,col,kind)
		face([s+k,t+k,q+k,p+k],axis,col.lightened(0.08),kind)


func star(o: Vector3,u: Vector3,v: Vector3,r: float,col: Color,kind:=METAL) -> void:
	var n := u.cross(v)
	for i in 8:
		var a := i*PI/4
		var b := a+PI/4
		var d := u*cos(a)+v*sin(a)
		var e := u*cos(b)+v*sin(b)
		face([o+n*r*0.23,o+d*r*(1.0 if i%2==0 else 0.31),o+e*r*(0.31 if i%2==0 else 1.0)],n,col,kind)


func crystal(o: Vector3, r: float, h: float, col: Color, tilt := 0.0) -> void:
	var axis := Y.rotated(Z,tilt)
	var p := o+axis*h*0.62
	disc(o+axis*h*0.31,axis,r*0.65,h*0.62,col,6,MAGIC,r)
	disc(p+axis*h*0.19,axis,r,h*0.38,col,6,MAGIC,0.001)


func vial(o: Vector3, r: float, col: Color, fancy:=false) -> void:
	var p := o+Y*r
	sphere(p,r,col,MAGIC)
	disc(p+Y*1.12*r,Y,0.34*r,r,col,10,MAGIC)
	disc(p+Y*1.64*r,Y,0.53*r,0.26*r,GOLD,10)
	disc(p+Y*1.88*r,Y,0.31*r,0.28*r,OAK,9,WOOD)
	disc(p-Y*0.82*r,Y,0.62*r,0.21*r,BRASS,10)
	if fancy:
		disc(p+Y*0.77*r,Y,0.78*r,0.14*r,GOLD,12)
		hoop(p,X,Z,r*1.04,r*0.11,r*0.115,BRASS)
		for f: float in [-1,1]:
			star(p+Z*r*f*1.035,X*f,Y,r*0.55,CREAM,AMBER)


func lantern(o: Vector3, r: float) -> void:
	disc(o,Y,r,r*2.35,LIGHT,8,AMBER,r*1.22)
	disc(o+Y*r*1.60,Y,r*1.64,r,BRONZE,8,METAL,r*0.37)
	disc(o-Y*r*1.27,Y,r*1.22,r*0.45,GOLD,8)
	disc(o-Y*r*1.68,Y,r*0.16,r*0.54,BRONZE,8,METAL,r*0.71)
	for i in 4:
		var d := ray(i*PI*0.5+0.78)
		tube(o+d*r-Y*r*1.16,o+d*r*1.22+Y*r*1.18,0.105*r,BRONZE,5)


func window(o: Vector3,angle: float,w: float,h: float,col:=LIGHT) -> void:
	var rot := Basis(Y,angle)
	var d := rot.z
	var u := rot.x
	var kind := AMBER if col==LIGHT else MAGIC
	block(o,Vector3(w,h,0.025),col,kind,rot)
	disc(o+Y*h/2,d,w*0.50,0.026,col,12,kind)
	for s: float in [-1,1]:
		block(o+u*w*0.53*s,Vector3(w*0.19,h+0.025,0.073),BRONZE,METAL,rot)
	for i in 8:
		var a := PI*i/8
		var b := a+PI/8
		var p := o+Y*h*0.5
		tube(p+(cos(a)*u+sin(a)*Y)*w*0.53,p+(cos(b)*u+sin(b)*Y)*w*0.53,w*0.105,GOLD,6)
	tube(o-Y*h/2+d*0.018,o+Y*(h+w)/2+d*0.018,0.009,IRON,5)
	tube(o-u*w/2+d*0.018,o+u*w/2+d*0.018,0.009,IRON,5)
	block(o-Y*h*0.53,Vector3(w*1.55,0.043,0.088),LIME,STONE,rot)


func steps(z: float, w: float) -> void:
	for i in 3:
		block(Vector3(0,0.024+i*0.042,z-0.071*i),Vector3(w-i*0.026,0.048,0.106),LIME.darkened(0.14-i*0.04),STONE)


func shop() -> void:
	var size := 0.80+tier*0.031
	var h := 0.59+tier*0.041
	var back := -0.084
	var radius := size*0.5
	var mid := Z*back
	var cap := mid+Y*h
	# Foundation and the recessed counter.
	block(mid+Y*0.064,Vector3(size,0.126,0.69),DARK,STONE)
	for i in 6:
		for f: float in [-1,1]:
			block(mid+Vector3((i-2.5)*size/6,0.072,0.318*f),Vector3(size/6-0.004,0.128,0.088),ROCK*rng.randf_range(0.9,1.21),STONE)
			block(mid+Vector3(f*(radius-0.038),0.072,(i-2.5)*0.115),Vector3(0.086,0.126,0.106),ROCK*rng.randf_range(0.9,1.21),STONE)
	steps(0.449,0.41)
	block(mid+Y*0.15,Vector3(size+0.018,0.05,0.725),WALNUT,WOOD)
	for f: float in [-1,1]:
		for z: float in [-0.38,0.19]:
			var foot := Vector3(f*(radius-0.056),0.165,z)
			block(foot+Y*(h-0.13)/2,Vector3(0.084,h-0.10,0.088),OAK,WOOD)
			for y in [0.202,h-0.07]:
				block(Vector3(foot.x,y,z),Vector3(0.111,0.053,0.115),BRONZE if tier>=3 else WALNUT)
			bar(Vector3(foot.x,h-0.19,z),Vector3(foot.x-f*0.147,h-0.018,z),0.041,0.047,OAK_EDGE,WOOD)
		if tier>1:
			var side := Vector3((radius-0.061)*f,(h+0.12)*0.5,back)
			block(side,Vector3(0.049,h-0.1,0.491),LIME if tier>=3 else OAK,STONE if tier>=3 else WOOD)
			window(side+X*0.033*f,f*PI/2,0.155,0.18)
		else:
			bar(Vector3(f*0.357,0.20,-0.36),Vector3(f*0.357,h,0.175),0.047,0.045,OAK,WOOD)
	block(Vector3(0,(h+0.14)/2,-0.376),Vector3(size-0.11,h-0.14,0.04),WALNUT,WOOD)
	for i in 8:
		block(Vector3((i-3.5)*size*0.111,(h+0.14)*0.5,-0.406),Vector3(size*0.107,h-0.14,0.037),OAK*rng.randf_range(0.79,1.10),WOOD)
	var counter := Vector3(0,0.26,0.268)
	block(counter,Vector3(size*0.74,0.24,0.186),WALNUT,WOOD)
	for i in 8:
		block(counter+Vector3((i-3.5)*size*0.09,0,0.096),Vector3(size*0.085,0.174,0.034),OAK*rng.randf_range(0.83,1.18),WOOD)
	for y in [-0.102,0.098]:
		block(counter+Vector3(0,y,0.107),Vector3(size*0.76,0.033,0.031),BRASS)
	block(counter+Y*0.13,Vector3(size*0.81,0.04,0.231),OAK_EDGE,WOOD)
	for i in 5:
		var col: Color = [TEAL,ROSE,LILAC,LIGHT,TEAL][i]
		vial(Vector3((i-2)*0.102,0.41,0.304),0.037 if i%2 else 0.048,col)
	star(counter+Z*0.132,X,Y,0.095,GOLD)
	if tier>=2:
		window(Vector3(0,0.421,-0.348),0,0.247,0.183)
		window(Vector3(0,0.408,-0.435),PI,0.194,0.187)
	for f: float in [-1,1]:
		var bracket := Vector3(f*(radius-0.07),h+0.025,0.405)
		disc(bracket-Y*0.076,Y,0.008,0.151,BRASS,6)
		lantern(bracket-Y*0.184,0.042)
		bar(bracket+Y*0.031,bracket+Y*0.144-Z*0.23,0.032,0.03,BRASS)
		if tier>=3:
			for i in 3:
				crystal(Vector3(f*(radius-0.057+i*0.039),0.077,0.294+0.035*i),0.048,0.207 if i==1 else 0.136,LILAC if f<0 else TEAL,-f*(i-0.7)*0.28)
	awning(size,h)
	if tier==1:
		for f: float in [-1,1]:
			var p := cap+X*f*0.431
			var tri := [p-Z*0.37,p+Z*0.18,p+Y*0.257+Z*0.18]
			face(tri,X*f,PLUM,CLOTH)
			bar(p-Z*0.37,p+Y*0.257+Z*0.18,0.041,0.036,OAK_EDGE,WOOD)
		for j in 9:
			bar(cap+Vector3((j-4)*0.1,0.257,0.18),cap+Vector3((j-4)*0.1,0.033,-0.37),0.102,0.059,VIOLET if j%2==0 else CREAM,CLOTH)
		disc(cap+Vector3(0,0.26,0.184),X,radius*0.061,size+0.17,BRASS)
	else:
		var r := 0.426+0.016*tier
		block(cap,Vector3(size,0.10,0.709),OAK,WOOD)
		cap += Y*0.097-Z*0.068
		disc(cap+Y*0.021,Y,r*0.88,0.265,PLUM,12,WOOD)
		disc(cap,Y,r*0.914,0.033,BRASS,12)
		var tip := spire(cap+Y*0.162,r,0.445+0.052*tier,4+int(tier/2),tier>=3)
		if tier<=4:
			star(tip+Y*0.083,X,Y,0.108,GOLD)
			star(tip+Y*0.083,-X,Y,0.108,GOLD)
		else:
			moving = ELIXIR
			focus = tip+Y*0.20
			vial(focus-Y*0.104,0.104,TEAL if tier==5 else ROSE,true)
			moving = HALO
			hoop(focus,X,Y,0.18,0.016,0.022,GOLD)
			if tier==6:
				hoop(focus,X,(Z+Y*0.33).normalized(),0.234,0.019,0.019,GOLD)
				for s: float in [-1,1]:
					sphere(focus+X*s*0.231,0.041,TEAL,MAGIC,8)
			moving = STILL
		if tier==3:
			chimney(Vector3(-0.31,h+0.143,-0.263))
		if tier>=4:
			turret(Vector3(-0.36,0,-0.267),h+0.57)
			if tier==6:
				turret(Vector3(0.36,0,-0.257),h+0.495)
			else:
				chimney(Vector3(0.303,h+0.159,-0.272))
	# Enamel shop sign, hung clear of the awning.
	joint = Vector3(0,h+0.19,0.543)
	tube(joint-Z*0.32-Y*0.09,joint,0.017,BRASS)
	moving = SIGN
	var sign_center := joint-Y*0.061
	disc(sign_center,Z,0.119,0.031,PLUM,12)
	hoop(sign_center,X,Y,0.136,0.022,0.046,GOLD,METAL,16)
	vial(sign_center+Z*0.04-Y*0.081,0.055,ROSE,true)
	moving = STILL

func awning(size: float,h: float) -> void:
	var w := (size+0.086)/9.0
	var start := 0.087 if tier==1 else 0.201
	var rise := 0.218 if tier==1 else 0.143
	for i in 9:
		var x := w*(i-4)
		var col := VIOLET if i%2==0 else CREAM
		for j in 5:
			var a := j*0.2
			var b := a+0.2
			var p := Vector3(x,h+0.042+rise*(1.0-a)-0.02*sin(a*PI),lerpf(start,0.495,a))
			var q := Vector3(x,h+0.042+rise*(1.0-b)-0.02*sin(b*PI),lerpf(start,0.495,b))
			block((p+q)*0.5,Vector3(w+0.002,0.023,p.distance_to(q)+0.003),col,CLOTH,Basis(X,atan2(p.y-q.y,q.z-p.z)))
		var hem := Vector3(x,h+0.026,0.495)
		block(hem,Vector3(w,0.058,0.026),col,CLOTH)
		disc(hem-Y*0.019,Z,w*0.50,0.026,col,10,CLOTH)
		disc(hem-Y*(w*0.52+0.021),Y,0.012,0.037,GOLD,6)
	disc(Vector3(0,h+0.04,0.492),X,0.018,w*9.5,BRASS)
	for f: float in [-1,1]:
		sphere(Vector3(f*w*4.74,h+0.04,0.492),0.034,GOLD)


# Offset, overlapping rows of curved tiles, pitched more steeply towards the tip.
func spire(o: Vector3,r: float,h: float,rows: int,bent: bool) -> Vector3:
	var sides := 16 if r>0.22 else 10
	var offset := r*0.315 if bent else 0.0
	disc(o,Y,r*0.927,0.067,WALNUT,sides,WOOD)
	disc(o+Y*0.034,Y,r*0.955,0.031,BRASS,sides)
	for j in rows:
		var a := float(j)/rows
		var b := float(j+1)/rows
		var lo := o+Y*(a*h+0.042)+X*offset*pow(a,3)
		var hi := o+Y*(b*h+0.047)+X*offset*pow(b,3)
		var r1 := r*(0.092+0.94*pow(1.0-a,1.56))
		var r2 := r*(0.065+0.90*pow(1.0-b,1.56))
		var skew := TAU*0.5*(j%2)/sides
		for i in sides:
			var d := ray(i*TAU/sides+skew)
			var e := ray((i+1)*TAU/sides+skew)
			var c := VIOLET.lerp(PLUM,rng.randf_range(0.13,0.68))
			var p := lo+r1*d
			var q := lo+r1*e
			var m := (p+q)*0.5-Y*r*0.04
			var v := hi+r2*d
			var u := hi+r2*e
			face([p,m,v],d+e,c,TILE)
			face([m,u,v],d+e,c,TILE)
			face([q,m,u],d+e,c,TILE)
			face([p,q,m],-Y,c.darkened(0.25),TILE)
			face([p,q,q-Y*0.017,p-Y*0.017],d+e,PLUM,TILE)
			if bent and j==1 and i%4==0:
				var axial := (u+v-p-q).normalized()
				var across := (q-p).normalized()
				star((u+v+p+q)*0.25+across.cross(axial)*0.013,across,axial,0.06,CREAM,AMBER)
			if tier>=4 and i%4==2:
				tube((p+q)*0.5,(v+u)*0.5,r*0.019,BRASS,6)
		if j==rows-2 or (tier==6 and j==2):
			disc(lo,Y,r1*1.06,r*0.064,BRASS,sides,METAL,r1*1.06)
	var tip := o+Y*(h+0.061)+X*offset
	disc(tip,Y,r*0.122,0.075,BRASS,10,METAL,r*0.076)
	sphere(tip+Y*0.045,r*0.10,GOLD)
	return tip+Y*0.044


func chimney(o: Vector3) -> void:
	for i in 6:
		block(o+Y*(0.075*i+0.032),Vector3(0.148,0.074,0.149),ROCK*rng.randf_range(0.71,1.09),STONE)
	block(o+Y*0.447,Vector3(0.189,0.054,0.19),BRONZE)
	disc(o+Y*0.48,Y,0.075,0.017,NIGHT)
	for i in 3:
		crystal(o+Y*0.48+X*(i-1)*0.034,0.031,0.108 if i==1 else 0.076,LILAC,(1-i)*0.27)


func turret(o: Vector3,h: float) -> void:
	disc(o+Y*h/2,Y,0.194,h,LIME,10,STONE,0.16)
	for f: float in [0.09,0.32,0.68,0.975]:
		disc(o+Y*h*f,Y,0.194,0.059,BRONZE,10)
	for i in 5:
		var a := i*TAU/5.0
		window(o+Y*(h-0.161)+ray(a)*0.154,a,0.082,0.113,LILAC)
	var tip := spire(o+Y*h,0.219,0.274,3,false)
	crystal(tip,0.042,0.111,TEAL)


func observatory() -> void:
	var deck := 0.713+0.113*tier
	var r := 0.352+tier*0.019
	var stonework := tier>=3
	var footing := 0.19 if tier==1 else 0.34
	# Octagonal foot with fitted blocks.
	disc(Y*0.085,Y,r*1.23,0.16,ROCK,12,STONE,r*1.14)
	disc(Y*0.17,Y,r*1.19,0.053,EDGE,12)
	disc(Y*deck*0.51,Y,r*0.89,deck*0.96,WALNUT if not stonework else DARK,12,WOOD if not stonework else STONE,r*0.74)
	var rows := 2 if not stonework else 5+tier/2
	var step := ((footing if not stonework else deck-0.04)-0.115)/rows
	for j in rows:
		var h := 0.127+step*(j+0.5)
		var rad := r*(1.008-0.186*h/deck)
		for i in 12:
			var a := (i+0.5*(j%2))*TAU/12
			var col := LIME.lerp(ROCK,rng.randf_range(0.12,0.70))
			block(Y*h+ray(a)*rad*0.887,Vector3(rad*0.528,step-0.006,rad*0.218),col,STONE,Basis(Y,a))
	if not stonework:
		for i in 20:
			var a := i*TAU/20
			bar(ray(a)*r*0.87+Y*0.17,ray(a)*r*0.721+Y*deck,0.11,0.076,OAK*rng.randf_range(0.66,1.18),WOOD)
		disc(Y*footing,Y,r*1.039,0.06,IRON,12)
	for i in 8:
		var a := (i+0.5)*PI/4
		var d := ray(a)
		var lo := d*r*1.012+Y*0.155
		var hi := d*r*0.859+Y*(deck-0.073)
		tube(lo,hi,0.065,OAK_EDGE if tier<3 else EDGE,8,WOOD if tier<3 else STONE)
		if tier>=4:
			tube(lo+d*0.058,hi+d*0.058,0.021,BRASS,6)
		for f: float in [0.09,0.78,0.94]:
			disc(lo.lerp(hi,f),hi-lo,0.081,0.047,BRONZE,8)
		if tier>=2:
			block(lo+Y*0.062,Vector3(0.145,0.238,0.159),ROCK,STONE,Basis(Y,a))
		if tier>=3:
			bar(hi-Y*0.159,hi+d*0.151+Y*0.053,0.063,0.055,BRASS)
	door(r)
	for i in range(1,8):
		var a := i*PI/4.0
		var front := ray(a)
		var pos := front*r*(0.914 if stonework else 0.866)
		window(pos+Y*(deck*0.575),a,0.126,0.172+0.013*tier,ICE if tier>4 else LIGHT)
		if tier>=4 and i%2==0:
			window(pos+front*0.02+Y*0.34,a,0.096,0.12)
	if tier>=2:
		for s: float in [-1,1]:
			var angle := s*PI*0.25
			var center := ray(angle)*r*0.994+Y*(deck-0.14)
			pennant(center,angle,0.179,deck*0.43)
	if tier>=5:
		for f: float in [-1,1]:
			var p := X*f*r*0.98+Y*0.18
			disc(p+Y*0.194,Y,0.111,0.41,INDIGO,10)
			for y: float in [0.03,0.35,0.42]:
				disc(p+Y*y,Y,0.126,0.046,BRASS,10)
			crystal(p+Y*0.42,0.082,0.285,TEAL)
	var base := Y*deck
	disc(base-Y*0.092,Y,r*0.90,0.15,IRON,16,METAL,r*1.106)
	disc(base-Y*0.055,Y,r*1.155,0.077,BRASS,16)
	disc(base,Y,r*1.145,0.056,INDIGO if tier>1 else WALNUT,16,TILE)
	disc(base+Y*0.038,Y,r*1.16,0.023,GOLD,16)
	for i in 16:
		var d := ray(TAU*i/16)
		disc(base+d*r*1.144-Y*0.026,d,0.018,0.029,GOLD,6)
		if tier<=2:
			disc(base+d*r*1.06+Y*0.101,Y,0.014,0.138,BRONZE,6)
	if tier<=2:
		hoop(base+Y*0.163,X,Z,r*1.092,0.025,0.026,BRASS,METAL,16)
	stand(base,r)

func door(r: float) -> void:
	steps(r+0.134,0.358)
	var p := Y*0.299+Z*r
	block(p,Vector3(0.246,0.317,0.079),WALNUT,WOOD)
	disc(p+Y*0.156,Z,0.122,0.075,OAK,14,WOOD)
	for i in 9:
		var a := PI*i/9.0
		var b := a+PI/9.0
		var top := p+Y*0.154
		tube(top+0.131*(X*cos(a)+Y*sin(a)),top+0.131*(X*cos(b)+Y*sin(b)),0.033,EDGE,6,STONE)
	for s: float in [-1,1]:
		block(p+X*s*0.13,Vector3(0.045,0.315,0.107),LIME,STONE)
		block(p+Z*0.042+Y*0.101*s,Vector3(0.228,0.021,0.022),BRASS)
	star(p+Z*0.055+Y*0.145,X,Y,0.077,GOLD)
	if tier>=2:
		var roundel := p+Y*0.346
		disc(roundel,Z,0.138,0.079,BRASS,16)
		disc(roundel+Z*0.044,Z,0.112,0.02,INDIGO,16)
		for j in 12:
			var a := j*PI/6
			disc(roundel+Z*0.059+0.094*(X*sin(a)+Y*cos(a)),Z,0.009,0.015,GOLD,5)
		star(roundel+Z*0.059,X,Y,0.094,CREAM,AMBER)


func pennant(o: Vector3,a: float,w: float,h: float) -> void:
	var d := ray(a)
	var u := ray(a+PI/2)
	tube(o-u*w*0.66,o+u*w*0.66,0.019,GOLD)
	for i in 2:
		var x := u*(w*0.5-0.017*i)
		var y := Y*(h-0.025*i)
		var p := o+d*i*0.006-Y*i*0.016
		face([p+x,p-x,p-x-y*0.79,p-y,p+x-y*0.79],d,GOLD if i==0 else BLUE,CLOTH)
	star(o+d*0.014-Y*(h*0.446),u,Y,w*0.369,CREAM)


func stand(base: Vector3,r: float) -> void:
	moving = DOME
	var rim := base+Y*0.093
	joint = base+Y*(0.319 if tier<=2 else 0.194)
	disc(rim-Y*0.026,Y,r*0.87,0.049,BRONZE,24)
	if tier<=2:
		disc(rim,Y,r*0.50,0.069,IRON,12)
		for s: float in [-1,1]:
			var p := joint+X*s*0.131
			for b: float in [-1,1]:
				bar(p,rim+X*s*0.155+Z*b*0.144,0.053,0.044,OAK_EDGE if tier==1 else BRASS)
			disc(p,X,0.077,0.10,BRASS,12)
			disc(p+X*s*0.056,X,0.052,0.033,INDIGO,12)
			disc(p+X*s*0.077,X,0.031,0.022,GOLD,6)
	else:
		dome(rim,r*0.986)
	moving = TELESCOPE
	var axis := Z.rotated(X,-0.46)
	var barrel := 0.093+0.010*tier
	var length := 0.38+0.057*tier
	disc(joint-axis*0.12,axis,barrel*0.58,0.304,BRONZE,16)
	disc(joint-axis*0.272,axis,barrel*0.69,0.036,IRON,16)
	disc(joint+axis*length*0.44,axis,barrel*0.77,length+0.092,ENAMEL if tier>=2 else WALNUT,20,TILE if tier>=2 else WOOD,barrel*1.152)
	for i in 4:
		var t := i*0.32
		disc(joint+axis*length*t,axis,barrel*(0.927+0.368*t),0.039,BRASS,20)
	var end := joint+axis*length
	disc(end,axis,barrel*1.22,0.103,BRONZE,24,METAL,barrel*1.36)
	hoop(end+axis*0.063,X,axis.cross(X),barrel*1.391,barrel*0.249,0.051,GOLD,METAL,24)
	disc(end+axis*0.067,axis,barrel*1.118,0.019,NIGHT,24)
	disc(end+axis*0.085,axis,barrel*0.954,0.031,ICE,24,MAGIC,barrel*0.686)
	disc(end+axis*0.104,axis,barrel*0.686,0.012,TEAL,20,MAGIC,barrel*0.215)
	if tier>=4:
		for i in 12:
			var radial := X.rotated(axis,i*PI/6)
			disc(end+axis*0.089+radial*barrel*1.258,axis,0.011,0.014,BRONZE,6)
			tube(end-axis*0.185+radial*barrel*1.122,end+radial*barrel*1.207,0.012,GOLD,6)
	if tier>=5:
		for s: float in [-1,1]:
			var p := end-axis*0.104+X*s*barrel*1.24
			disc(p,X,0.075,0.053,BRASS,12)
			disc(p+X*s*0.029,X,0.051,0.025,ICE,12,MAGIC)
	moving = STILL


func dome(o: Vector3,r: float) -> void:
	# Two sliding shutters leave a dark slot under the telescope.
	disc(o,Y,r*1.048,0.056,BRASS,24)
	for i in 24:
		var a := i*TAU/24
		var b := (i+1)*TAU/24
		var shutter := i<2 or i>=22
		var col := NIGHT if shutter else ENAMEL.lerp(INDIGO,rng.randf_range(0.028,0.59))
		var k := r*0.985 if shutter else r
		for j in 7:
			var lo := j*PI/15.0
			var hi := lo+PI/15.0
			var p := o+k*(ray(a)*cos(lo)+Y*sin(lo))
			var q := o+k*(ray(b)*cos(lo)+Y*sin(lo))
			var s := o+k*(ray(a)*cos(hi)+Y*sin(hi))
			var t := o+k*(ray(b)*cos(hi)+Y*sin(hi))
			face([p,q,t,s],p-o,col*(0.66+j*0.066),TILE)
			if i==2 or i==22 or (i%3==0 and i!=0):
				tube(p,s,0.024 if i==2 or i==22 else 0.014,BRASS,6)
		if i>=2 and i<22 and i%3==1:
			var d := ray(a+PI/24)
			var tangent := Y.cross(d)
			var pos := o+(d*0.898+Y*0.441)*r
			star(pos,tangent,Y*0.898-d*0.441,0.061,CREAM,AMBER)
	disc(o+Y*r,Y,0.093,0.069,BRASS,16,METAL,0.051)
	if tier==3:
		sphere(o+Y*(r+0.06),0.049,GOLD)
		return
	focus = o+Y*(r+0.139+0.035*(tier-4))
	tube(o+Y*r,focus,0.021,BRASS)
	sphere(focus,0.074 if tier==4 else 0.089,LIGHT,AMBER)
	moving = ECLIPTIC
	var radius := 0.16+(tier-4)*0.065
	var slope := (Z+Y*0.66).normalized()
	hoop(focus,X,slope,radius,0.021,0.023,GOLD)
	sphere(focus+X*radius,0.041,TEAL,MAGIC)
	sphere(focus-X*radius,0.029,ROSE,MAGIC)
	if tier>=5:
		moving = PLANETS
		hoop(focus,Z,(X-Y*0.95).normalized(),radius*0.79,0.015,0.023,BRASS)
		sphere(focus-Z*radius*0.79,0.037,LILAC,MAGIC)
		if tier==6:
			hoop(focus,X,Y,0.215,0.02,0.029,GOLD)
			star(focus+Y*0.226,X,Y,0.081,CREAM,AMBER)
			star(focus+Y*0.226,-X,Y,0.081,CREAM,AMBER)
			hoop(o+Y*0.117,X,Z,r*1.27,0.022,0.032,BRASS,METAL,40)
			for i in 8:
				sphere(o+Y*0.117+ray(i*PI/4)*r*1.259,0.038,ICE,MAGIC,8)
