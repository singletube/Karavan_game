extends Node
class_name ZombieRagdoll

## Физический рэгдолл киборга-зомби на базе PhysicalBoneSimulator3D (Godot 4.7).
## Поддерживает отстрел конечностей/головы, направленный импульс от выстрела,
## пул до 8 одновременных активных рэгдоллов и автозаморозку после падения.

const MAX_ACTIVE_RAGDOLLS: int = 8
static var _active_ragdolls: Array[ZombieRagdoll] = []

var _skeleton: Skeleton3D = null
var _sim: PhysicalBoneSimulator3D = null
var _hips_pb: PhysicalBone3D = null
var _dismembered: Dictionary = {}
var _collapsed_bones: Array[int] = []
var _sim_timer: float = 0.0
var _frozen: bool = false
var _pending_impulse_frames: int = 0
var _pending_target_pb: PhysicalBone3D = null
var _pending_hips_pb: PhysicalBone3D = null
var _pending_spine_pb: PhysicalBone3D = null
var _pending_vel: Vector3 = Vector3.ZERO
var _pending_spin: Vector3 = Vector3.ZERO
var _sync_entries: Array = [] # [{idx, pb, bo_inv}]


static func _prune_pool() -> void:
	var i := _active_ragdolls.size() - 1
	while i >= 0:
		var r := _active_ragdolls[i]
		if not is_instance_valid(r) or r._frozen:
			_active_ragdolls.remove_at(i)
		i -= 1
	while _active_ragdolls.size() >= MAX_ACTIVE_RAGDOLLS:
		var oldest := _active_ragdolls[0]
		_active_ragdolls.remove_at(0)
		if is_instance_valid(oldest):
			oldest.freeze_ragdoll()


static func activate(
	model_root: Node3D,
	skeleton: Skeleton3D,
	anim_player: AnimationPlayer,
	dismembered_limbs: Dictionary,
	hit_zone: String,
	hit_dir: Vector3,
	hit_damage: int,
	body_scale: float = 1.0,
	weapon_name: String = ""
) -> ZombieRagdoll:
	if not skeleton or not is_instance_valid(skeleton) or not skeleton.is_inside_tree():
		return null

	_prune_pool()

	# Останавливаем AnimationPlayer с сохранением текущей позы скелета
	if anim_player and is_instance_valid(anim_player):
		anim_player.stop(true)

	var sim := PhysicalBoneSimulator3D.new()
	sim.name = "RagdollSimulator"
	skeleton.add_child(sim)

	var ctrl := ZombieRagdoll.new()
	ctrl.name = "ZombieRagdollCtrl"
	ctrl._skeleton = skeleton
	ctrl._sim = sim
	ctrl._dismembered = dismembered_limbs.duplicate()

	# Определяем, какие кости нужно схлопнуть после расчленения
	var skip_bones: Dictionary = {}
	if dismembered_limbs.get("head", false):
		skip_bones["Head"] = true
		skip_bones["Jaw"] = true
	if dismembered_limbs.get("arm_l", false):
		skip_bones["UpperArm.L"] = true
		skip_bones["Forearm.L"] = true
		skip_bones["Hand.L"] = true
	if dismembered_limbs.get("arm_r", false):
		skip_bones["UpperArm.R"] = true
		skip_bones["Forearm.R"] = true
		skip_bones["Hand.R"] = true
	if dismembered_limbs.get("leg_l", false):
		skip_bones["Thigh.L"] = true
		skip_bones["Shin.L"] = true
		skip_bones["Foot.L"] = true
	if dismembered_limbs.get("leg_r", false):
		skip_bones["Thigh.R"] = true
		skip_bones["Shin.R"] = true
		skip_bones["Foot.R"] = true

	for bname in skip_bones.keys():
		var bi := skeleton.find_bone(bname)
		if bi != -1:
			ctrl._collapsed_bones.append(bi)

	# Описание физических сегментов: [bone_name, child_hint, radius, fallback_len, mass, swing_deg, twist_deg, is_root]
	var specs: Array = [
		["Hips", "Spine", 0.16, 0.22, 6.5, 0.0, 0.0, true],
		["Spine", "Chest", 0.15, 0.22, 5.0, 34.0, 22.0, false],
		["Chest", "Neck", 0.17, 0.26, 7.0, 36.0, 24.0, false],
		["Head", "", 0.12, 0.22, 2.2, 42.0, 32.0, false],
		["UpperArm.L", "Forearm.L", 0.075, 0.28, 1.6, 72.0, 44.0, false],
		["Forearm.L", "Hand.L", 0.065, 0.26, 1.1, 60.0, 18.0, false],
		["UpperArm.R", "Forearm.R", 0.075, 0.28, 1.6, 72.0, 44.0, false],
		["Forearm.R", "Hand.R", 0.065, 0.26, 1.1, 60.0, 18.0, false],
		["Thigh.L", "Shin.L", 0.095, 0.40, 3.8, 58.0, 28.0, false],
		["Shin.L", "Foot.L", 0.08, 0.38, 2.4, 66.0, 14.0, false],
		["Thigh.R", "Shin.R", 0.095, 0.40, 3.8, 58.0, 28.0, false],
		["Shin.R", "Foot.R", 0.08, 0.38, 2.4, 66.0, 14.0, false],
	]

	var pb_map: Dictionary = {}
	for sp in specs:
		var bname: String = sp[0]
		if skip_bones.has(bname):
			continue
		var b_idx := skeleton.find_bone(bname)
		if b_idx == -1:
			continue

		var pb := PhysicalBone3D.new()
		pb.name = "PB_" + bname.replace(".", "_")
		pb.bone_name = bname
		pb.collision_layer = 0
		pb.collision_mask = 1 # Сталкивается только с землёй/стенами/препятствиями
		pb.mass = float(sp[4])
		pb.friction = 0.78
		pb.bounce = 0.06
		pb.linear_damp = 0.22
		pb.angular_damp = 0.55
		pb.gravity_scale = 1.35
		pb.can_sleep = true

		# Вычисляем длину и направление сегмента по rest-позе скелета
		var rest_self := skeleton.get_bone_global_rest(b_idx)
		var seg_vec := Vector3(0.0, float(sp[3]), 0.0)
		var child_hint: String = sp[1]
		if child_hint != "":
			var c_idx := skeleton.find_bone(child_hint)
			if c_idx != -1:
				var rest_child := skeleton.get_bone_global_rest(c_idx)
				var raw_vec := rest_self.basis.inverse() * (rest_child.origin - rest_self.origin)
				if raw_vec.length() > 0.05:
					seg_vec = raw_vec

		var seg_len := clampf(seg_vec.length(), 0.16, 0.50)
		var radius := float(sp[2])
		if seg_len < radius * 2.05:
			seg_len = radius * 2.1

		var bo := Transform3D.IDENTITY
		bo.origin = seg_vec * 0.5
		if seg_vec.length_squared() > 0.0001:
			var y_ax := seg_vec.normalized()
			var ref := Vector3.FORWARD if absf(y_ax.dot(Vector3.UP)) > 0.9 else Vector3.UP
			var x_ax := ref.cross(y_ax).normalized()
			var z_ax := x_ax.cross(y_ax).normalized()
			bo.basis = Basis(x_ax, y_ax, z_ax)
		pb.body_offset = bo

		var col := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = radius
		cap.height = seg_len
		col.shape = cap
		pb.add_child(col)

		if bool(sp[7]):
			pb.joint_type = PhysicalBone3D.JOINT_TYPE_NONE
			ctrl._hips_pb = pb
		else:
			pb.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
			pb.joint_offset = Transform3D.IDENTITY
			pb.set("joint_constraints/swing_span", deg_to_rad(float(sp[5])))
			pb.set("joint_constraints/twist_span", deg_to_rad(float(sp[6])))
			pb.set("joint_constraints/bias", 0.3)
			pb.set("joint_constraints/softness", 0.8)

		sim.add_child(pb)
		pb_map[bname] = pb
		ctrl._sync_entries.append({
			"idx": b_idx,
			"pb": pb,
			"bo_inv": bo.affine_inverse(),
		})

	model_root.add_child(ctrl)
	sim.active = true
	sim.physical_bones_start_simulation()
	sim.active = true

	# Вычисляем импульс от типа оружия и массы тела
	var dir_n := hit_dir.normalized() if hit_dir.length_squared() > 0.01 else Vector3(0.0, 0.15, 1.0).normalized()
	dir_n.y = maxf(dir_n.y, 0.08)
	dir_n = dir_n.normalized()

	var vel_boost: float = clampf(float(hit_damage) * 0.16, 4.5, 16.0)
	var up_boost: float = clampf(vel_boost * 0.30, 1.4, 5.5)
	var spin_mag: float = clampf(vel_boost * 0.55, 2.5, 8.5)
	match weapon_name:
		"RocketLauncher", "Explosion", "Exploder":
			vel_boost = 17.5
			up_boost = 7.0
			spin_mag = 10.0
		"Shotgun":
			vel_boost = 13.5
			up_boost = 4.2
			spin_mag = 7.0
		"SniperRifle":
			vel_boost = 11.5
			up_boost = 3.2
			spin_mag = 5.5
		"Pistol":
			vel_boost = 7.8
			up_boost = 2.4
			spin_mag = 4.0
		"AssaultRifle":
			vel_boost = 5.6
			up_boost = 1.8
			spin_mag = 3.0
		"Chainsaw":
			vel_boost = 3.5
			up_boost = 1.0
			spin_mag = 2.5

	if body_scale > 1.2:
		vel_boost *= 0.78
		up_boost *= 0.78
		spin_mag *= 0.75

	var vel_vec := (dir_n * vel_boost) + Vector3(0.0, up_boost, 0.0)
	var side_ax := dir_n.cross(Vector3.UP)
	if side_ax.length_squared() < 0.01:
		side_ax = Vector3.RIGHT
	side_ax = side_ax.normalized()
	var spin_vec := side_ax * spin_mag + Vector3.UP * randf_range(-spin_mag * 0.45, spin_mag * 0.45)

	var target_bone := "Chest"
	match hit_zone:
		"head":
			target_bone = "Chest" if skip_bones.has("Head") else "Head"
		"arm_l":
			target_bone = "Chest" if skip_bones.has("UpperArm.L") else "UpperArm.L"
		"arm_r":
			target_bone = "Chest" if skip_bones.has("UpperArm.R") else "UpperArm.R"
		"leg_l":
			target_bone = "Hips" if skip_bones.has("Thigh.L") else "Thigh.L"
		"leg_r":
			target_bone = "Hips" if skip_bones.has("Thigh.R") else "Thigh.R"
		_:
			target_bone = "Chest"

	var target_pb: PhysicalBone3D = pb_map.get(target_bone, pb_map.get("Chest", ctrl._hips_pb)) as PhysicalBone3D
	var spine_pb: PhysicalBone3D = pb_map.get("Spine", pb_map.get("Chest", null)) as PhysicalBone3D
	ctrl._pending_impulse_frames = 1
	ctrl._pending_target_pb = target_pb
	ctrl._pending_hips_pb = ctrl._hips_pb
	ctrl._pending_spine_pb = spine_pb
	ctrl._pending_vel = vel_vec
	ctrl._pending_spin = spin_vec

	_active_ragdolls.append(ctrl)
	return ctrl


func _physics_process(delta: float) -> void:
	if _frozen:
		return
	if not is_instance_valid(_skeleton) or not is_instance_valid(_sim):
		_frozen = true
		return

	# Применяем импульс на первом физическом тике, когда Jolt уже зарегистрировал тела
	if _pending_impulse_frames > 0:
		_pending_impulse_frames -= 1
		if _pending_target_pb and is_instance_valid(_pending_target_pb):
			_pending_target_pb.apply_central_impulse(_pending_vel * _pending_target_pb.mass)
		if _pending_hips_pb and is_instance_valid(_pending_hips_pb) and _pending_hips_pb != _pending_target_pb:
			_pending_hips_pb.apply_central_impulse(_pending_vel * _pending_hips_pb.mass * 0.78)
		if _pending_spine_pb and is_instance_valid(_pending_spine_pb) and _pending_spine_pb != _pending_target_pb:
			_pending_spine_pb.apply_central_impulse(_pending_vel * _pending_spine_pb.mass * 0.65)
		_pending_target_pb = null
		_pending_hips_pb = null
		_pending_spine_pb = null

	# Синхронизируем позу Skeleton3D с физическими телами PhysicalBone3D
	var skel_inv := _skeleton.global_transform.affine_inverse()
	for entry in _sync_entries:
		var pb_node: PhysicalBone3D = entry["pb"]
		if pb_node and is_instance_valid(pb_node):
			var b_idx: int = entry["idx"]
			var local_xf := skel_inv * pb_node.global_transform * (entry["bo_inv"] as Transform3D)
			_skeleton.set_bone_global_pose(b_idx, local_xf)

	# Схлопываем отстреленные кости, чтобы они не вытягивались при симуляции
	for bi in _collapsed_bones:
		_skeleton.set_bone_pose_scale(bi, Vector3(0.001, 0.001, 0.001))

	_sim_timer += delta
	if _hips_pb and is_instance_valid(_hips_pb):
		var floor_y := DesertGenerator.get_height(_hips_pb.global_position.x, _hips_pb.global_position.z) + 0.08
		if _hips_pb.global_position.y < floor_y:
			_hips_pb.global_position.y = floor_y
			_hips_pb.linear_velocity.y = maxf(0.0, _hips_pb.linear_velocity.y)

	if _sim_timer >= 4.0:
		freeze_ragdoll()
	elif _sim_timer >= 1.6 and _hips_pb and is_instance_valid(_hips_pb):
		if _hips_pb.linear_velocity.length_squared() < 0.025:
			freeze_ragdoll()


func freeze_ragdoll() -> void:
	if _frozen:
		return
	_frozen = true

	# Запекаем финальную физическую позу костей в Skeleton3D, чтобы труп не подскочил обратно
	var baked_locals: Array[Transform3D] = []
	var b_count: int = _skeleton.get_bone_count() if (_skeleton and is_instance_valid(_skeleton)) else 0
	if b_count > 0:
		var globals: Array[Transform3D] = []
		globals.resize(b_count)
		baked_locals.resize(b_count)
		for i in range(b_count):
			globals[i] = _skeleton.get_bone_global_pose(i)
		for i in range(b_count):
			var p_idx: int = _skeleton.get_bone_parent(i)
			if p_idx >= 0 and p_idx < b_count:
				baked_locals[i] = globals[p_idx].affine_inverse() * globals[i]
			else:
				baked_locals[i] = globals[i]

	if _sim and is_instance_valid(_sim):
		_sim.physical_bones_stop_simulation()
		_sim.active = false

	if b_count > 0 and _skeleton and is_instance_valid(_skeleton):
		for i in range(b_count):
			var xf := baked_locals[i]
			_skeleton.set_bone_pose_position(i, xf.origin)
			_skeleton.set_bone_pose_rotation(i, xf.basis.get_rotation_quaternion())
			if i in _collapsed_bones:
				_skeleton.set_bone_pose_scale(i, Vector3(0.001, 0.001, 0.001))
			else:
				_skeleton.set_bone_pose_scale(i, xf.basis.get_scale())

	set_physics_process(false)


func _exit_tree() -> void:
	_frozen = true
	_active_ragdolls.erase(self)
