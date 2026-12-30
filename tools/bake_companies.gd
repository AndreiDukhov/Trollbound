# Run from the project with Godot --headless --script res://tools/bake_companies.gd.
# Inputs are the unpacked, +Z facing Studio exports. Only the baked scenes ship.
extends SceneTree

const FABRIC := preload("res://view/characters/company/livery.gdshader")
const DEST := "res://view/characters/company/"
const SOURCE := "res://../Референсы/"
# Joint measurements relative to each figure's standing height.
# Hip height, hip width / 2, knee, shoulder xyz, elbow x, grip x, neck.
const PROFILES := {
	"engineer1": [.485,.079,.236,.114,.790,-.035,.279,.434,.864],
	"engineer2": [.473,.077,.249,.119,.783,-.031,.247,.405,.862],
	"engineer3": [.426,.145,.240,.286,.677,-.098,.510,.810,1.10],
	"infantry1": [.479,.074,.240,.112,.790,-.023,.278,.430,.858],
	"infantry2": [.456,.072,.227,.110,.754,-.024,.282,.431,.811],
	"infantry3": [.484,.111,.252,.189,.812,-.035,.365,.530,.88],
	"infantry4": [.437,.096,.213,.170,.749,-.045,.335,.484,.842],
}

var key: String
var spec: Array
var body: Skeleton3D
var joints := {}
var origins := PackedVector3Array()
var mechanic: bool
var machine: bool
var heavy: bool


func _initialize() -> void:
	# Pass e.g. -- engineer2 engineer3 to rebuild just the changed models.
	var requested := OS.get_cmdline_user_args()
	for id: String in PROFILES:
		if not requested.is_empty() and not requested.has(id):
			continue
		key = id
		spec = PROFILES[id]
		mechanic = id == "engineer2"
		machine = id == "engineer3"
		heavy = id == "infantry3" or id == "infantry4"
		if not bake():
			push_error("Could not build " + key)
			quit(1)
			return
	quit()


func bone(id: String, at: Vector3, parent: String = "") -> void:
	var index := body.get_bone_count()
	body.add_bone(id)
	joints[id] = index
	origins.append(at)
	if not parent.is_empty():
		body.set_bone_parent(index, joints[parent])
		at -= origins[joints[parent]]
	body.set_bone_rest(index, Transform3D(Basis.IDENTITY, at))


func make_skeleton() -> void:
	body = Skeleton3D.new()
	body.name = "Skeleton3D"
	joints.clear()
	origins.clear()
	bone("Root", Vector3(0, spec[0], 0))
	bone("Spine", Vector3(0, spec[0]+.064, 0), "Root")
	if not machine:
		bone("Head", Vector3(0, spec[8], 0), "Spine")
	for side: int in [-1,1]:
		var suffix := "R" if side < 0 else "L"
		bone("Hip"+suffix, Vector3(side*spec[1],spec[0],-.033), "Root")
		bone("Knee"+suffix, Vector3(side*spec[1],spec[2],-.012), "Hip"+suffix)
		bone("Foot"+suffix, Vector3(side*spec[1],.083,-.033), "Knee"+suffix)
		bone("Arm"+suffix, Vector3(side*spec[3],spec[4],spec[5]), "Spine")
		bone("Elbow"+suffix, Vector3(side*spec[6],spec[4],spec[5]), "Arm"+suffix)
		bone("Grip"+suffix, Vector3(side*spec[7],spec[4],spec[5] if machine else -.009), "Elbow"+suffix)
		if not machine:
			bone("Fingers"+suffix, Vector3(side*(spec[7]+.036),spec[4],-.01), "Grip"+suffix)
	if machine:
		bone("Ram", Vector3(-.931,.677,-.098), "GripR")
		bone("JawTop", Vector3(.756,.732,-.098), "GripL")
		bone("JawBottom", Vector3(.756,.633,-.098), "GripL")
	body.reset_bone_poses()


# Use continuous weights at seams, rigid attachments for the backpack and cockpit.
func weights(v: Vector3, bones: PackedInt32Array, values: PackedFloat32Array, at: int) -> void:
	var x := absf(v.x)
	var s := "R" if v.x < 0.0 else "L"
	var y := v.y
	var z := v.z
	var a := "Root"
	var b := "Spine"
	var f := smoothstep(spec[0],spec[0]+.135,y)
	var shoulder: float = spec[3]
	var elbow: float = spec[6]
	var wrist: float = spec[7]
	if machine and v.x < -.795:
		# Only the exposed polished rod telescopes. The striking plate
		# follows it as one piece and the barrel stays on the forearm.
		a = "GripR"
		b = "Ram"
		f = smoothstep(.797,.858,x)
	elif machine and v.x > .678:
		a = "ElbowL"
		b = "GripL"
		f = smoothstep(.678,.713,x)
		if x > .751:
			a = "GripL"
			b = "JawTop" if y > .684 else "JawBottom"
			f = smoothstep(.751,.795,x)
	elif x > shoulder-.047 and (absf(y-spec[4]) < .16 or (machine and x>.39)):
		if x > wrist+.018 and not machine:
			a = "Grip"+s
			b = "Fingers"+s
			f = smoothstep(wrist+.018,wrist+.066,x)
		elif x > wrist-.023 and not machine:
			a = "Elbow"+s
			b = "Grip"+s
			f = smoothstep(wrist-.023,wrist+.017,x)
		elif x > elbow-.045:
			a = "Arm"+s
			b = "Elbow"+s
			var width := .013 if machine else .042
			f = smoothstep(elbow-width,elbow+width,x)
		else:
			a = "Spine"
			b = "Arm"+s
			var separation := shoulder + (.018 if heavy or machine else .0)
			if heavy or machine:
				separation += .045*smoothstep(spec[4],spec[4]+.08,y)
			f = smoothstep(separation-.043,separation+.045,x)
			if not machine:
				f *= smoothstep(spec[4]-.14,spec[4]-.057,y) * (1.0-smoothstep(spec[4]+.099,spec[4]+.155,y))
			if machine:
				f *= smoothstep(.542,.60,y)
	elif not machine and y > spec[8]-.043 and x < .097:
		a = "Spine"
		b = "Head"
		f = smoothstep(spec[8]-.043,spec[8]+.025,y)
		if heavy:
			f *= smoothstep(-.128,-.074,z) * (1.0-smoothstep(.068,.095,x))
	elif y < spec[0]+.035:
		if y < .137:
			a = "Foot"+s
			b = "Knee"+s
			f = smoothstep(.061,.108,y)
		elif y < spec[2]+.048:
			a = "Knee"+s
			b = "Hip"+s
			f = smoothstep(spec[2]-.044,spec[2]+.045,y)
		else:
			a = "Root"
			b = "Hip"+s
			f = 1.0-smoothstep(spec[0]-.094,spec[0]+.035,y)
			# The leather apron and central tabard should not split down the middle.
			if not machine:
				f *= lerpf(smoothstep(.0,.062,x),1.0,1.0-smoothstep(.29,.375,y))
	bones[at] = joints[a]
	bones[at+1] = joints[b]
	values[at] = 1.0-f
	values[at+1] = f


func material_for(source: StandardMaterial3D, index: int) -> Material:
	if not source.albedo_texture:
		return source
	var image := source.albedo_texture.get_image()
	if not image.has_mipmaps():
		image.generate_mipmaps()
	var texture := PortableCompressedTexture2D.new()
	texture.keep_compressed_buffer = true
	var mode := PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS if mechanic else PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY
	texture.create_from_image(image,mode,false,.95)
	if index != 0:
		source.albedo_texture = texture
		return source
	var cloth := ShaderMaterial.new()
	cloth.shader = FABRIC
	cloth.set_shader_parameter("cloth", texture)
	return cloth


func bake() -> bool:
	var tier := key.right(1)
	var path := "Инженеры/T-Pose/Tripo/Godot/Models/Engineer-T" if key.begins_with("engineer") else "Воины/Tripo/Godot/Models/Infantry-T"
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	const Parts := preload("res://tools/artificer_parts.gd")
	var source := Parts.SOURCE if mechanic else SOURCE+path+tier+".glb"
	if doc.append_from_file(ProjectSettings.globalize_path(source),state) != OK:
		return false
	var src := doc.generate_scene(state)
	make_skeleton()
	var original: Mesh = Parts.assemble(src,joints) if mechanic else src.find_children("*","MeshInstance3D",true,false)[0].mesh
	var h := original.get_aabb().size.y
	var skin := body.create_skin_from_rest_transforms()
	var importer := ImporterMesh.new()
	for i in original.get_surface_count():
		var arrays := original.surface_get_arrays(i)
		var material := material_for(original.surface_get_material(i),i)
		if mechanic:
			importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, material)
			continue
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var bones := PackedInt32Array()
		var factors := PackedFloat32Array()
		bones.resize(4*points.size())
		factors.resize(4*points.size())
		for j in points.size():
			points[j] /= h
		for j in points.size():
			if i == 0:
				weights(points[j],bones,factors,j*4)
				if not machine:
					var extra := maxf(0,absf(points[j].x)-spec[7]-.016)
					points[j].x -= signf(points[j].x)*extra*.41
			else:
				bones[j*4] = joints.Spine
				factors[j*4] = 1.0
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = factors
		importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, material)
	src.free()
	var transforms: Array[Transform3D] = []
	for i in body.get_bone_count():
		transforms.append(Transform3D.IDENTITY)
	importer.generate_lods(60,25,transforms)
	var piece := MeshInstance3D.new()
	piece.name = "Model"
	piece.mesh = importer.get_mesh()
	piece.skin = skin
	piece.skeleton = NodePath("..")
	body.add_child(piece)
	piece.owner = body
	var scene := PackedScene.new()
	var err := scene.pack(body)
	if err == OK:
		err = ResourceSaver.save(scene,DEST+key+".scn",ResourceSaver.FLAG_COMPRESS)
	print(key, " / ", body.get_bone_count(), " bones / ", importer.get_surface_lod_count(0), " LODs / ", error_string(err))
	body.free()
	return err == OK

