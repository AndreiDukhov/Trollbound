extends RefCounted

const Details := preload("res://view/scene_details.gd")
# Imported scenes share their meshes. Include every tier with its own textures,
# and representative early/late variants for the procedurally built structures.
const LEVELS := {
	"camp": [0, 1, 2, 3, 4], "research": [1, 2, 3], "barracks": [1, 2, 3, 4],
	"mine": [1, 2, 3, 4, 5, 6], "mill": [1], "crystal": [1, 2, 3, 4, 5, 6],
	"tower": [1, 2, 3, 4, 5, 6], "cannon": [1, 2, 3, 4, 5, 6],
	"arcane": [1, 2, 3, 4, 5, 6], "poison": [1, 2, 3, 4, 5, 6],
	"frost": [1, 2, 3, 4, 5, 6], "fire": [1, 2, 3, 4, 5, 6],
	"shop": [2, 3, 4, 5], "hunter_camp": [2, 3, 4, 5, 6],
	"repair": [1, 2, 3], "watch": [1, 2, 3, 4, 5, 6], "elf_shop": [1, 2, 3, 4, 5, 6],
	"gate": [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15], "wall": [1, 6],
}
static var _ready_for_play := false


static func prepare(parent: Node3D, definitions: Dictionary, sun: DirectionalLight3D) -> void:
	if _ready_for_play or DisplayServer.get_name() == "headless":
		return
	# Loading a PackedScene alone does not compile its first draw or shadow pass.
	# Render once in an isolated world, then release all preview nodes together.
	var preview := SubViewport.new()
	preview.name = "BuildingWarmup"
	preview.size = Vector2i(320, 320)
	preview.world_3d = World3D.new()
	preview.msaa_3d = parent.get_viewport().msaa_3d
	preview.render_target_update_mode = SubViewport.UPDATE_ONCE
	parent.add_child(preview)
	preview.world_3d.environment = parent.get_world_3d().environment
	preview.add_child(sun.duplicate())
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 55.0
	preview.add_child(camera)
	camera.position = Vector3(0, 36, 20)
	camera.look_at(Vector3.ZERO)
	camera.current = true
	var index := 0
	for kind: String in LEVELS:
		var definition: Dictionary = definitions[kind]
		for level: int in LEVELS[kind]:
			var body := StaticBody3D.new()
			body.collision_layer = 0
			body.collision_mask = 0
			body.position = Vector3((index % 10 - 4.5) * 4.5, 0, (floori(index / 10.0) - 4.5) * 5.0)
			preview.add_child(body)
			var width := float(definition["size"])
			if kind == "gate":
				Details.make_gate(body, Vector3(width, 1.7, definition["depth"]), Color.WHITE, level)
			else:
				Details.make_building(body, kind, Vector3(width, 1.55, width), Color.WHITE, level)
				if body.has_meta("element_tower"):
					body.get_meta("element_tower").sample(null, 0.0, 0.0)
			index += 1
	await RenderingServer.frame_post_draw
	_ready_for_play = true
	if is_instance_valid(preview):
		preview.queue_free()
