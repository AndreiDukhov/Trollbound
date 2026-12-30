extends RefCounted

# Tripo Studio part ids for the second engineer. +X in this GLB is +Z in game.
# Keep the mechanisms rigid and never bind the apron, tools or goggles to an arm.
const SOURCE := "res://../Референсы/Инженеры/T-Pose/T2-Tripo/Engineer-T2-godot.glb"
const PAGE := 2432
const PAD := 6
const ROT := Basis(Vector3(0,0,1),Vector3.UP,Vector3(-1,0,0))
const GROUPS := {
	"Head":[1,17,50,54],
	"ArmR":[2], "ElbowR":[24,40], "GripR":[13],
	"ArmL":[12,14,22,27,44,45,46,53,56,59,67,69], "ElbowL":[28,68], "GripL":[9],
	"FootR":[31,36], "FootL":[15,55,60],
	"KneeR":[10,19,41], "KneeL":[11,20,38]
}


static func _copy_tile(page: Image, tile: Image, at: Vector2i) -> void:
	tile.convert(Image.FORMAT_RGBA8)
	var size := tile.get_size()
	page.blit_rect(tile,Rect2i(Vector2i.ZERO,size),at)
	# Dilate the edges into gutters so lower mip levels do not sample adjacent parts.
	for i in range(1,PAD+1):
		for axis in [Vector2i.RIGHT,Vector2i.DOWN]:
			var edge: Vector2i = (size-Vector2i.ONE)*axis
			page.blit_rect(tile,Rect2i(Vector2i.ZERO,size-edge),at-axis*i)
			page.blit_rect(tile,Rect2i(edge,size-edge),at+edge+axis*i)


static func assemble(src: Node, joints: Dictionary) -> Mesh:
	var parts := src.find_children("*","MeshInstance3D",true,false)
	assert(parts.size()==89)
	var page := Image.create_empty(PAGE,PAGE,false,Image.FORMAT_RGBA8)
	var groups := {}
	var tiles := {}
	for bone in GROUPS:
		for id in GROUPS[bone]:
			groups[id] = bone
	for part: MeshInstance3D in parts:
		tiles[part] = part.mesh.surface_get_material(0).albedo_texture.get_image()
	parts.sort_custom(func(a,b): return tiles[a].get_width()>tiles[b].get_width())
	var cursor := Vector2i(PAD,PAD)
	var row := 0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var offset := 0
	for part: MeshInstance3D in parts:
		var tile: Image = tiles[part]
		var span := tile.get_width()+2*PAD
		if cursor.x+span-PAD>PAGE:
			cursor.x = PAD
			cursor.y += row
			row = 0
		assert(cursor.y+span-PAD<=PAGE)
		_copy_tile(page,tile,cursor)
		row = maxi(row,span)
		var id := int(String(part.name).trim_prefix("tripo_part_"))
		var group: String = groups.get(id,"Spine")
		var arr := part.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		for k in points.size():
			var p := ROT*(part.transform*points[k])+Vector3.UP*.5
			var a := group
			var b := group
			var f := 0.0
			if id in [6,7]:
				a = "KneeR" if id == 6 else "KneeL"
				b = "HipR" if id == 6 else "HipL"
				f = smoothstep(.225,.285,p.y)
			elif id in [0,3,29]:
				a = "Root"
				b = "HipR" if p.x<0 else "HipL"
				f = (1.0-smoothstep(.376,.55,p.y))*smoothstep(.0,.082,absf(p.x))
			elif group.begins_with("Grip"):
				b = "Fingers"+group.right(1)
				f = smoothstep(.411,.456,absf(p.x))
			elif id == 2:
				# Keep the inside edge of the rolled sleeve attached at the vest.
				if absf(p.x) < .20:
					a = "Spine"
					b = "ArmR"
					f = smoothstep(.102,.183,absf(p.x))
				else:
					b = "ElbowR"
					f = smoothstep(.219,.269,absf(p.x))
			st.set_bones(PackedInt32Array([joints[a],joints[b],0,0]))
			st.set_weights(PackedFloat32Array([1.0-f,f,0,0]))
			st.set_uv((Vector2(cursor)+uv[k]*Vector2(tile.get_size()))/PAGE)
			st.set_normal(ROT*normals[k])
			st.add_vertex(p)
		for index in arr[Mesh.ARRAY_INDEX]:
			st.add_index(offset+index)
		offset += points.size()
		cursor.x += span
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(page)
	st.set_material(mat)
	return st.commit()
