class_name VfxLibrary
extends RefCounted

## Единая библиотека высокодетализированных GPU-частиц (песок, огонь, дым, кровь, искры, взрывы, обломки).
## Все текстуры, меши и общие материалы кэшируются статически — ноль аллокаций в _process.

static var _tex_dust: ImageTexture = null
static var _tex_sand_grain: ImageTexture = null
static var _tex_fire: ImageTexture = null
static var _tex_smoke: ImageTexture = null
static var _tex_blood_drop: ImageTexture = null
static var _tex_blood_mist: ImageTexture = null
static var _tex_spark_streak: ImageTexture = null

static var _mesh_dust_quad: QuadMesh = null
static var _mesh_sand_grain_quad: QuadMesh = null
static var _mesh_fire_quad: QuadMesh = null
static var _mesh_smoke_quad: QuadMesh = null
static var _mesh_blood_mist_quad: QuadMesh = null
static var _mesh_blood_ribbon: ArrayMesh = null
static var _mesh_spark_hot_ribbon: ArrayMesh = null
static var _mesh_spark_elec_ribbon: ArrayMesh = null
static var _mesh_spark_gold_ribbon: ArrayMesh = null
static var _mesh_debris_prism: PrismMesh = null

# =========================================================================
# 1. ПРОЦЕДУРНЫЕ 128x128 ТЕКСТУРЫ С КЭШИРОВАНИЕМ
# =========================================================================
static func _fbm_noise(u: float, v: float, seed_off: float) -> float:
	var n1: float = sin(u * 6.283 + seed_off) * cos(v * 6.283 - seed_off * 0.7)
	var n2: float = sin((u * 2.1 + v * 1.3) * 6.283 + seed_off * 1.9) * 0.5
	var n3: float = cos((u * 4.3 - v * 3.7) * 6.283 + seed_off * 3.1) * 0.25
	return clampf(0.5 + (n1 + n2 + n3) * 0.28, 0.0, 1.0)

static func get_dust_tex() -> ImageTexture:
	if _tex_dust != null:
		return _tex_dust
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var lobes: Array[Vector3] = [
		Vector3(0.50, 0.50, 0.34),
		Vector3(0.36, 0.44, 0.24),
		Vector3(0.64, 0.46, 0.23),
		Vector3(0.46, 0.62, 0.25),
		Vector3(0.56, 0.35, 0.20),
	]
	for y in range(sz):
		var v: float = (float(y) + 0.5) / float(sz)
		for x in range(sz):
			var u: float = (float(x) + 0.5) / float(sz)
			var d_sum: float = 0.0
			for lb in lobes:
				var dx: float = u - lb.x
				var dy: float = v - lb.y
				var dist: float = sqrt(dx * dx + dy * dy) / lb.z
				if dist < 1.0:
					var w: float = 1.0 - dist * dist
					d_sum += w * w * 0.58
			var turb: float = _fbm_noise(u, v, 1.7)
			var grit: float = _fbm_noise(u * 3.5, v * 3.5, 9.2)
			var edge_dist: float = Vector2(u - 0.5, v - 0.5).length() * 2.0
			var edge_fade: float = clampf(1.0 - pow(edge_dist, 2.2), 0.0, 1.0)
			var a: float = clampf((d_sum * (0.55 + turb * 0.65)) * edge_fade, 0.0, 1.0)
			var shade: float = clampf(0.82 + grit * 0.18 - edge_dist * 0.12, 0.60, 1.0)
			img.set_pixel(x, y, Color(shade, shade * 0.96, shade * 0.90, a))
	_tex_dust = ImageTexture.create_from_image(img)
	return _tex_dust

static func get_sand_grain_tex() -> ImageTexture:
	if _tex_sand_grain != null:
		return _tex_sand_grain
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 42071
	for i in range(65):
		var cx: float = rng.randf_range(0.16, 0.84) * float(sz)
		var cy: float = rng.randf_range(0.16, 0.84) * float(sz)
		var dist_c: float = Vector2(cx / float(sz) - 0.5, cy / float(sz) - 0.5).length()
		if dist_c > 0.42:
			continue
		var rad: float = rng.randf_range(1.4, 4.2)
		var alpha_p: float = rng.randf_range(0.45, 0.95) * clampf(1.0 - dist_c * 1.9, 0.1, 1.0)
		var bright: float = rng.randf_range(0.75, 1.0)
		var x0: int = maxi(0, int(floor(cx - rad - 1.0)))
		var x1: int = mini(sz - 1, int(ceil(cx + rad + 1.0)))
		var y0: int = maxi(0, int(floor(cy - rad - 1.0)))
		var y1: int = mini(sz - 1, int(ceil(cy + rad + 1.0)))
		for py in range(y0, y1 + 1):
			for px in range(x0, x1 + 1):
				var dd: float = Vector2(float(px) - cx, float(py) - cy).length() / rad
				if dd < 1.0:
					var pa: float = (1.0 - dd * dd) * alpha_p
					var cur: Color = img.get_pixel(px, py)
					if pa > cur.a:
						img.set_pixel(px, py, Color(bright, bright * 0.92, bright * 0.78, pa))
	_tex_sand_grain = ImageTexture.create_from_image(img)
	return _tex_sand_grain

static func get_fire_tex() -> ImageTexture:
	if _tex_fire != null:
		return _tex_fire
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		var v: float = (float(y) + 0.5) / float(sz) # 0 = верх (кончик пламени), 1 = низ (ядро)
		for x in range(sz):
			var u: float = (float(x) + 0.5) / float(sz)
			var dx: float = (u - 0.5) * 2.0
			var taper: float = lerpf(0.28, 0.92, pow(v, 0.65))
			var turb: float = _fbm_noise(u * 1.4, v * 1.8, 3.4)
			var swirl: float = sin(v * 10.0 + turb * 5.0) * 0.14 * (1.0 - v * 0.5)
			var dist_x: float = absf(dx + swirl) / maxf(taper, 0.12)
			var vert_mask: float = sin(clampf(v, 0.0, 1.0) * PI)
			vert_mask = pow(clampf(vert_mask * 1.15, 0.0, 1.0), 0.75)
			var flame: float = clampf((1.0 - dist_x * dist_x) * vert_mask * (0.65 + turb * 0.75), 0.0, 1.0)
			var core: float = clampf((flame - 0.45) * 1.8, 0.0, 1.0)
			var col := Color(1.0, lerpf(0.32, 0.96, core), lerpf(0.04, 0.85, core * core), clampf(flame * 1.25, 0.0, 1.0))
			img.set_pixel(x, y, col)
	_tex_fire = ImageTexture.create_from_image(img)
	return _tex_fire

static func get_smoke_tex() -> ImageTexture:
	if _tex_smoke != null:
		return _tex_smoke
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var lobes: Array[Vector3] = [
		Vector3(0.50, 0.50, 0.35),
		Vector3(0.34, 0.46, 0.25),
		Vector3(0.65, 0.44, 0.24),
		Vector3(0.45, 0.34, 0.22),
		Vector3(0.54, 0.65, 0.24),
	]
	for y in range(sz):
		var v: float = (float(y) + 0.5) / float(sz)
		for x in range(sz):
			var u: float = (float(x) + 0.5) / float(sz)
			var d_sum: float = 0.0
			for lb in lobes:
				var dx: float = u - lb.x
				var dy: float = v - lb.y
				var dist: float = sqrt(dx * dx + dy * dy) / lb.z
				if dist < 1.0:
					var w: float = 1.0 - dist * dist
					d_sum += w * w * 0.62
			var turb: float = _fbm_noise(u * 1.6, v * 1.6, 5.1)
			var edge_dist: float = Vector2(u - 0.5, v - 0.5).length() * 2.0
			var edge_fade: float = clampf(1.0 - pow(edge_dist, 2.0), 0.0, 1.0)
			var a: float = clampf(d_sum * (0.50 + turb * 0.72) * edge_fade, 0.0, 1.0)
			var val: float = clampf(0.70 + turb * 0.30 - v * 0.14, 0.45, 1.0)
			img.set_pixel(x, y, Color(val, val * 0.98, val * 0.96, a))
	_tex_smoke = ImageTexture.create_from_image(img)
	return _tex_smoke

static func get_blood_drop_tex() -> ImageTexture:
	if _tex_blood_drop != null:
		return _tex_blood_drop
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		var v: float = (float(y) + 0.5) / float(sz) # 0 = верх (головка капли по +Y), 1 = хвост
		for x in range(sz):
			var u: float = (float(x) + 0.5) / float(sz)
			var dx: float = absf(u - 0.5) * 2.0
			var width_profile: float = lerpf(0.32, 0.04, pow(v, 0.75))
			if v < 0.14:
				width_profile = lerpf(0.05, 0.32, v / 0.14)
			var turb: float = _fbm_noise(u * 2.5, v * 3.0, 7.8)
			var core: float = clampf(1.0 - (dx / maxf(width_profile, 0.02)), 0.0, 1.0)
			var tail_fade: float = clampf(1.0 - pow(v, 1.6), 0.0, 1.0)
			var a: float = clampf(pow(core, 1.4) * tail_fade * (0.78 + turb * 0.35), 0.0, 1.0)
			var cr: float = lerpf(0.55, 0.95, core * (1.0 - v * 0.4))
			img.set_pixel(x, y, Color(cr, cr * 0.06, cr * 0.06, a))
	_tex_blood_drop = ImageTexture.create_from_image(img)
	return _tex_blood_drop

static func get_blood_mist_tex() -> ImageTexture:
	if _tex_blood_mist != null:
		return _tex_blood_mist
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		var v: float = (float(y) + 0.5) / float(sz)
		for x in range(sz):
			var u: float = (float(x) + 0.5) / float(sz)
			var dist: float = Vector2(u - 0.5, v - 0.5).length() * 2.0
			var turb: float = _fbm_noise(u * 2.2, v * 2.2, 11.4)
			var mask: float = clampf((1.0 - dist) * (0.55 + turb * 0.85), 0.0, 1.0)
			var a: float = clampf(pow(mask, 1.25), 0.0, 1.0)
			img.set_pixel(x, y, Color(0.88, 0.08, 0.09, a))
	_tex_blood_mist = ImageTexture.create_from_image(img)
	return _tex_blood_mist

static func get_spark_streak_tex() -> ImageTexture:
	if _tex_spark_streak != null:
		return _tex_spark_streak
	var sz: int = 128
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for y in range(sz):
		var v: float = (float(y) + 0.5) / float(sz) # 0 = острая головка искры, 1 = длинный хвост
		for x in range(sz):
			var u: float = (float(x) + 0.5) / float(sz)
			var dx: float = absf(u - 0.5) * 2.0
			var width_p: float = lerpf(0.28, 0.025, pow(v, 0.55))
			if v < 0.10:
				width_p = lerpf(0.06, 0.28, v / 0.10)
			var radial: float = clampf(1.0 - dx / maxf(width_p, 0.015), 0.0, 1.0)
			var tail: float = clampf(1.0 - pow(v, 0.90), 0.0, 1.0)
			var intensity: float = pow(radial, 1.8) * tail
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(intensity * 1.4, 0.0, 1.0)))
	_tex_spark_streak = ImageTexture.create_from_image(img)
	return _tex_spark_streak

# =========================================================================
# 2. МЕШИ ЧАСТИЦ (CROSSED-QUAD 3D ТРАЕКТОРНЫЕ ЛЕНТЫ И BILLBOARD QUAD)
# =========================================================================
static func _build_crossed_ribbon_mesh(width: float, length: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = width * 0.5
	var hl: float = length * 0.5

	# Плоскость X-Y
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(Vector3(-hw, hl, 0.0))
	st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(Vector3(hw, hl, 0.0))
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(Vector3(hw, -hl, 0.0))
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(Vector3(-hw, hl, 0.0))
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(Vector3(hw, -hl, 0.0))
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(Vector3(-hw, -hl, 0.0))

	# Перпендикулярная плоскость Z-Y
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(Vector3(0.0, hl, -hw))
	st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(Vector3(0.0, hl, hw))
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(Vector3(0.0, -hl, hw))
	st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(Vector3(0.0, hl, -hw))
	st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(Vector3(0.0, -hl, hw))
	st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(Vector3(0.0, -hl, -hw))

	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	return mesh

static func _make_billboard_quad(tex: Texture2D, size_xy: Vector2, additive: bool = false) -> QuadMesh:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = tex
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var q := QuadMesh.new()
	q.size = size_xy
	q.material = mat
	return q

static func _get_dust_quad() -> QuadMesh:
	if _mesh_dust_quad == null:
		_mesh_dust_quad = _make_billboard_quad(get_dust_tex(), Vector2(0.85, 0.85), false)
	return _mesh_dust_quad

static func _get_sand_grain_quad() -> QuadMesh:
	if _mesh_sand_grain_quad == null:
		_mesh_sand_grain_quad = _make_billboard_quad(get_sand_grain_tex(), Vector2(0.45, 0.45), false)
	return _mesh_sand_grain_quad

static func _get_fire_quad() -> QuadMesh:
	if _mesh_fire_quad == null:
		_mesh_fire_quad = _make_billboard_quad(get_fire_tex(), Vector2(0.95, 1.15), true)
	return _mesh_fire_quad

static func _get_smoke_quad() -> QuadMesh:
	if _mesh_smoke_quad == null:
		_mesh_smoke_quad = _make_billboard_quad(get_smoke_tex(), Vector2(1.25, 1.25), false)
	return _mesh_smoke_quad

static func _get_blood_mist_quad() -> QuadMesh:
	if _mesh_blood_mist_quad == null:
		_mesh_blood_mist_quad = _make_billboard_quad(get_blood_mist_tex(), Vector2(0.70, 0.70), false)
	return _mesh_blood_mist_quad

static func get_blood_ribbon_mesh() -> ArrayMesh:
	if _mesh_blood_ribbon == null:
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.albedo_texture = get_blood_drop_tex()
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mesh_blood_ribbon = _build_crossed_ribbon_mesh(0.085, 0.34, mat)
	return _mesh_blood_ribbon

static func _get_spark_ribbon_mesh(mode: String) -> ArrayMesh:
	if mode == "electric":
		if _mesh_spark_elec_ribbon == null:
			var mat := StandardMaterial3D.new()
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.vertex_color_use_as_albedo = true
			mat.albedo_texture = get_spark_streak_tex()
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			_mesh_spark_elec_ribbon = _build_crossed_ribbon_mesh(0.055, 0.34, mat)
		return _mesh_spark_elec_ribbon
	elif mode == "gold":
		if _mesh_spark_gold_ribbon == null:
			var mat := StandardMaterial3D.new()
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.vertex_color_use_as_albedo = true
			mat.albedo_texture = get_spark_streak_tex()
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			_mesh_spark_gold_ribbon = _build_crossed_ribbon_mesh(0.045, 0.24, mat)
		return _mesh_spark_gold_ribbon
	else:
		if _mesh_spark_hot_ribbon == null:
			var mat := StandardMaterial3D.new()
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.vertex_color_use_as_albedo = true
			mat.albedo_texture = get_spark_streak_tex()
			mat.cull_mode = BaseMaterial3D.CULL_DISABLED
			_mesh_spark_hot_ribbon = _build_crossed_ribbon_mesh(0.055, 0.38, mat)
		return _mesh_spark_hot_ribbon

static func _make_ramp(colors: PackedColorArray, offsets: PackedFloat32Array) -> GradientTexture1D:
	var grad := Gradient.new()
	grad.colors = colors
	grad.offsets = offsets
	var tex := GradientTexture1D.new()
	tex.gradient = grad
	return tex

static func _make_scale_curve(pts: Array[Vector2]) -> CurveTexture:
	var c := Curve.new()
	for p in pts:
		c.add_point(p)
	var ct := CurveTexture.new()
	ct.curve = c
	return ct

static func _basis_from_dir(dir: Vector3) -> Basis:
	var n: Vector3 = dir.normalized() if dir.length_squared() > 0.001 else Vector3.UP
	var up_ref: Vector3 = Vector3.RIGHT if absf(n.dot(Vector3.UP)) > 0.96 else Vector3.UP
	var x_ax: Vector3 = up_ref.cross(n).normalized()
	var z_ax: Vector3 = x_ax.cross(n).normalized()
	return Basis(x_ax, n, z_ax)

static func _schedule_free(node: Node, delay: float) -> void:
	if not is_instance_valid(node) or not node.is_inside_tree():
		return
	var tree: SceneTree = node.get_tree()
	if tree == null:
		return
	var nr: WeakRef = weakref(node)
	tree.create_timer(delay).timeout.connect(func() -> void:
		var inst: Variant = nr.get_ref()
		if inst and is_instance_valid(inst):
			(inst as Node).queue_free()
	)

# =========================================================================
# 3. ПЕСОК И ПЫЛЬ (ПУСТЫННЫЕ ВСПЛЕСКИ И УДАРЫ О ПЕСОК)
# =========================================================================
static var _sand_plume_pmat: ParticleProcessMaterial = null
static var _sand_grit_pmat: ParticleProcessMaterial = null

static func spawn_sand_burst(parent: Node, pos: Vector3, normal: Vector3 = Vector3.UP, scale_mult: float = 1.0) -> void:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var xf := Transform3D(_basis_from_dir(normal), pos)

	if _sand_plume_pmat == null:
		_sand_plume_pmat = ParticleProcessMaterial.new()
		_sand_plume_pmat.direction = Vector3.UP
		_sand_plume_pmat.spread = 48.0
		_sand_plume_pmat.initial_velocity_min = 1.2
		_sand_plume_pmat.initial_velocity_max = 3.2
		_sand_plume_pmat.gravity = Vector3(-1.4, -0.4, -0.7)
		_sand_plume_pmat.damping_min = 1.8
		_sand_plume_pmat.damping_max = 3.2
		_sand_plume_pmat.angle_min = -180.0
		_sand_plume_pmat.angle_max = 180.0
		_sand_plume_pmat.angular_velocity_min = -45.0
		_sand_plume_pmat.angular_velocity_max = 45.0
		_sand_plume_pmat.scale_min = 0.7
		_sand_plume_pmat.scale_max = 1.4
		_sand_plume_pmat.scale_curve = _make_scale_curve([Vector2(0.0, 0.45), Vector2(0.35, 1.15), Vector2(1.0, 1.85)])
		_sand_plume_pmat.color_ramp = _make_ramp(
			PackedColorArray([Color(0.92, 0.78, 0.54, 0.65), Color(0.86, 0.71, 0.47, 0.35), Color(0.80, 0.64, 0.40, 0.0)]),
			PackedFloat32Array([0.0, 0.45, 1.0])
		)

	if _sand_grit_pmat == null:
		_sand_grit_pmat = ParticleProcessMaterial.new()
		_sand_grit_pmat.direction = Vector3.UP
		_sand_grit_pmat.spread = 42.0
		_sand_grit_pmat.initial_velocity_min = 2.8
		_sand_grit_pmat.initial_velocity_max = 6.2
		_sand_grit_pmat.gravity = Vector3(0.0, -10.5, 0.0)
		_sand_grit_pmat.angle_min = -180.0
		_sand_grit_pmat.angle_max = 180.0
		_sand_grit_pmat.scale_min = 0.55
		_sand_grit_pmat.scale_max = 1.15
		_sand_grit_pmat.color_ramp = _make_ramp(
			PackedColorArray([Color(0.90, 0.76, 0.52, 0.85), Color(0.82, 0.66, 0.42, 0.0)]),
			PackedFloat32Array([0.0, 1.0])
		)

	var plume := GPUParticles3D.new()
	plume.name = "SandPlumeGPU"
	plume.emitting = false
	plume.one_shot = true
	plume.explosiveness = 0.94
	plume.amount = clampi(int(round(8.0 * clampf(scale_mult, 0.6, 2.0))), 5, 18)
	plume.lifetime = 0.58 * clampf(scale_mult, 0.75, 1.5)
	plume.visibility_aabb = AABB(Vector3(-4.0, -2.0, -4.0), Vector3(8.0, 6.0, 8.0))
	plume.process_material = _sand_plume_pmat
	plume.draw_pass_1 = _get_dust_quad()
	parent.add_child(plume)
	plume.global_transform = xf
	plume.scale = Vector3.ONE * clampf(scale_mult, 0.5, 2.2)
	plume.restart()
	plume.emitting = true
	_schedule_free(plume, plume.lifetime + 0.15)

	var grit := GPUParticles3D.new()
	grit.name = "SandGritGPU"
	grit.emitting = false
	grit.one_shot = true
	grit.explosiveness = 0.98
	grit.amount = clampi(int(round(7.0 * clampf(scale_mult, 0.6, 2.0))), 4, 16)
	grit.lifetime = 0.42
	grit.visibility_aabb = AABB(Vector3(-4.0, -2.0, -4.0), Vector3(8.0, 6.0, 8.0))
	grit.process_material = _sand_grit_pmat
	grit.draw_pass_1 = _get_sand_grain_quad()
	parent.add_child(grit)
	grit.global_transform = xf
	grit.restart()
	grit.emitting = true
	_schedule_free(grit, grit.lifetime + 0.15)

# =========================================================================
# 4. ИСКРЫ (ТРАЕКТОРНЫЕ ЛЕНТЫ + BLOOM HDR)
# =========================================================================
static var _spark_pmats: Dictionary = {}

static func _get_spark_pmat(mode: String) -> ParticleProcessMaterial:
	if _spark_pmats.has(mode):
		return _spark_pmats[mode] as ParticleProcessMaterial
	var pmat := ParticleProcessMaterial.new()
	pmat.particle_flag_align_y = true
	pmat.direction = Vector3.UP
	pmat.spread = 58.0
	pmat.initial_velocity_min = 4.2
	pmat.initial_velocity_max = 10.5
	pmat.gravity = Vector3(0.0, -14.5, 0.0)
	pmat.damping_min = 1.2
	pmat.damping_max = 2.8
	pmat.scale_min = 0.65
	pmat.scale_max = 1.35
	pmat.scale_curve = _make_scale_curve([Vector2(0.0, 1.15), Vector2(0.65, 0.85), Vector2(1.0, 0.15)])
	if mode == "electric":
		pmat.color_ramp = _make_ramp(
			PackedColorArray([Color(2.8, 3.2, 3.6, 1.0), Color(0.55, 1.65, 2.8, 0.95), Color(0.18, 0.45, 1.4, 0.0)]),
			PackedFloat32Array([0.0, 0.35, 1.0])
		)
	elif mode == "gold":
		pmat.initial_velocity_min = 1.6
		pmat.initial_velocity_max = 3.8
		pmat.gravity = Vector3(0.0, -5.0, 0.0)
		pmat.color_ramp = _make_ramp(
			PackedColorArray([Color(3.2, 2.6, 1.1, 1.0), Color(2.4, 1.4, 0.25, 0.9), Color(1.2, 0.55, 0.08, 0.0)]),
			PackedFloat32Array([0.0, 0.45, 1.0])
		)
	else:
		pmat.color_ramp = _make_ramp(
			PackedColorArray([Color(3.6, 3.1, 1.9, 1.0), Color(2.8, 1.35, 0.28, 0.95), Color(1.4, 0.28, 0.04, 0.0)]),
			PackedFloat32Array([0.0, 0.42, 1.0])
		)
	_spark_pmats[mode] = pmat
	return pmat

static func spawn_sparks(parent: Node, pos: Vector3, normal: Vector3 = Vector3.UP, count: int = 16, mode: String = "hot", speed_mult: float = 1.0) -> void:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var sp := GPUParticles3D.new()
	sp.name = "SparksGPU"
	sp.emitting = false
	sp.one_shot = true
	sp.explosiveness = 0.98
	sp.amount = clampi(count, 4, 48)
	sp.lifetime = 0.36 * clampf(speed_mult, 0.7, 1.6)
	sp.speed_scale = clampf(speed_mult, 0.65, 1.8)
	sp.visibility_aabb = AABB(Vector3(-5.0, -5.0, -5.0), Vector3(10.0, 10.0, 10.0))
	sp.process_material = _get_spark_pmat(mode)
	sp.draw_pass_1 = _get_spark_ribbon_mesh(mode)
	parent.add_child(sp)
	sp.global_transform = Transform3D(_basis_from_dir(normal), pos)
	sp.restart()
	sp.emitting = true
	_schedule_free(sp, sp.lifetime + 0.15)

static func attach_electrical_sparks(parent: Node3D, pos: Vector3, scale_mult: float = 1.0) -> GPUParticles3D:
	var sp := GPUParticles3D.new()
	sp.name = "ElectricalSparksGPU"
	sp.amount = 10
	sp.lifetime = 0.42
	sp.explosiveness = 0.80
	sp.randomness = 0.65
	sp.visibility_aabb = AABB(Vector3(-3.0, -3.0, -3.0), Vector3(6.0, 6.0, 6.0))
	sp.process_material = _get_spark_pmat("electric")
	sp.draw_pass_1 = _get_spark_ribbon_mesh("electric")
	sp.position = pos
	sp.scale = Vector3.ONE * scale_mult
	parent.add_child(sp)
	return sp

# =========================================================================
# 5. КРОВЬ (АРТЕРИАЛЬНЫЕ ШЛЕЙФЫ + АЭРОЗОЛЬНАЯ ДЫМКА)
# =========================================================================
static var _blood_streak_pmat: ParticleProcessMaterial = null
static var _blood_mist_pmat: ParticleProcessMaterial = null

static func spawn_blood_burst(parent: Node, pos: Vector3, hit_dir: Vector3, intense: bool = false) -> void:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	var spray_dir: Vector3 = Vector3.UP * 0.42
	if hit_dir.length_squared() > 0.01:
		spray_dir += hit_dir.normalized() * 0.90
	var xf := Transform3D(_basis_from_dir(spray_dir), pos)

	if _blood_streak_pmat == null:
		_blood_streak_pmat = ParticleProcessMaterial.new()
		_blood_streak_pmat.particle_flag_align_y = true
		_blood_streak_pmat.direction = Vector3.UP
		_blood_streak_pmat.spread = 38.0
		_blood_streak_pmat.initial_velocity_min = 3.5
		_blood_streak_pmat.initial_velocity_max = 8.4
		_blood_streak_pmat.gravity = Vector3(0.0, -12.5, 0.0)
		_blood_streak_pmat.damping_min = 0.6
		_blood_streak_pmat.damping_max = 1.6
		_blood_streak_pmat.scale_min = 0.75
		_blood_streak_pmat.scale_max = 1.45
		_blood_streak_pmat.color_ramp = _make_ramp(
			PackedColorArray([Color(0.58, 0.02, 0.025, 0.98), Color(0.36, 0.01, 0.015, 0.85), Color(0.16, 0.005, 0.008, 0.0)]),
			PackedFloat32Array([0.0, 0.55, 1.0])
		)

	if _blood_mist_pmat == null:
		_blood_mist_pmat = ParticleProcessMaterial.new()
		_blood_mist_pmat.direction = Vector3.UP
		_blood_mist_pmat.spread = 54.0
		_blood_mist_pmat.initial_velocity_min = 1.1
		_blood_mist_pmat.initial_velocity_max = 2.8
		_blood_mist_pmat.gravity = Vector3(0.0, -1.6, 0.0)
		_blood_mist_pmat.angle_min = -180.0
		_blood_mist_pmat.angle_max = 180.0
		_blood_mist_pmat.scale_min = 0.65
		_blood_mist_pmat.scale_max = 1.35
		_blood_mist_pmat.scale_curve = _make_scale_curve([Vector2(0.0, 0.40), Vector2(0.35, 1.10), Vector2(1.0, 1.70)])
		_blood_mist_pmat.color_ramp = _make_ramp(
			PackedColorArray([Color(0.48, 0.02, 0.03, 0.72), Color(0.24, 0.01, 0.015, 0.0)]),
			PackedFloat32Array([0.0, 1.0])
		)

	var streaks := GPUParticles3D.new()
	streaks.name = "BloodStreaksGPU"
	streaks.emitting = false
	streaks.one_shot = true
	streaks.explosiveness = 0.98
	streaks.amount = 32 if intense else 20
	streaks.lifetime = 0.68 if intense else 0.54
	streaks.visibility_aabb = AABB(Vector3(-4.0, -4.0, -4.0), Vector3(8.0, 8.0, 8.0))
	streaks.process_material = _blood_streak_pmat
	streaks.draw_pass_1 = get_blood_ribbon_mesh()
	parent.add_child(streaks)
	streaks.global_transform = xf
	streaks.restart()
	streaks.emitting = true
	_schedule_free(streaks, streaks.lifetime + 0.15)

	var mist := GPUParticles3D.new()
	mist.name = "BloodMistGPU"
	mist.emitting = false
	mist.one_shot = true
	mist.explosiveness = 0.95
	mist.amount = 9 if intense else 5
	mist.lifetime = 0.48
	mist.visibility_aabb = AABB(Vector3(-3.0, -3.0, -3.0), Vector3(6.0, 6.0, 6.0))
	mist.process_material = _blood_mist_pmat
	mist.draw_pass_1 = _get_blood_mist_quad()
	parent.add_child(mist)
	mist.global_transform = xf
	mist.restart()
	mist.emitting = true
	_schedule_free(mist, mist.lifetime + 0.15)

# =========================================================================
# 6. ОГОНЬ И ВЗРЫВЫ (4-СЛОЙНЫЙ ВЗРЫВ И ПЛАМЯ КОСТРА)
# =========================================================================
static var _exp_fire_pmat: ParticleProcessMaterial = null
static var _exp_smoke_pmat: ParticleProcessMaterial = null
static var _exp_shock_pmat: ParticleProcessMaterial = null
static var _campfire_fire_pmat: ParticleProcessMaterial = null
static var _campfire_smoke_pmat: ParticleProcessMaterial = null
static var _campfire_ember_pmat: ParticleProcessMaterial = null

static func spawn_explosion(parent: Node, pos: Vector3, scale_mult: float = 1.0, with_light: bool = true) -> void:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return

	if _exp_fire_pmat == null:
		_exp_fire_pmat = ParticleProcessMaterial.new()
		_exp_fire_pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		_exp_fire_pmat.emission_sphere_radius = 0.45
		_exp_fire_pmat.direction = Vector3.UP
		_exp_fire_pmat.spread = 115.0
		_exp_fire_pmat.initial_velocity_min = 3.2
		_exp_fire_pmat.initial_velocity_max = 8.5
		_exp_fire_pmat.gravity = Vector3(0.0, 2.5, 0.0)
		_exp_fire_pmat.damping_min = 2.0
		_exp_fire_pmat.damping_max = 4.2
		_exp_fire_pmat.angle_min = -45.0
		_exp_fire_pmat.angle_max = 45.0
		_exp_fire_pmat.scale_min = 1.1
		_exp_fire_pmat.scale_max = 2.2
		_exp_fire_pmat.scale_curve = _make_scale_curve([Vector2(0.0, 0.45), Vector2(0.22, 1.35), Vector2(1.0, 1.85)])
		_exp_fire_pmat.color_ramp = _make_ramp(
			PackedColorArray([Color(3.6, 2.8, 1.5, 1.0), Color(2.6, 1.0, 0.16, 0.95), Color(1.2, 0.18, 0.03, 0.45), Color(0.3, 0.04, 0.01, 0.0)]),
			PackedFloat32Array([0.0, 0.25, 0.65, 1.0])
		)

	if _exp_smoke_pmat == null:
		_exp_smoke_pmat = ParticleProcessMaterial.new()
		_exp_smoke_pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		_exp_smoke_pmat.emission_sphere_radius = 0.65
		_exp_smoke_pmat.direction = Vector3.UP
		_exp_smoke_pmat.spread = 58.0
		_exp_smoke_pmat.initial_velocity_min = 2.0
		_exp_smoke_pmat.initial_velocity_max = 5.4
		_exp_smoke_pmat.gravity = Vector3(-0.6, 1.6, -0.3)
		_exp_smoke_pmat.damping_min = 1.2
		_exp_smoke_pmat.damping_max = 2.4
		_exp_smoke_pmat.angle_min = -180.0
		_exp_smoke_pmat.angle_max = 180.0
		_exp_smoke_pmat.angular_velocity_min = -35.0
		_exp_smoke_pmat.angular_velocity_max = 35.0
		_exp_smoke_pmat.scale_min = 1.2
		_exp_smoke_pmat.scale_max = 2.6
		_exp_smoke_pmat.scale_curve = _make_scale_curve([Vector2(0.0, 0.55), Vector2(0.35, 1.45), Vector2(1.0, 2.55)])
		_exp_smoke_pmat.color_ramp = _make_ramp(
			PackedColorArray([Color(0.18, 0.14, 0.11, 0.0), Color(0.12, 0.11, 0.10, 0.85), Color(0.16, 0.15, 0.14, 0.48), Color(0.18, 0.17, 0.16, 0.0)]),
			PackedFloat32Array([0.0, 0.15, 0.55, 1.0])
		)

	if _exp_shock_pmat == null:
		_exp_shock_pmat = ParticleProcessMaterial.new()
		_exp_shock_pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		_exp_shock_pmat.emission_ring_radius = 0.8
		_exp_shock_pmat.emission_ring_inner_radius = 0.2
		_exp_shock_pmat.emission_ring_height = 0.2
		_exp_shock_pmat.direction = Vector3.UP
		_exp_shock_pmat.spread = 82.0
		_exp_shock_pmat.initial_velocity_min = 4.0
		_exp_shock_pmat.initial_velocity_max = 8.5
		_exp_shock_pmat.gravity = Vector3(0.0, -3.5, 0.0)
		_exp_shock_pmat.damping_min = 2.5
		_exp_shock_pmat.damping_max = 4.5
		_exp_shock_pmat.angle_min = -180.0
		_exp_shock_pmat.angle_max = 180.0
		_exp_shock_pmat.scale_min = 1.1
		_exp_shock_pmat.scale_max = 2.2
		_exp_shock_pmat.scale_curve = _make_scale_curve([Vector2(0.0, 0.5), Vector2(0.4, 1.4), Vector2(1.0, 2.3)])
		_exp_shock_pmat.color_ramp = _make_ramp(
			PackedColorArray([Color(0.90, 0.75, 0.50, 0.72), Color(0.82, 0.66, 0.42, 0.0)]),
			PackedFloat32Array([0.0, 1.0])
		)

	var sc: float = clampf(scale_mult, 0.6, 2.2)

	# 1. Огненный шар (Additive Fire)
	var fire := GPUParticles3D.new()
	fire.name = "ExplosionFireGPU"
	fire.emitting = false
	fire.one_shot = true
	fire.explosiveness = 0.94
	fire.amount = 26
	fire.lifetime = 0.58 * sc
	fire.visibility_aabb = AABB(Vector3(-8.0, -3.0, -8.0), Vector3(16.0, 14.0, 16.0))
	fire.process_material = _exp_fire_pmat
	fire.draw_pass_1 = _get_fire_quad()
	parent.add_child(fire)
	fire.global_position = pos + Vector3(0.0, 0.35, 0.0)
	fire.scale = Vector3.ONE * sc
	fire.restart()
	fire.emitting = true
	_schedule_free(fire, fire.lifetime + 0.15)

	# 2. Густой чёрный дым
	var smoke := GPUParticles3D.new()
	smoke.name = "ExplosionSmokeGPU"
	smoke.emitting = false
	smoke.one_shot = true
	smoke.explosiveness = 0.88
	smoke.amount = 18
	smoke.lifetime = 1.75
	smoke.visibility_aabb = AABB(Vector3(-9.0, -3.0, -9.0), Vector3(18.0, 16.0, 18.0))
	smoke.process_material = _exp_smoke_pmat
	smoke.draw_pass_1 = _get_smoke_quad()
	parent.add_child(smoke)
	smoke.global_position = pos + Vector3(0.0, 0.45, 0.0)
	smoke.scale = Vector3.ONE * sc
	smoke.restart()
	smoke.emitting = true
	_schedule_free(smoke, smoke.lifetime + 0.2)

	# 3. Ударная волна песка по земле
	var shock := GPUParticles3D.new()
	shock.name = "ExplosionSandWaveGPU"
	shock.emitting = false
	shock.one_shot = true
	shock.explosiveness = 0.96
	shock.amount = 14
	shock.lifetime = 0.95
	shock.visibility_aabb = AABB(Vector3(-9.0, -2.0, -9.0), Vector3(18.0, 10.0, 18.0))
	shock.process_material = _exp_shock_pmat
	shock.draw_pass_1 = _get_dust_quad()
	parent.add_child(shock)
	shock.global_position = pos + Vector3(0.0, 0.15, 0.0)
	shock.scale = Vector3.ONE * sc
	shock.restart()
	shock.emitting = true
	_schedule_free(shock, shock.lifetime + 0.2)

	# 4. Раскалённые искры-осколки
	spawn_sparks(parent, pos + Vector3(0.0, 0.35, 0.0), Vector3.UP, 30, "hot", 1.45 * sc)

	if with_light:
		var flash := OmniLight3D.new()
		flash.light_color = Color(1.0, 0.56, 0.16)
		flash.light_energy = 9.5 * sc
		flash.omni_range = 16.0 * sc
		flash.shadow_enabled = false
		flash.distance_fade_enabled = true
		parent.add_child(flash)
		flash.global_position = pos + Vector3(0.0, 0.7, 0.0)
		var tw: Tween = flash.create_tween()
		tw.tween_property(flash, "light_energy", 0.0, 0.26)
		tw.tween_callback(flash.queue_free)

static func attach_campfire_fx(parent: Node3D, pos: Vector3, radius: float = 0.35) -> void:
	if _campfire_fire_pmat == null:
		_campfire_fire_pmat = ParticleProcessMaterial.new()
		_campfire_fire_pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		_campfire_fire_pmat.emission_sphere_radius = 0.22
		_campfire_fire_pmat.direction = Vector3.UP
		_campfire_fire_pmat.spread = 16.0
		_campfire_fire_pmat.initial_velocity_min = 0.9
		_campfire_fire_pmat.initial_velocity_max = 1.9
		_campfire_fire_pmat.gravity = Vector3(0.0, 0.9, 0.0)
		_campfire_fire_pmat.angle_min = -18.0
		_campfire_fire_pmat.angle_max = 18.0
		_campfire_fire_pmat.scale_min = 0.45
		_campfire_fire_pmat.scale_max = 0.85
		_campfire_fire_pmat.scale_curve = _make_scale_curve([Vector2(0.0, 0.75), Vector2(0.45, 1.05), Vector2(1.0, 0.20)])
		_campfire_fire_pmat.color_ramp = _make_ramp(
			PackedColorArray([Color(2.4, 1.8, 0.75, 0.95), Color(2.0, 0.75, 0.14, 0.85), Color(0.9, 0.15, 0.02, 0.0)]),
			PackedFloat32Array([0.0, 0.50, 1.0])
		)

	if _campfire_smoke_pmat == null:
		_campfire_smoke_pmat = ParticleProcessMaterial.new()
		_campfire_smoke_pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		_campfire_smoke_pmat.emission_sphere_radius = 0.24
		_campfire_smoke_pmat.direction = Vector3(-0.18, 1.0, -0.08).normalized()
		_campfire_smoke_pmat.spread = 18.0
		_campfire_smoke_pmat.initial_velocity_min = 0.7
		_campfire_smoke_pmat.initial_velocity_max = 1.4
		_campfire_smoke_pmat.gravity = Vector3(-0.15, 0.35, -0.08)
		_campfire_smoke_pmat.angle_min = -180.0
		_campfire_smoke_pmat.angle_max = 180.0
		_campfire_smoke_pmat.scale_min = 0.55
		_campfire_smoke_pmat.scale_max = 1.25
		_campfire_smoke_pmat.scale_curve = _make_scale_curve([Vector2(0.0, 0.45), Vector2(0.5, 1.15), Vector2(1.0, 1.90)])
		_campfire_smoke_pmat.color_ramp = _make_ramp(
			PackedColorArray([Color(0.20, 0.18, 0.17, 0.0), Color(0.20, 0.18, 0.17, 0.42), Color(0.15, 0.14, 0.14, 0.0)]),
			PackedFloat32Array([0.0, 0.22, 1.0])
		)

	if _campfire_ember_pmat == null:
		_campfire_ember_pmat = ParticleProcessMaterial.new()
		_campfire_ember_pmat.particle_flag_align_y = true
		_campfire_ember_pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		_campfire_ember_pmat.emission_sphere_radius = 0.28
		_campfire_ember_pmat.direction = Vector3.UP
		_campfire_ember_pmat.spread = 28.0
		_campfire_ember_pmat.initial_velocity_min = 1.0
		_campfire_ember_pmat.initial_velocity_max = 2.6
		_campfire_ember_pmat.gravity = Vector3(-0.2, 0.4, -0.1)
		_campfire_ember_pmat.scale_min = 0.22
		_campfire_ember_pmat.scale_max = 0.45
		_campfire_ember_pmat.color_ramp = _make_ramp(
			PackedColorArray([Color(3.2, 1.9, 0.4, 1.0), Color(2.2, 0.65, 0.10, 0.8), Color(1.0, 0.15, 0.02, 0.0)]),
			PackedFloat32Array([0.0, 0.55, 1.0])
		)

	var sc: float = clampf(radius / 0.35, 0.5, 2.2)

	var flames := GPUParticles3D.new()
	flames.name = "CampfireFlamesGPU"
	flames.amount = 14
	flames.lifetime = 0.68
	flames.visibility_aabb = AABB(Vector3(-2.0, -0.5, -2.0), Vector3(4.0, 4.0, 4.0))
	flames.process_material = _campfire_fire_pmat
	flames.draw_pass_1 = _get_fire_quad()
	flames.position = pos + Vector3(0.0, 0.18, 0.0)
	flames.scale = Vector3.ONE * sc
	parent.add_child(flames)

	var smoke := GPUParticles3D.new()
	smoke.name = "CampfireSmokeGPU"
	smoke.amount = 9
	smoke.lifetime = 2.1
	smoke.visibility_aabb = AABB(Vector3(-3.0, -0.5, -3.0), Vector3(6.0, 6.5, 6.0))
	smoke.process_material = _campfire_smoke_pmat
	smoke.draw_pass_1 = _get_smoke_quad()
	smoke.position = pos + Vector3(0.0, 0.45, 0.0)
	smoke.scale = Vector3.ONE * sc
	parent.add_child(smoke)

	var embers := GPUParticles3D.new()
	embers.name = "CampfireEmbersGPU"
	embers.amount = 12
	embers.lifetime = 1.4
	embers.visibility_aabb = AABB(Vector3(-2.5, -0.5, -2.5), Vector3(5.0, 5.5, 5.0))
	embers.process_material = _campfire_ember_pmat
	embers.draw_pass_1 = _get_spark_ribbon_mesh("hot")
	embers.position = pos + Vector3(0.0, 0.12, 0.0)
	embers.scale = Vector3.ONE * sc
	parent.add_child(embers)

# =========================================================================
# 7. ОБЛОМКИ И ЩЕПКИ (ЗАМЕНА СТАРЫМ CPUParticles3D BoxMesh)
# =========================================================================
static func spawn_debris_burst(parent: Node, pos: Vector3, normal: Vector3, debris_color: Color, count: int = 18, scale_mult: float = 1.0) -> void:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	if _mesh_debris_prism == null:
		_mesh_debris_prism = PrismMesh.new()
		_mesh_debris_prism.size = Vector3(0.10, 0.14, 0.08)
		var d_mat := StandardMaterial3D.new()
		d_mat.vertex_color_use_as_albedo = true
		d_mat.roughness = 0.88
		_mesh_debris_prism.material = d_mat

	var pmat := ParticleProcessMaterial.new()
	pmat.direction = Vector3.UP
	pmat.spread = 65.0
	pmat.initial_velocity_min = 3.2 * scale_mult
	pmat.initial_velocity_max = 7.8 * scale_mult
	pmat.gravity = Vector3(0.0, -13.0, 0.0)
	pmat.angular_velocity_min = -360.0
	pmat.angular_velocity_max = 360.0
	pmat.scale_min = 0.55 * scale_mult
	pmat.scale_max = 1.25 * scale_mult
	pmat.color = debris_color

	var deb := GPUParticles3D.new()
	deb.name = "DebrisBurstGPU"
	deb.emitting = false
	deb.one_shot = true
	deb.explosiveness = 0.96
	deb.amount = clampi(count, 6, 36)
	deb.lifetime = 0.78
	deb.visibility_aabb = AABB(Vector3(-5.0, -3.0, -5.0), Vector3(10.0, 8.0, 10.0))
	deb.process_material = pmat
	deb.draw_pass_1 = _mesh_debris_prism
	parent.add_child(deb)
	deb.global_transform = Transform3D(_basis_from_dir(normal), pos)
	deb.restart()
	deb.emitting = true
	_schedule_free(deb, deb.lifetime + 0.15)

	spawn_sand_burst(parent, pos, normal, scale_mult * 0.95)
