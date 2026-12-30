extends Control

const Details := preload("res://view/scene_details.gd")
const TEAM := Color("#75dd9d")
const BASE := Vector2(446, 436)
const POSES := ["Стойка", "Бег", "Ремонт"]

var rig: Node3D
var pose := 0
var _turntable := Node3D.new()
var _camera := Camera3D.new()
var _viewport := SubViewport.new()
var _clock := 0.0
var _dragging := false
var _turn := -.28
var _zoom := 0.0
var _target_zoom := 0.0
var _gradient := GradientTexture2D.new()


func _ready() -> void:
	custom_minimum_size = BASE
	mouse_default_cursor_shape = CURSOR_DRAG
	mouse_exited.connect(func(): _dragging = false)
	_gradient.fill = GradientTexture2D.FILL_RADIAL
	_gradient.fill_from = Vector2(.5,.4)
	_gradient.fill_to = Vector2(1.,.9)
	_gradient.gradient = Gradient.new()
	_gradient.gradient.colors = PackedColorArray([Color("#685240"), Color("#101116")])
	_viewport.own_world_3d = true
	_viewport.size = Vector2i(BASE*1.6)
	_viewport.transparent_bg = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	add_child(_viewport)
	var display := TextureRect.new()
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	display.texture = _viewport.get_texture()
	display.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(display)
	display.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_viewport.add_child(_turntable)
	_viewport.add_child(_camera)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.current = true
	_frame()
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.TRANSPARENT
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#d9e3ff")
	env.ambient_light_energy = .48
	world.environment = env
	_viewport.add_child(world)
	_light(Vector3(-37,31,0), Color("#ffebcf"), 1.18, true)
	_light(Vector3(-16,-65,0), Color("#bcceff"), .38)
	_light(Vector3(-20,152,0), Color("#ffd299"), 1.1)
	_dais(.483, -.061, .041, Color("#24222a"), .24)
	_dais(.47, -.039, .01, Color("#e0ad5d"), .52)
	_dais(.46, -.017, .034, Color("#454047"), .13)
	_dais(.423, .0005, .002, Color("#bf8a43"), .55)
	_dais(.412, .001, .002, Color("#27232a"), .04)
	var shade := GradientTexture2D.new()
	shade.gradient = Gradient.new()
	shade.gradient.colors = PackedColorArray([Color("#090607dc"),Color("#09060700")])
	shade.fill = GradientTexture2D.FILL_RADIAL
	shade.fill_from = Vector2(.5,.5)
	shade.fill_to = Vector2(1.,.5)
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = shade
	var shadow := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(.77,.52)
	shadow.mesh = plane
	shadow.position.y = .004
	shadow.material_override = mat
	shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_viewport.add_child(shadow)


func _light(angles: Vector3, color: Color, strength: float, shadows := false) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angles
	light.light_color = color
	light.light_energy = strength
	light.shadow_enabled = shadows
	light.directional_shadow_max_distance = 6.0
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_viewport.add_child(light)


func _dais(radius: float, y: float, height: float, tint: Color, metal: float) -> void:
	var surface := StandardMaterial3D.new()
	surface.albedo_color = tint
	surface.metallic = metal
	surface.roughness = .62
	var stand := CylinderMesh.new()
	stand.top_radius = radius
	stand.bottom_radius = radius + height*.17
	stand.height = height
	stand.radial_segments = 80
	var base := MeshInstance3D.new()
	base.mesh = stand
	base.position.y = y
	base.material_override = surface
	_viewport.add_child(base)


func _draw() -> void:
	draw_texture_rect(_gradient,Rect2(Vector2.ZERO,size),false)
	var center := size*.5
	var ink := Color("#d4ae6e55")
	var radius := minf(size.x,size.y)*.425
	for r in [radius-6.,radius+3.,radius+5.]:
		draw_arc(center,r,0,TAU,128,ink,.86,true)
	for j in 96:
		var ray := Vector2.RIGHT.rotated(TAU*j/96.)
		draw_line(center+ray*(radius-4.),center+ray*(radius+1. if j%4==0 else radius-1.),ink,1.,true)
	for i in 4:
		var d := Vector2.RIGHT.rotated(i*PI*.5)
		var a := d.orthogonal()
		var p := center+d*radius
		draw_colored_polygon(PackedVector2Array([p+d*13.,p+a*5.,p-d*13.,p-a*5.]),Color("#cba667"))
	draw_rect(Rect2(Vector2(.5,.5),size-Vector2.ONE), Color("#956e43"),false,1.)


func apply(look: Dictionary) -> void:
	if not rig:
		rig = Details.make_supplied_unit(_turntable, 1., TEAM, false, look)
		rig.rotation.y = 0.0
	else:
		rig.wardrobe.apply(look, TEAM)


func focus_page(page: int) -> void:
	_dragging = false
	_turn = PI-.26 if page == 1 else (-.11 if page == 2 else -.28)
	_target_zoom = 1.0 if page == 2 else 0.0


func set_pose(index: int) -> void:
	pose = index
	if pose != 0:
		_target_zoom = 0.0


func _frame() -> void:
	_camera.size = lerpf(1.235,.342,_zoom)
	var focus := Vector3(.012,lerpf(.453,.869,_zoom),0)
	_camera.position = focus + Vector3(0,lerpf(.38,.09,_zoom),3)
	if _camera.is_inside_tree():
		_camera.look_at(focus)


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not rig:
		return
	_clock += delta
	rig.stride(Vector2.DOWN if pose == 1 else Vector2.ZERO,
		Vector2.DOWN if pose == 2 else Vector2.ZERO,_clock,5.0)
	if pose == 0:
		# Use the forward-looking segment of the idle in the fitting room.
		rig.player.seek(.24 + .22*sin(_clock*1.83),true)
	_turntable.rotation.y = lerp_angle(_turntable.rotation.y, _turn, 1.0-exp(-delta*15.0))
	if not is_equal_approx(_zoom,_target_zoom):
		_zoom = lerpf(_zoom,_target_zoom,1.0-exp(-delta*12.0))
		_frame()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			_target_zoom = clampf(_target_zoom + (.16 if event.button_index==MOUSE_BUTTON_WHEEL_UP else -.16),0.,1.)
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_turn += event.relative.x * .012
		accept_event()
