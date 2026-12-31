extends Node3D

var current_weapon : WeaponSlot
var point_of_collision : Vector3 = Vector3.ZERO
var rng : RandomNumberGenerator
var _dry_fire_timer: float = 0.0
var _jam_timer: float = 0.0

@onready var weapon_manager : Node3D = %WeaponManager

func _get_weapon_shot_key(w_name: String) -> String:
	match w_name:
		"Pistol":
			return "shot_revolver"
		"AssaultRifle":
			return "shot_ak"
		"Shotgun":
			return "shot_shotgun"
		"SniperRifle":
			return "shot_sniper"
		"RocketLauncher":
			return "shot_rpg"
		"Chainsaw":
			return "shot_chainsaw"
		"Crossbow":
			return "shot_crossbow"
		"Machete":
			return "shot_machete"
		_:
			return "shot_ak"

func _trigger_weapon_jam(is_broken: bool) -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - _jam_timer < 0.45:
		return
	_jam_timer = now
	var jam_snd := SfxBank.pick("weapon_dry_fire")
	if jam_snd == null:
		jam_snd = preload("res://assets/audio/reload_click.wav")
	weapon_manager.weapon_sound_management(jam_snd, randf_range(0.92, 1.08))
	if weapon_manager.hud and weapon_manager.hud.has_method("show_toast"):
		var msg := "⚠️ ОРУЖИЕ СЛОМАНО! [T] ПОЧИНИТЬ (1 ЗАПЧ.)" if is_broken else "⚠️ КЛИН! ОРУЖИЕ ИЗНОШЕНО — [T] ПОЧИНИТЬ"
		weapon_manager.hud.show_toast(msg, Color(1.0, 0.35, 0.25))

func _alert_dormant_enemies_by_noise(noise_pos: Vector3, radius: float) -> void:
	if not is_inside_tree():
		return
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Node3D and is_instance_valid(e) and e.get("is_dormant") == true:
			if (e as Node3D).global_position.distance_to(noise_pos) <= radius and e.has_method("wake_up"):
				e.wake_up(true)

func _trigger_dry_fire_out_of_ammo() -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	if now - _dry_fire_timer < 0.35:
		return
	_dry_fire_timer = now
	if weapon_manager.hud and weapon_manager.hud.has_method("show_out_of_ammo_meme"):
		weapon_manager.hud.show_out_of_ammo_meme()
	var dry_snd := SfxBank.pick("weapon_dry_fire")
	if dry_snd == null:
		dry_snd = preload("res://assets/audio/reload_click.wav")
	weapon_manager.weapon_sound_management(dry_snd, randf_range(0.95, 1.08))

func get_current_weapon(current_weapon_ref : WeaponSlot) -> void:
	#get current weapon resources
	current_weapon = current_weapon_ref
	
func shoot() -> void:
	if weapon_manager and weapon_manager.has_method("is_throwing_grenade") and weapon_manager.is_throwing_grenade():
		return
	if !current_weapon.resources.is_shooting and !current_weapon.resources.is_reloading:
		var res: WeaponResource = current_weapon.resources
		var is_melee: bool = (res.weapon_name == "Chainsaw" or res.weapon_name == "Machete")
		var is_quiet: bool = (res.weapon_name == "Crossbow" or res.weapon_name == "Machete")
		var gmm = get_node_or_null("/root/GodModeManager")
		var is_inf: bool = (gmm != null and gmm.infinite_ammo)
		if not is_inf and not is_melee:
			var mag: int = res.total_ammo_in_mag
			var res_ammo: int = weapon_manager.ammo_manager.ammo_dict.get(res.ammo_type, 0)
			if mag < res.nb_proj_shots_at_same_time and (res.all_ammo_in_mag or res_ammo <= 0):
				_trigger_dry_fire_out_of_ammo()
				return
		if not is_inf:
			if res.durability <= 0.0:
				_trigger_weapon_jam(true)
				return
			if not is_melee:
				if (res.durability < 20.0 and randf() < 0.22) or (res.durability < 42.0 and randf() < 0.05):
					_trigger_weapon_jam(false)
					return

	if !current_weapon.resources.is_shooting and (
	(current_weapon.resources.weapon_name == "Machete")
	or
	#magazine isn't empty, and has >= ammo than the number of projectiles required for a shot
	(current_weapon.resources.total_ammo_in_mag > 0 and current_weapon.resources.total_ammo_in_mag >= current_weapon.resources.nb_proj_shots_at_same_time)
	or 
	#has all ammos in the magazine, and number of ammo is positive
	(current_weapon.resources.all_ammo_in_mag and weapon_manager.ammo_manager.ammo_dict[current_weapon.resources.ammo_type] > 0 and \
	#has >= ammo than the number of projectiles required for a shot
	weapon_manager.ammo_manager.ammo_dict[current_weapon.resources.ammo_type] >= current_weapon.resources.nb_proj_shots_at_same_time)
	) and !current_weapon.resources.is_reloading:
		current_weapon.resources.is_shooting = true
		if current_weapon.resources.weapon_name == "Chainsaw":
			var m: Node = current_weapon.model.get_node_or_null("ChainsawModel")
			if m and m.has_method("set_sawing"):
				m.set_sawing(true)
		
		var gmm = get_node_or_null("/root/GodModeManager")
		var is_inf_ammo : bool = (gmm != null and gmm.infinite_ammo)

		#number of successive shots (for example if 3, the weapon will shot 3 times in a row)
		for i in range(current_weapon.resources.nb_proj_shots):
			#same conditions has before, are checked before every shot
			var can_fire_step: bool = is_inf_ammo or (current_weapon.resources.weapon_name == "Machete") or ((current_weapon.resources.total_ammo_in_mag > 0 and current_weapon.resources.total_ammo_in_mag >= current_weapon.resources.nb_proj_shots_at_same_time) or (current_weapon.resources.all_ammo_in_mag and weapon_manager.ammo_manager.ammo_dict[current_weapon.resources.ammo_type] > 0 and weapon_manager.ammo_manager.ammo_dict[current_weapon.resources.ammo_type] >= current_weapon.resources.nb_proj_shots_at_same_time))
			if can_fire_step:
				
				var wn_shot: String = current_weapon.resources.weapon_name
				var shot_snd: AudioStream = SfxBank.pick(_get_weapon_shot_key(wn_shot))
				if shot_snd == null:
					shot_snd = current_weapon.resources.shoot_sound
				var vol_db: float = 0.0
				match wn_shot:
					"Shotgun", "SniperRifle", "RocketLauncher":
						vol_db = 1.5
					"Crossbow", "Machete":
						vol_db = -2.0
					"Chainsaw":
						vol_db = -3.0
				var p_jit: float = randf_range(0.98, 1.02) if wn_shot == "Chainsaw" else randf_range(0.975, 1.025)
				if wn_shot == "Chainsaw" and weapon_manager.has_method("play_chainsaw_sound"):
					weapon_manager.play_chainsaw_sound(shot_snd, current_weapon.resources.shoot_sound_speed * p_jit, vol_db)
				else:
					weapon_manager.weapon_sound_management(shot_snd, current_weapon.resources.shoot_sound_speed * p_jit, vol_db)
				weapon_manager.anim_manager.play_animation("ShootAnim%s" % current_weapon.resources.weapon_name, current_weapon.resources.shoot_anim_speed, true)
				if weapon_manager.has_method("flash_muzzle_light") and current_weapon.resources.show_muzzle_flash:
					weapon_manager.flash_muzzle_light()
				if weapon_manager.has_method("spawn_ejected_shell"):
					weapon_manager.spawn_ejected_shell()
					
				#number projectiles shots at the same time (for example, 
				#a shotgun shell is constituted of ~ 20 pellets that are spread across the target, 
				#so 20 projectiles shots at the same time)
				for j in range(0, current_weapon.resources.nb_proj_shots_at_same_time):
					if not is_inf_ammo and current_weapon.resources.weapon_name != "Machete":
						if current_weapon.resources.all_ammo_in_mag: weapon_manager.ammo_manager.ammo_dict[current_weapon.resources.ammo_type] -= 1
						else: current_weapon.resources.total_ammo_in_mag -= 1
					
					#get the collision point
					point_of_collision = get_camera_fov()
					
					#call the fonction corresponding to the selected type
					if current_weapon.resources.type == current_weapon.resources.TYPES.HITSCAN: hitscan_shot(point_of_collision)
					elif current_weapon.resources.type == current_weapon.resources.TYPES.PROJECTILE: projectile_shot(point_of_collision)

				if not is_inf_ammo and current_weapon.resources.has_method("get_wear_per_shot"):
					var wear: float = current_weapon.resources.get_wear_per_shot()
					if current_weapon.resources.weapon_name == "Machete":
						wear = 0.15
					elif current_weapon.resources.weapon_name == "Crossbow":
						wear = 0.35
					current_weapon.resources.durability = maxf(0.0, current_weapon.resources.durability - wear)

				var wn: String = current_weapon.resources.weapon_name
				var noise_r: float = 28.0
				var threat_gain: float = 1.4
				match wn:
					"Machete":
						noise_r = 2.5; threat_gain = 0.0
					"Crossbow":
						noise_r = 4.5; threat_gain = 0.0
					"Chainsaw":
						noise_r = 18.0; threat_gain = 0.7
					"Pistol":
						noise_r = 26.0; threat_gain = 2.2
					"AssaultRifle":
						noise_r = 28.0; threat_gain = 1.2
					"Shotgun":
						noise_r = 36.0; threat_gain = 4.0
					"SniperRifle":
						noise_r = 45.0; threat_gain = 5.0
					"RocketLauncher":
						noise_r = 52.0; threat_gain = 8.5
				_alert_dormant_enemies_by_noise(weapon_manager.global_position, noise_r)
				if threat_gain > 0.0:
					var ws := get_tree().get_first_node_in_group("wave_spawner")
					if ws and ws.has_method("register_player_noise"):
						ws.register_player_noise(threat_gain)
					
				var player := weapon_manager.get_parent()
				if current_weapon.resources.show_muzzle_flash:
					if player.has_method("play_legacy_muzzle_flash"):
						player.play_legacy_muzzle_flash(current_weapon.muzzle_flash_spawner.global_transform)
					else:
						weapon_manager.display_muzzle_flash()
				
				if current_weapon.resources.weapon_name != "Machete":
					weapon_manager.camera_recoil_holder.set_recoil_values(current_weapon.resources.base_rot_speed, current_weapon.resources.target_rot_speed)
					weapon_manager.camera_recoil_holder.add_recoil(current_weapon.resources.recoil_val)

				var shake_amt: float = 0.08
				var bloom_amt: float = 10.0
				match current_weapon.resources.weapon_name:
					"RocketLauncher":
						shake_amt = 0.28; bloom_amt = 16.0
					"SniperRifle":
						shake_amt = 0.20; bloom_amt = 14.0
					"Shotgun":
						shake_amt = 0.18; bloom_amt = 18.0
					"AssaultRifle":
						shake_amt = 0.06; bloom_amt = 8.0
					"Chainsaw":
						shake_amt = 0.05; bloom_amt = 4.0
					"Crossbow":
						shake_amt = 0.025; bloom_amt = 3.0
					"Machete":
						shake_amt = 0.035; bloom_amt = 5.0
				if player and player.has_method("add_camera_shake"):
					player.add_camera_shake(shake_amt, 0.12)
				if weapon_manager.hud and weapon_manager.hud.has_method("add_crosshair_bloom"):
					weapon_manager.hud.add_crosshair_bloom(bloom_amt)
				_alert_enemies_by_gunshot(current_weapon.resources.weapon_name)
				
				await get_tree().create_timer(current_weapon.resources.time_between_shots).timeout
				
			else:
				print("Not enought ammunitions to shoot")
				
		if current_weapon.resources.weapon_name == "Chainsaw":
			var m: Node = current_weapon.model.get_node_or_null("ChainsawModel")
			if m and m.has_method("set_sawing"):
				m.set_sawing(false)
			if not Input.is_action_pressed(weapon_manager.shoot_action) and weapon_manager.has_method("stop_chainsaw_sound"):
				weapon_manager.stop_chainsaw_sound()
		current_weapon.resources.is_shooting = false

		if not is_inf_ammo and current_weapon.resources.weapon_name != "Chainsaw" and current_weapon.resources.weapon_name != "Machete":
			var end_mag: int = current_weapon.resources.total_ammo_in_mag
			var end_res: int = weapon_manager.ammo_manager.ammo_dict.get(current_weapon.resources.ammo_type, 0)
			if end_mag <= 0 and end_res <= 0:
				if weapon_manager.hud and weapon_manager.hud.has_method("show_out_of_ammo_meme"):
					weapon_manager.hud.show_out_of_ammo_meme()
		
func get_camera_fov() -> Vector3:  
	var camera : Camera3D = %Camera
	# Use the actual camera viewport, not the window size: viewport stretch and
	# embedded viewports otherwise offset the ray from the screen-center crosshair.
	var viewport_center: Vector2 = camera.get_viewport().get_visible_rect().size * 0.5
	var raycast_start : Vector3 = camera.project_ray_origin(viewport_center)
	var raycast_end : Vector3 = Vector3.ZERO
	var ray_length: float = current_weapon.resources.max_range if current_weapon.resources.type == current_weapon.resources.TYPES.HITSCAN else 280.0
	raycast_end = raycast_start + camera.project_ray_normal(viewport_center) * ray_length
	
	#Create intersection space to contain possible collisions 
	var new_intersection : PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(raycast_start, raycast_end)
	new_intersection.exclude = [weapon_manager.get_parent().get_rid()]
	var intersection : Dictionary = get_world_3d().direct_space_state.intersect_ray(new_intersection)
	
	#If the raycast has collide with something, return collision point transform properties
	if !intersection.is_empty():
		var collision_point : Vector3 = intersection.position
		return collision_point 
	#Else, return the end of the raycast (so nothing, because he hasn't collide with anything) 
	else:
		return raycast_end 
		
func hitscan_shot(point_of_collision_hitscan : Vector3) -> void:
	var camera: Camera3D = %Camera
	var origin: Vector3 = camera.project_ray_origin(camera.get_viewport().get_visible_rect().size * 0.5)
	var direction: Vector3 = (point_of_collision_hitscan - origin).normalized()
	if current_weapon.resources.weapon_name == "Shotgun":
		var spread_deg: float = 1.6 if weapon_manager.is_aiming else 3.8
		direction = (direction + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * deg_to_rad(spread_deg)).normalized()
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * current_weapon.resources.max_range)
	query.exclude = [weapon_manager.get_parent().get_rid()]
	query.collide_with_areas = true
	query.collide_with_bodies = true
	var hit := get_world_3d().direct_space_state.intersect_ray(query)

	var is_melee: bool = (current_weapon.resources.weapon_name == "Chainsaw" or current_weapon.resources.weapon_name == "Machete")
	var is_heavy: bool = (current_weapon.resources.weapon_name == "SniperRifle")
	var muzzle_pos: Vector3 = origin + direction * 0.7
	if current_weapon.attack_point and is_instance_valid(current_weapon.attack_point):
		muzzle_pos = current_weapon.attack_point.global_position

	if hit.is_empty():
		if not is_melee:
			SandEffects.spawn_bullet_tracer(muzzle_pos, origin + direction * minf(current_weapon.resources.max_range, 70.0), is_heavy)
		return

	if not is_melee:
		SandEffects.spawn_bullet_tracer(muzzle_pos, hit.position, is_heavy)

	var collider: Object = hit.get("collider")
	var target: Node = _find_damage_target(collider)
	if target != null:
		var damage_scale := 1.0
		if collider is Node and (collider as Node).is_in_group("EnemiesHead") and not target.is_in_group("enemy"):
			damage_scale = current_weapon.resources.headshot_damage_mult
		var distance_ratio := clampf(origin.distance_to(hit.position) / maxf(current_weapon.resources.max_range, 1.0), 0.0, 1.0)
		var damage_curve: Curve = current_weapon.resources.damage_dropoff
		var dropoff := damage_curve.sample(distance_ratio) if damage_curve else 1.0
		var cond_mult: float = current_weapon.resources.get_damage_multiplier() if current_weapon.resources.has_method("get_damage_multiplier") else 1.0
		var damage := maxf(1.0, current_weapon.resources.damage_per_proj * damage_scale * dropoff * cond_mult)
		if target.is_in_group("HitableObjects"):
			damage /= 6.0
		var was_headshot: bool = (collider is Node and (collider as Node).is_in_group("EnemiesHead"))
		var hit_enemy: bool = false
		if target.has_method("take_damage"):
			if target.is_in_group("Enemies") or target.is_in_group("enemy"):
				hit_enemy = true
				var dmg_res = target.call("take_damage", maxi(1, roundi(damage)), direction, hit.position, current_weapon.resources.weapon_name)
				if dmg_res is bool and dmg_res:
					was_headshot = true
				if current_weapon.resources.weapon_name == "Chainsaw" or current_weapon.resources.weapon_name == "Machete":
					_spawn_chainsaw_blood(hit.position)
					if weapon_manager.hud and weapon_manager.hud.has_method("add_screen_blood_splatter"):
						weapon_manager.hud.add_screen_blood_splatter(randi_range(2, 4))
				elif current_weapon.resources.weapon_name == "Crossbow" and randf() < 0.45:
					var b_type := WeaponResource.AMMO_TYPES.BOLTAMMO
					var cur_b: int = int(weapon_manager.ammo_manager.ammo_dict.get(b_type, 0))
					var max_b: int = int(weapon_manager.ammo_manager.max_nb_per_ammo_dict.get(b_type, 48))
					weapon_manager.ammo_manager.ammo_dict[b_type] = mini(max_b, cur_b + 1)
			elif target.is_in_group("explosive_barrel"):
				hit_enemy = true
				target.call("take_damage", maxi(1, roundi(damage)), direction, hit.position, current_weapon.resources.weapon_name)
			else:
				target.call("take_damage", maxi(1, roundi(damage)))
		elif target.has_method("hitscan_hit"):
			hit_enemy = true
			var hit_res = target.call("hitscan_hit", damage, direction, hit.position, current_weapon.resources.weapon_name)
			if hit_res is bool and hit_res:
				was_headshot = true
			if current_weapon.resources.weapon_name == "Chainsaw":
				_spawn_chainsaw_blood(hit.position)
				if weapon_manager.hud and weapon_manager.hud.has_method("add_screen_blood_splatter"):
					weapon_manager.hud.add_screen_blood_splatter(randi_range(2, 4))

		if hit_enemy:
			var wn_hit: String = current_weapon.resources.weapon_name
			if wn_hit == "Chainsaw" and weapon_manager.has_method("play_chainsaw_sound"):
				var cs_hit := SfxBank.pick("chainsaw_hit")
				if cs_hit:
					weapon_manager.play_chainsaw_sound(cs_hit, randf_range(0.96, 1.06), -2.0)
			var hit_kind: String = "flesh"
			if wn_hit == "Machete" or wn_hit == "Chainsaw":
				hit_kind = "blade_flesh"
			elif wn_hit == "Crossbow":
				hit_kind = "arrow"
			_play_impact_sound(hit.position, hit_kind)
			if was_headshot:
				if weapon_manager.hud and weapon_manager.hud.has_method("show_headshot_feedback"):
					weapon_manager.hud.show_headshot_feedback()
			else:
				if weapon_manager.hud and weapon_manager.hud.has_method("show_hit_feedback"):
					weapon_manager.hud.show_hit_feedback()
	elif collider is Node and (collider as Node).is_in_group("HitableObjects") and collider.has_method("hitscan_hit"):
		var distance_ratio := clampf(origin.distance_to(hit.position) / maxf(current_weapon.resources.max_range, 1.0), 0.0, 1.0)
		var damage_curve: Curve = current_weapon.resources.damage_dropoff
		var dropoff := damage_curve.sample(distance_ratio) if damage_curve else 1.0
		(collider as Node).call("hitscan_hit", current_weapon.resources.damage_per_proj * dropoff / 6.0, direction, hit.position)
	if not (collider is Node and ((collider as Node).is_in_group("Enemies") or (collider as Node).is_in_group("EnemiesHead"))):
		if not is_melee:
			weapon_manager.display_bullet_hole(hit.position, hit.normal)
		var is_metal := (collider is Node and ((collider as Node).is_in_group("HitableObjects") or (collider as Node).is_in_group("caravan") or (collider as Node).is_in_group("metal_surface") or (target != null and target.is_in_group("explosive_barrel"))))
		if not is_melee:
			SandEffects.spawn_bullet_impact(hit.position, hit.normal, is_metal)
			_play_impact_sound(hit.position, "metal" if is_metal else "world")
		elif is_metal:
			_play_impact_sound(hit.position, "metal")

var _impact_snd_cd: float = 0.0

func _play_impact_sound(pos: Vector3, surface_kind: String) -> void:
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var now: float = Time.get_ticks_msec() * 0.001
	if now < _impact_snd_cd:
		return
	_impact_snd_cd = now + 0.055
	match surface_kind:
		"blade_flesh":
			SfxBank.play_3d(get_tree(), "hit_blade_flesh", pos, -1.5, 0.90, 1.12, 30.0)
		"arrow":
			SfxBank.play_3d(get_tree(), "hit_arrow", pos, -2.0, 0.90, 1.12, 30.0)
		"metal":
			SfxBank.play_3d(get_tree(), "hit_metal", pos, -3.5, 0.88, 1.14, 34.0)
			if randf() < 0.35:
				SfxBank.play_3d(get_tree(), "hit_ricochet", pos, -6.0, 0.92, 1.14, 34.0)
		"world":
			SfxBank.play_3d(get_tree(), "hit_wood", pos, -7.5, 0.85, 1.15, 26.0)
			if randf() < 0.25:
				SfxBank.play_3d(get_tree(), "hit_ricochet", pos, -10.0, 0.92, 1.15, 28.0)
		_:
			SfxBank.play_3d(get_tree(), "hit_flesh", pos, -1.5, 0.88, 1.14, 32.0)

static var _chainsaw_blood_pmat: ParticleProcessMaterial = null
static var _chainsaw_blood_mesh: SphereMesh = null

func _spawn_chainsaw_blood(pos: Vector3) -> void:
	if _chainsaw_blood_pmat == null:
		_chainsaw_blood_pmat = ParticleProcessMaterial.new()
		_chainsaw_blood_pmat.direction = Vector3.UP
		_chainsaw_blood_pmat.spread = 180.0
		_chainsaw_blood_pmat.initial_velocity_min = 4.5
		_chainsaw_blood_pmat.initial_velocity_max = 9.0
		_chainsaw_blood_pmat.gravity = Vector3(0.0, -11.0, 0.0)
		_chainsaw_blood_pmat.scale_min = 2.0
		_chainsaw_blood_pmat.scale_max = 3.8
	if _chainsaw_blood_mesh == null:
		var droplet_material := StandardMaterial3D.new()
		droplet_material.albedo_color = Color(0.72, 0.012, 0.025, 1.0)
		droplet_material.roughness = 0.20
		_chainsaw_blood_mesh = SphereMesh.new()
		_chainsaw_blood_mesh.radius = 0.035
		_chainsaw_blood_mesh.height = 0.07
		_chainsaw_blood_mesh.material = droplet_material

	var p := GPUParticles3D.new()
	p.name = "ChainsawBloodSpray"
	p.emitting = false
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = 48
	p.lifetime = 0.65
	p.visibility_aabb = AABB(Vector3(-3.0, -3.0, -3.0), Vector3(6.0, 6.0, 6.0))
	p.process_material = _chainsaw_blood_pmat
	p.draw_pass_1 = _chainsaw_blood_mesh

	get_tree().get_root().add_child(p)
	p.global_position = pos
	p.restart()
	p.emitting = true

	# Кровавые брызги на песке от распила бензопилой
	SandEffects.add_blood_splatter(pos, Vector3.DOWN, 1.35)

	var timer := get_tree().create_timer(p.lifetime + 0.1)
	timer.timeout.connect(func(): if is_instance_valid(p): p.queue_free())

func _alert_enemies_by_gunshot(w_name: String) -> void:
	if not is_inside_tree():
		return
	var loudness: float = 34.0
	match w_name:
		"Machete", "Crossbow":
			loudness = 7.0
		"Pistol":
			loudness = 28.0
		"AssaultRifle", "Shotgun":
			loudness = 38.0
		"SniperRifle", "RocketLauncher":
			loudness = 52.0
		"Chainsaw":
			loudness = 24.0
	var origin: Vector3 = weapon_manager.global_position if weapon_manager else global_position
	for e in get_tree().get_nodes_in_group("enemy"):
		if e is Node3D and is_instance_valid(e) and not (e.get("is_dead") == true):
			if e.has_method("alert_to_sound") and (e as Node3D).global_position.distance_to(origin) <= loudness:
				e.alert_to_sound(origin, loudness)

func _find_damage_target(collider: Object) -> Node:
	var node := collider as Node
	while node != null:
		if node.is_in_group("Enemies") or node.is_in_group("enemy") or node.is_in_group("HitableObjects") or node.is_in_group("explosive_barrel"):
			return node
		if node.has_method("take_damage") or node.has_method("hitscan_hit"):
			return node
		node = node.get_parent()
	return null
			
func projectile_shot(point_of_collision_projectile : Vector3) -> void:
	var camera: Camera3D = %Camera
	var cam_origin: Vector3 = camera.project_ray_origin(camera.get_viewport().get_visible_rect().size * 0.5)
	var projectile_direction: Vector3 = (point_of_collision_projectile - cam_origin).normalized()
	var spawn_origin: Vector3 = cam_origin + projectile_direction * 1.25

	var proj_ins : Projectile = current_weapon.resources.proj_ref.instantiate()
	var shooter_node := weapon_manager.get_parent()
	proj_ins.shooter = shooter_node
	if shooter_node is PhysicsBody3D:
		proj_ins.add_collision_exception_with(shooter_node as PhysicsBody3D)

	proj_ins.direction = projectile_direction
	var cond_mult: float = current_weapon.resources.get_damage_multiplier() if current_weapon.resources.has_method("get_damage_multiplier") else 1.0
	proj_ins.damage = current_weapon.resources.damage_per_proj * cond_mult
	proj_ins.time_before_vanish = current_weapon.resources.proj_time_before_vanish
	proj_ins.gravity_scale = current_weapon.resources.proj_gravity_val
	proj_ins.is_explosive = current_weapon.resources.is_proj_explosive

	get_tree().get_root().add_child(proj_ins)
	proj_ins.global_position = spawn_origin
	proj_ins.look_at(spawn_origin + projectile_direction, Vector3.UP)

	var speed: float = maxf(46.0, current_weapon.resources.proj_move_speed)
	proj_ins.set_linear_velocity(projectile_direction * speed)
