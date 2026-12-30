extends SkeletonModifier3D

# The supplied clips were authored with an empty fist. Tilt the wrist only
# when its equipped blade would cross the ground in skeleton space. As a pose
# modifier this runs after blending and never feeds back into the next sample.
var wrist: int
var samples := PackedVector3Array()


func fit(weapon: MeshInstance3D) -> void:
	active = weapon.mesh != null and weapon.mesh.has_meta("contact_hull")
	if active:
		var hull: PackedVector3Array = weapon.mesh.get_meta("contact_hull")
		samples = weapon.transform * hull


func _process_modification_with_delta(_delta: float) -> void:
	if samples.is_empty():
		return
	var sk := get_skeleton()
	var hand := sk.get_bone_global_pose(wrist)
	# In the fall clip even the bare wrist sinks beneath the floor. Rest the
	# gauntlet on the ground by pivoting at the elbow, keeping limb length.
	if hand.origin.y < .13:
		var elbow := sk.get_bone_parent(wrist)
		var arm := sk.get_bone_global_pose(elbow)
		var lower := hand.origin - arm.origin
		var axis := lower.cross(Vector3.UP)
		if axis.length_squared() > .000001:
			var target := clampf((.13 - arm.origin.y) / lower.length(), -1.0, 1.0)
			var angle := asin(target) - asin(lower.normalized().y)
			arm.basis = Basis(axis.normalized(), angle) * arm.basis
			sk.set_bone_global_pose(elbow, arm)
			hand = sk.get_bone_global_pose(wrist)
	var height := maxf(.01, hand.origin.y - .008)
	var rotation := sk.get_bone_pose_rotation(wrist)
	var up := hand.basis.transposed().y.normalized()
	# The lowest point may move from the heel of an axe to its edge as it tilts.
	var remaining := 1.3
	for step in 3:
		var drop := height
		var tip := Vector3.ZERO
		for point in samples:
			var depth := -point.dot(up)
			if depth > drop:
				drop = depth
				tip = point
		if drop - height < .0001:
			break
		var axis := tip.cross(up)
		if axis.length_squared() < .000001:
			axis = up.cross(Vector3.RIGHT if absf(up.x) < .9 else Vector3.FORWARD)
		var length := tip.length()
		var angle := minf(remaining, acos(height / length) - acos(minf(1.0, drop / length)))
		var lift := Quaternion(axis.normalized(), angle)
		rotation = rotation * lift
		up = lift.inverse() * up
		remaining -= angle
		if remaining <= .0001:
			break
	if remaining < 1.3:
		sk.set_bone_pose_rotation(wrist, rotation.normalized())
