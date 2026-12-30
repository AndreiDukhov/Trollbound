extends SceneTree

# Run after replacing supplied/human.scn. Weld the atlas seams only while
# finding parts; keep the imported UVs and skin weights for the actual mesh.
const HUMAN := preload("res://view/characters/supplied/human.scn")
const DEST := "res://view/characters/supplied/wardrobe.res"
var _parents := PackedInt32Array()


func _root(i: int) -> int:
	while _parents[i] != i:
		_parents[i] = _parents[_parents[i]]
		i = _parents[i]
	return i


func _initialize() -> void:
	var model := HUMAN.instantiate()
	var body: MeshInstance3D = model.find_children("*", "MeshInstance3D", true, false).front()
	var arrays := body.mesh.surface_get_arrays(0)
	var pos: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var unique := {}
	_parents.resize(pos.size())
	for i in pos.size():
		var vertex := Vector3i((pos[i]*100000.0).round())
		_parents[i] = unique.get_or_add(vertex, i)
	for i in range(0, indices.size(), 3):
		var first := _root(indices[i])
		_parents[_root(indices[i+1])] = first
		_parents[_root(indices[i+2])] = first
	var chunks := {}
	for i in pos.size():
		chunks.get_or_add(_root(i), []).append(i)
	var zones := PackedVector2Array()
	zones.resize(pos.size())
	var plates := []
	var hair := []
	var counts := {}
	for chunk: Array in chunks.values():
		var box := AABB(pos[chunk[0]], Vector3.ZERO)
		for index: int in chunk:
			box = box.expand(pos[index])
		var code := 0
		if box.end.z > .99 or (box.position.z > .91 and box.end.z < .94):
			code = 1 # head
			hair.append_array(chunk)
		elif box.position.z > .73 and box.end.z > .85 and box.size.x < .15:
			code = 2 # pauldrons
			plates.append_array(chunk)
		elif box.position.z > .62 and box.end.z < .74 and box.size.z > .08:
			code = 3 # exposed forearms
		elif box.position.z < .25 and box.end.z > .50:
			code = 4 # trousers
		if code:
			counts[code] = counts.get(code,0)+chunk.size()
			for index: int in chunk:
				zones[index] = Vector2(code,0)
	print("Regions ", counts)
	model.free()
	if plates.size() != 875 or hair.size() < 13000 or counts.get(3,0) != 321:
		push_error("Check the new worker mesh's clothing islands before rebuilding")
		quit(1)
		return
	var asset := Resource.new()
	asset.set_meta("regions",zones)
	asset.set_meta("head",PackedInt32Array(hair))
	for style in range(1,4):
		asset.set_meta("set%d"%style, _shoulders(arrays, plates, style))
	var err := ResourceSaver.save(asset, DEST, ResourceSaver.FLAG_COMPRESS)
	quit(0 if err == OK else 1)


func _shoulders(source: Array, vertices: Array, style: int) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	for slot in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_INDEX]:
		arrays[slot] = source[slot].slice(0,0)
	arrays[Mesh.ARRAY_TEX_UV2] = PackedVector2Array()
	var weights: PackedFloat32Array = source[Mesh.ARRAY_WEIGHTS]
	var bones: PackedInt32Array = source[Mesh.ARRAY_BONES]
	var indices: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	var remap_vertex := {}
	var index := 0
	for layer in range(1,style+1):
		for i: int in vertices:
			var p: Vector3 = source[Mesh.ARRAY_VERTEX][i]
			var side := signf(p.x-.016)
			# Tuck the upper lip of each overlapping plate inside the previous
			# one. Taper around the upper arm, rather than the top of the shell.
			var center := Vector3(.016 + side*.134,.062,.746)
			var axis := Vector3(side*.86, .0, -.51)
			var lengthwise := axis.dot(p - center)
			var radius := p - center - lengthwise*axis
			var inset := .32*(1.-smoothstep(.0,.046,lengthwise))
			p = center + axis*(lengthwise+.03*layer) + radius*(1.-layer*.071-inset)
			arrays[Mesh.ARRAY_TEX_UV].append(source[Mesh.ARRAY_TEX_UV][i])
			arrays[Mesh.ARRAY_TEX_UV2].append(Vector2(2, layer))
			arrays[Mesh.ARRAY_NORMAL].append(source[Mesh.ARRAY_NORMAL][i])
			arrays[Mesh.ARRAY_BONES].append_array(bones.slice(8*i, 8*i+8))
			arrays[Mesh.ARRAY_WEIGHTS].append_array(weights.slice(8*i, 8*i+8))
			arrays[Mesh.ARRAY_VERTEX].append(p)
			remap_vertex[i] = index
			index += 1
		for i: int in indices:
			if remap_vertex.has(i):
				arrays[Mesh.ARRAY_INDEX].append(remap_vertex[i])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	return mesh
