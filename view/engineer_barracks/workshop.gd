extends MeshInstance3D

const HALLS := [
	preload("res://view/engineer_barracks/workshop_1.res"),
	preload("res://view/engineer_barracks/workshop_2.res"),
	preload("res://view/engineer_barracks/workshop_3.res"),
]
const ATLASES := [
	preload("res://view/engineer_barracks/workshop_1.jpg"),
	preload("res://view/engineer_barracks/workshop_2.jpg"),
	preload("res://view/engineer_barracks/workshop_3.jpg"),
]
const FINISH := preload("res://view/engineer_barracks/workshop.gdshader")
# T2 already spans the full plot across its crane. Give it more height and depth.
const SCALES := [Vector3.ONE * 0.86, Vector3(1.0, 1.22, 1.23), Vector3.ONE * 1.06]
# Horizontal axle positions in the original OBJ coordinates.
const PIVOTS := [Vector2(0.160, -0.243), Vector2(0.231, -0.056), Vector2(0.314, 0.000)]
static var _materials: Dictionary = {}


static func height(level: int, width: float) -> float:
	return HALLS[level - 1].get_aabb().size.y * SCALES[level - 1].y * width


func assemble(level: int, width: float) -> void:
	var index := level - 1
	mesh = HALLS[index]
	scale = SCALES[index] * width
	extra_cull_margin = 0.16
	if not _materials.has(level):
		var finish := ShaderMaterial.new()
		finish.shader = FINISH
		finish.set_shader_parameter("albedo_map", ATLASES[index])
		finish.set_shader_parameter("axle", PIVOTS[index])
		finish.set_shader_parameter("tier", level)
		_materials[level] = finish
	material_override = _materials[level]


func sample(seconds: float, job: Dictionary) -> void:
	var power := 0.0
	if not job.is_empty():
		var progress := 1.0 - float(job["remaining"]) / maxf(1.0, float(job["duration"]))
		power = smoothstep(0.0, 0.15, progress) * (1.0 - smoothstep(0.86, 1.0, progress))
	set_instance_shader_parameter("motion", Vector2(seconds, power))
