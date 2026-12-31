extends RefCounted
class_name EnemySquadBrain

## Координатор стаи киборгов-зомби:
## - распределяет слоты окружения вокруг игрока и каравана (8 радиальных секторов)
## - координирует реакцию на гибель союзника (перекат стрелков, ярость ближних)
## - определяет, целится ли игрок прямо в конкретного зомби (Aim-Dodge)

static var _last_slot_refresh_msec: int = -1000
static var _slot_map: Dictionary = {} # enemy_instance_id -> int (0..7)

static func _refresh_slots_if_needed(tree: SceneTree) -> void:
	if tree == null:
		return
	var now: int = Time.get_ticks_msec()
	if now - _last_slot_refresh_msec < 250:
		return
	_last_slot_refresh_msec = now
	_slot_map.clear()

	# Группируем живых врагов по их текущей цели (player или caravan)
	var by_target: Dictionary = {} # target_id -> Array[Node3D]
	for e in tree.get_nodes_in_group("enemy"):
		if not (e is Node3D) or not is_instance_valid(e) or e.get("is_dead") == true:
			continue
		if e.get("is_dormant") == true:
			continue
		var tgt: Variant = e.get("player")
		if tgt is Node3D and is_instance_valid(tgt):
			var tid: int = (tgt as Node3D).get_instance_id()
			if not by_target.has(tid):
				by_target[tid] = []
			(by_target[tid] as Array).append(e as Node3D)

	for tid in by_target.keys():
		var group_arr: Array = by_target[tid]
		if group_arr.is_empty():
			continue
		var first_e: Node3D = group_arr[0] as Node3D
		var tgt_obj: Variant = first_e.get("player")
		if not (tgt_obj is Node3D) or not is_instance_valid(tgt_obj):
			continue
		var tgt_pos: Vector3 = (tgt_obj as Node3D).global_position
		var used: Array[bool] = [false, false, false, false, false, false, false, false]
		for e_node in group_arr:
			var en: Node3D = e_node as Node3D
			var rel: Vector3 = en.global_position - tgt_pos
			var ang: float = atan2(rel.z, rel.x)
			if ang < 0.0:
				ang += TAU
			var pref_slot: int = int(round(ang / (TAU / 8.0))) % 8
			var chosen: int = pref_slot
			for step in range(8):
				var idx_a: int = (pref_slot + step) % 8
				if not used[idx_a]:
					chosen = idx_a
					break
				var idx_b: int = (pref_slot - step + 8) % 8
				if not used[idx_b]:
					chosen = idx_b
					break
			used[chosen] = true
			_slot_map[en.get_instance_id()] = chosen

const CARAVAN_LOCAL_SLOTS: Array[Vector3] = [
	Vector3(-2.05, 0.0, 0.9),
	Vector3(-2.05, 0.0, -0.9),
	Vector3(-1.65, 0.0, -3.9),
	Vector3(2.05, 0.0, 0.9),
	Vector3(2.05, 0.0, -0.9),
	Vector3(1.65, 0.0, -3.9),
	Vector3(-0.85, 0.0, 2.55),
	Vector3(0.85, 0.0, 2.55),
]

static func get_assigned_slot_pos(enemy: Node3D, target: Node3D, desired_radius: float = 2.0) -> Vector3:
	if enemy == null or not is_instance_valid(enemy) or target == null or not is_instance_valid(target):
		return Vector3.ZERO
	if enemy.is_inside_tree():
		_refresh_slots_if_needed(enemy.get_tree())
	var eid: int = enemy.get_instance_id()
	var slot_idx: int = int(_slot_map.get(eid, eid % 8)) % 8
	if target.is_in_group("caravan"):
		var local_slot: Vector3 = CARAVAN_LOCAL_SLOTS[slot_idx]
		var world_slot: Vector3 = target.global_transform * local_slot
		world_slot.y = target.global_position.y
		return world_slot
	var angle: float = float(slot_idx) * (TAU / 8.0)
	return target.global_position + Vector3(cos(angle) * desired_radius, 0.0, sin(angle) * desired_radius)

static func notify_ally_died(tree: SceneTree, death_pos: Vector3, killer_pos: Vector3) -> void:
	if tree == null:
		return
	for e in tree.get_nodes_in_group("enemy"):
		if not (e is Node3D) or not is_instance_valid(e) or e.get("is_dead") == true:
			continue
		if e.get("is_dormant") == true:
			continue
		var d: float = (e as Node3D).global_position.distance_to(death_pos)
		var z_type: String = str(e.get("zombie_type"))
		if z_type in ["Rifleman", "Lasergunner", "Spitter"] and d <= 14.0:
			if e.has_method("react_to_ally_death"):
				e.react_to_ally_death(killer_pos)
		elif z_type in ["Runner", "Brute", "Walker"] and d <= 12.0:
			if e.has_method("apply_rally_buff"):
				e.apply_rally_buff(4.0)

static func is_player_aiming_at(tree: SceneTree, enemy_pos: Vector3, max_dist: float = 34.0) -> bool:
	if tree == null:
		return false
	for p in tree.get_nodes_in_group("player"):
		if not (p is Node3D) or not is_instance_valid(p) or p.get("is_dead") == true:
			continue
		var cam: Camera3D = p.get("cam") as Camera3D
		var origin: Vector3 = cam.global_position if (cam and is_instance_valid(cam)) else ((p as Node3D).global_position + Vector3(0.0, 1.5, 0.0))
		var fwd: Vector3 = -cam.global_transform.basis.z.normalized() if (cam and is_instance_valid(cam)) else -(p as Node3D).global_transform.basis.z.normalized()
		var to_e: Vector3 = (enemy_pos + Vector3(0.0, 1.25, 0.0)) - origin
		var dist: float = to_e.length()
		if dist > 2.5 and dist <= max_dist:
			if fwd.dot(to_e / dist) > 0.968:
				return true
	return false
