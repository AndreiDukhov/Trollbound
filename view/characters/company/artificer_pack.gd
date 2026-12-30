extends RefCounted

# Normalised to the wearer's height. Bind every rigid part independently:
# the elbow moves by solving two fixed lengths, never by stretching steel.
const BOILER := preload("res://view/characters/company/artificer_boiler.res")
const UPPER := preload("res://view/characters/company/artificer_upper.res")
const LOWER := preload("res://view/characters/company/artificer_lower.res")
const PINCER := preload("res://view/characters/company/artificer_pincer.res")
const ARM := .320
const FOREARM := .405
const OFFSET := Vector3(0,.710,-.165)

var tank: MeshInstance3D
var sleeves: Array[MeshInstance3D] = []
var uppers: Array[MeshInstance3D] = []
var lowers: Array[MeshInstance3D] = []
var jaws: Array[MeshInstance3D] = []


func _piece(parent: Node3D, mesh: Mesh, label: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	part.mesh = mesh
	parent.add_child(part)
	return part


func _init(parent: Node3D) -> void:
	tank = _piece(parent,BOILER,"SteamPack")
	# Round socket inserts cover the open cuts in the generated arm meshes.
	sleeves.append(_piece(parent,preload("res://view/characters/company/artificer_sleeve.res"),"Sleeve"))
	sleeves.append(_piece(parent,preload("res://view/characters/company/artificer_bearing.res"),"Bearing"))
	for side in ["R","L"]:
		uppers.append(_piece(parent,UPPER,"Lift"+side))
		lowers.append(_piece(parent,LOWER,"Reach"+side))
		jaws.append(_piece(parent,PINCER,"Top"+side))
		jaws.append(_piece(parent,PINCER,"Bottom"+side))


func _link(start: Vector3, end: Vector3, normal: Vector3) -> Transform3D:
	var along := (end-start).normalized()
	return Transform3D(Basis(along.cross(normal),along,normal),start)


func pose(back: Transform3D, deploy: float, cycle: float, seconds: float, inset: float) -> void:
	tank.transform = back * Transform3D(Basis(Vector3.UP,PI),OFFSET)
	for i in 2:
		var side := 2*i-1
		var radius := .69 if i == 0 else .86
		sleeves[i].transform = back*Transform3D(Basis.from_scale(Vector3.ONE*radius),Vector3(side*.116,.779,-.031))
		var socket := back*(OFFSET+Vector3(.145*side,0,0))
		var rest := back*Vector3(.223*side,1.069+.012*sin(seconds*2.7+side),.029)
		var t := fposmod(cycle,1.0)
		var clamp_down := smoothstep(.08,.30,t)*(1.0-smoothstep(.70,.98,t))
		var work := Vector3(.348*side,.824+side*.046,.375+inset)
		# Raise the tools clear of the shoulders before approaching the panel.
		var target := rest.lerp(work,deploy)+Vector3.UP*(.108*sin(deploy*PI))
		var axis := (target-socket).normalized()
		var d := clampf(socket.distance_to(target),.09,ARM+FOREARM-.0001)
		var along := (ARM*ARM-FOREARM*FOREARM+d*d)/(2.0*d)
		var pole := Vector3(side*lerpf(.43,.24,deploy),1.0,-.17)
		var bend := pole.slide(axis).normalized()
		var elbow := socket+axis*along+bend*sqrt(maxf(0,ARM*ARM-along*along))
		var wrist := socket+axis*d
		var normal := bend.cross(axis).normalized()
		uppers[i].transform = _link(socket,elbow,normal)
		lowers[i].transform = _link(elbow,wrist,normal)
		var opening := lerpf(.17,.045-.077*clamp_down,deploy)
		var pitch := lerpf(.51+.055*sin(seconds*2.0+side),0.0,deploy)
		for j in 2:
			var rot := Basis(Vector3.UP,-PI/2-1.10*side*(1.0-deploy))*Basis(Vector3.BACK,pitch+opening*(1-2*j))
			if j == 1:
				rot *= Basis(Vector3.RIGHT,PI)
			jaws[2*i+j].transform = Transform3D(rot,wrist)
