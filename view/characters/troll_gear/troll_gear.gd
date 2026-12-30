extends RefCounted

# Preload the forged meshes once. Upgrades change references on existing sockets.
const WEAPONS := [null, preload("log.res"), preload("mace.res"), preload("bearded_axe.res"),
	preload("sword.res"), preload("war_axe.res"), preload("rune_axe.res"),
	preload("caldera.res"), preload("reaper.res"), preload("thunder.res")]
const CHEST := [null, preload("jerkin.res"), preload("hauberk.res"), preload("cuirass.res")]
const SHOULDERS := [null, preload("hide_pad.res"), preload("iron_pad.res"), preload("horn_pad.res")]
const VAMBRACE := preload("vambrace.res")
const SHIELD := preload("citadel.res")
const GREAVE := preload("winds.res")
const WeaponLift := preload("weapon_lift.gd")

var weapon_tier := 0
var armor_tier := 0
var weapon: MeshInstance3D
var glove: MeshInstance3D
var shield: MeshInstance3D
var chest: MeshInstance3D
var pads: Array[MeshInstance3D] = []
var bracers: Array[MeshInstance3D] = []
var greaves: Array[MeshInstance3D] = []
var glow := OmniLight3D.new()
var lift := WeaponLift.new()


func _mount(socket: Node3D, label: String) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = label
	socket.add_child(part)
	part.hide()
	return part


func _init(actor: Node3D) -> void:
	chest = _mount(actor.socket("Spine2"), "Breastplate")
	var sk: Skeleton3D = actor.skeleton
	var spine := sk.get_bone_global_rest(sk.find_bone("mixamorig_Spine2"))
	for side in ["Left", "Right"]:
		# Follow the clavicle rather than the swinging elbow so the horns stay upright.
		var bone: String = side + "Shoulder"
		var shoulder := sk.get_bone_global_rest(sk.find_bone("mixamorig_" + bone))
		var pad := _mount(actor.socket(bone), "Pauldron")
		var sign_x := 1.0 if side == "Left" else -1.0
		var slope := Basis(Vector3.FORWARD, .22 * sign_x)
		pad.transform = shoulder.affine_inverse() * spine * Transform3D(slope, Vector3(.211 * sign_x, .102, .008))
		pad.scale.x *= sign_x
		pads.append(pad)
		bracers.append(_mount(actor.socket(side + "ForeArm"), "Vambrace"))
		var shin := _mount(actor.socket(side + "Leg"), "Greave")
		shin.rotation.z = PI
		greaves.append(shin)
		var hand: Node3D = actor.socket(side + "Hand")
		if side == "Left":
			glove = _mount(hand, "StormClaws")
			shield = _mount(hand, "Citadel")
			shield.position = Vector3(-.017, .049, -.099)
			shield.basis = Basis(Vector3.UP, .27) * Basis(Vector3.RIGHT, PI)
		else:
			weapon = _mount(hand, "TrollWeapon")
			glow.light_color = Color("#38dfd0")
			glow.light_energy = .42
			glow.omni_range = .78
			glow.position.y = .674
			glow.hide()
			weapon.add_child(glow)
	lift.wrist = sk.find_bone("mixamorig_RightHand")
	lift.active = false
	sk.add_child(lift)


func _wear(part: MeshInstance3D, shape: Mesh) -> void:
	part.mesh = shape
	part.visible = shape != null


func equip(damage: float, armor: float, inventory: Array[String]) -> void:
	var tier := clampi(floori(damage / 25.0), 0, 6)
	# Relic priority is independent of bag order.
	if inventory.has("caldera_maul"):
		tier = 7
	elif inventory.has("crimson_reaper"):
		tier = 8
	elif inventory.has("thunder_grips"):
		tier = 9
	if tier != weapon_tier:
		weapon_tier = tier
		_wear(weapon, WEAPONS[tier])
		_wear(glove, WEAPONS[9] if tier == 9 else null)
		glow.visible = tier == 6
		if tier == 9:
			weapon.transform = Transform3D.IDENTITY
		else:
			# The shaft (+Y in the bake) crosses the palm. Blades lead with the cutting edge.
			var roll := 0.0
			if tier in [4, 8]:
				roll = PI * .5
			elif tier in [3, 5, 6]:
				roll = .9
			weapon.position = Vector3(.032, .075, .020)
			var grip := Basis(Vector3.UP, -.76) * Basis(Vector3.BACK, roll) * Basis(Vector3.RIGHT, -PI * .5)
			weapon.basis = grip.scaled(Vector3.ONE * .72)
		lift.fit(weapon)
	var defense := clampi(floori(armor / 25.0), 0, 3)
	if armor_tier != defense:
		armor_tier = defense
		_wear(chest, CHEST[defense])
		for i in 2:
			_wear(pads[i], null if defense == 1 and i == 1 else SHOULDERS[defense])
			_wear(bracers[i], VAMBRACE if defense == 3 else null)
	var has_shield := inventory.has("last_citadel")
	if shield.visible != has_shield:
		_wear(shield, SHIELD if has_shield else null)
	var has_winds := inventory.has("seven_winds")
	if greaves[0].visible != has_winds:
		for shin in greaves:
			_wear(shin, GREAVE if has_winds else null)
