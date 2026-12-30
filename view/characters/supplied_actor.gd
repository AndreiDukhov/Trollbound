extends Node3D

const HUMAN := preload("res://view/characters/supplied/human.scn")
const TROLL := preload("res://view/characters/supplied/troll.scn")
const RUN_THRESHOLD := 6.4
const SPRINT_THRESHOLD := 6.1
const STRIKE_CONTACT := 0.94

const TrollGear := preload("res://view/characters/troll_gear/troll_gear.gd")
const Wardrobe := preload("res://view/characters/builder_wardrobe.gd")
var wardrobe: Wardrobe
var gear: TrollGear
var troll: bool
var player: AnimationPlayer
var skeleton: Skeleton3D
var last_time := -1.0
var last_roar := 0
var gait := &""
var _past_work_contact := false


func configure(hunter: bool) -> void:
	troll = hunter
	_bind_actor(TROLL if troll else HUMAN)
	if troll:
		gear = TrollGear.new(self)
	player.play(&"idle")
	player.advance(0.0)


func _bind_actor(scene: PackedScene) -> void:
	var actor: Node3D = scene.instantiate()
	add_child(actor)
	skeleton = actor.get_node("Skeleton3D")
	player = actor.get_node("AnimationPlayer")
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL


func socket(bone: String, offset: Vector3 = Vector3.ZERO, yaw: float = 0.0) -> Node3D:
	var attachment := BoneAttachment3D.new()
	skeleton.add_child(attachment)
	attachment.bone_name = "mixamorig_" + bone
	var mount := Node3D.new()
	attachment.add_child(mount)
	mount.position = offset
	mount.rotation.y = yaw
	return mount


func stride(motion: Vector2, work: Vector2, seconds: float, speed: float, strike_phase: float = -1.0,
		impact_phase: float = 0.35, roar_until: int = 0) -> void:
	var elapsed := clampf(seconds - last_time, 0.0, 0.1) if last_time >= 0.0 else 0.0
	last_time = seconds
	var moving := not motion.is_zero_approx()
	if wardrobe:
		wardrobe.motion(moving, elapsed)
	var direction := motion if moving else work
	if not direction.is_zero_approx():
		# The supplied skeletons face positive Z.
		var desired := atan2(direction.x, direction.y)
		rotation.y = desired if strike_phase >= 0.0 else lerp_angle(rotation.y, desired, 1.0 - exp(-elapsed * 14.0))
	var new_roar := roar_until > last_roar
	last_roar = maxi(roar_until, last_roar)
	if strike_phase >= 0.0:
		_strike(strike_phase, impact_phase)
		return
	if moving:
		if troll and speed >= (SPRINT_THRESHOLD if gait == &"sprint" else RUN_THRESHOLD):
			_run(&"sprint", elapsed, clampf(speed / 8.0, 0.78, 1.65))
		else:
			_run(&"slow_run" if troll else &"run", elapsed, clampf(speed / 5.0, 0.42, 1.47))
		return
	if not work.is_zero_approx():
		_play(&"strike", elapsed, 1.7)
		# Work repeats the supplied swing without leaving its recovery pose on screen.
		if player.current_animation_position >= 1.72:
			player.seek(0.16, true)
	elif new_roar and troll:
		_play(&"roar", elapsed, 1.38)
	elif gait == &"roar" and player.is_playing():
		player.advance(elapsed)
	else:
		_play(&"idle", elapsed, 1.0)


func work_contact(clip: StringName, seconds: float) -> bool:
	var past := gait == clip and player.current_animation_position >= seconds
	var struck := past and not _past_work_contact
	_past_work_contact = past
	return struck


func troll_foot_contact() -> int:
	if gait != &"slow_run" and gait != &"sprint":
		return -1
	# Foot plants measured in the two supplied clips, relative to the loop length.
	var phase := player.current_animation_position / player.current_animation_length
	if gait == &"slow_run":
		return posmod(floori((phase - 0.15) * 4.0), 4)
	return posmod(floori((phase - 0.31) * 2.0), 2)


func _run(clip: StringName, delta: float, rate: float) -> void:
	if gait != clip:
		var already_running := gait in [&"run", &"slow_run", &"sprint"]
		# Enter a planted step as soon as the simulation starts moving the body.
		var phase := player.current_animation_position / player.current_animation_length if already_running else 0.18
		player.play(clip, 0.06 if already_running else 0.0)
		player.advance(0.0)
		player.seek(phase * player.current_animation_length, true)
		gait = clip
	player.speed_scale = rate
	player.advance(delta)


func _play(clip: StringName, delta: float, rate: float) -> void:
	if gait != clip or not player.is_playing() or (clip == &"strike" and player.get_playing_speed() == 0.0):
		player.play(clip, 0.13)
		gait = clip
	player.speed_scale = rate
	player.advance(delta)


func _strike(phase: float, impact: float) -> void:
	if gait != &"strike" or player.get_playing_speed() != 0.0:
		player.speed_scale = 1.0
		player.play(&"strike", 0.0, 0.0)
		player.advance(0.0)
		gait = &"strike"
	var sample := remap(phase, 0.0, impact, 0.04, STRIKE_CONTACT) if phase < impact else remap(
		phase, impact, 1.0, STRIKE_CONTACT, player.current_animation_length)
	player.seek(sample, true)


func fall() -> void:
	if wardrobe:
		wardrobe.motion(false, 1.0)
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	player.speed_scale = 1.0
	player.play(&"die", 0.10)
	player.animation_finished.connect(_finish_death, CONNECT_ONE_SHOT)


func _finish_death(_clip: StringName) -> void:
	queue_free()
