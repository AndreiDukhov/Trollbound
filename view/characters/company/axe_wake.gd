extends MeshInstance3D

# A brief afterglow follows the live edge of the powered axe. Keep the
# samples local to the skeleton so visibility and team fog apply to it.
const LIFE := .085
const LIMIT := 10
static var _light: StandardMaterial3D
var _strip := ImmediateMesh.new()
var _poses: Array[Transform3D] = []
var _times: Array[float] = []


func _init() -> void:
	name = "AxeWake"
	mesh = _strip
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()
	if _light == null:
		_light = StandardMaterial3D.new()
		_light.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_light.cull_mode = BaseMaterial3D.CULL_DISABLED
		_light.vertex_color_use_as_albedo = true
		_light.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_light.blend_mode = BaseMaterial3D.BLEND_MODE_ADD


func sample(seconds: float, blade: Transform3D, cutting: bool) -> void:
	if _times.is_empty() and not cutting:
		return
	while not _times.is_empty() and seconds-_times[0] > LIFE:
		_times.pop_front()
		_poses.pop_front()
	if cutting:
		if _times.is_empty() or seconds-_times[-1] > LIFE/LIMIT:
			_times.append(seconds)
			_poses.append(blade)
		else:
			_poses[-1] = blade
	_strip.clear_surfaces()
	visible = _poses.size() > 1
	if not visible:
		return
	_strip.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,_light)
	# Subdivide sparse samples by angle. A straight chord between poses
	# would cut across the axe head at low frame rates.
	for i in range(1,_poses.size()):
		var before := _poses[i-1]
		var after := _poses[i]
		var angle := before.basis.get_rotation_quaternion().angle_to(after.basis.get_rotation_quaternion())
		var steps := clampi(ceili(angle/.16),1,12)
		for j in range(0 if i == 1 else 1,steps+1):
			var t := float(j)/steps
			var pose := before.interpolate_with(after,t)
			var stamp := lerpf(_times[i-1],_times[i],t)
			var fade := (1.0-(seconds-stamp)/LIFE)*smoothstep(0,.035,stamp-_times[0])
			_strip.surface_set_color(Color(.04,.48,1.0,0))
			_strip.surface_add_vertex(pose*Vector3(0,.48-.146*fade,.185))
			_strip.surface_set_color(Color(.12,.78,1.0,.43*fade*fade))
			_strip.surface_add_vertex(pose*Vector3(0,.498,.20))
	_strip.surface_end()

