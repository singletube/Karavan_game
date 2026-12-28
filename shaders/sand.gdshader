shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Цвета песка (выжженная реалистичная пустошь)
uniform vec3 sand_light  : source_color = vec3(0.64, 0.54, 0.40);
uniform vec3 sand_mid    : source_color = vec3(0.48, 0.39, 0.28);
uniform vec3 sand_dark   : source_color = vec3(0.30, 0.23, 0.16);

// Цвета биомов (Красный каньон и Выжженная кибер-пустошь)
uniform vec3 canyon_light : source_color = vec3(0.56, 0.27, 0.18);
uniform vec3 canyon_mid   : source_color = vec3(0.38, 0.17, 0.11);
uniform vec3 canyon_dark  : source_color = vec3(0.20, 0.09, 0.06);

uniform vec3 ash_light    : source_color = vec3(0.26, 0.25, 0.24);
uniform vec3 ash_mid      : source_color = vec3(0.16, 0.15, 0.15);
uniform vec3 ash_dark     : source_color = vec3(0.08, 0.08, 0.08);

uniform vec3 road_color   : source_color = vec3(0.34, 0.26, 0.18);

// Масштаб: 1 единица мира = 1.0 / texture_scale тайлов
uniform float texture_scale       : hint_range(0.01, 2.0) = 0.25;
uniform vec2 uv_offset            = vec2(0.0, 0.0);
uniform float ripple_strength     : hint_range(0.0, 2.0)  = 0.55;
uniform float roughness_base      : hint_range(0.0, 1.0)  = 0.90;
uniform float specular_amt        : hint_range(0.0, 1.0)  = 0.18;
uniform float glint_strength      : hint_range(0.0, 2.0)  = 0.45;
uniform float sandstorm_intensity : hint_range(0.0, 1.0)  = 0.0;

// Мировая позиция — пробрасываем из vertex в fragment
varying vec3 world_pos;

void vertex() {
	// MODEL_MATRIX переводит из локального пространства в мировое
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// ---- Noise ----
float hash2(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 74.3);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash2(i);
	float b = hash2(i + vec2(1.0, 0.0));
	float c = hash2(i + vec2(0.0, 1.0));
	float d = hash2(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 6; i++) {
		v += a * vnoise(p);
		p  = p * 2.13 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

// ---- Рябь (анизотропные волны) ----
float ripple(vec2 uv) {
	float warp = fbm(uv * 0.25) * 2.5;
	float r1 = sin((uv.x + warp) * TAU * 0.4) * 0.5 + 0.5;
	float r2 = sin((uv.x * 0.7 - uv.y * 0.3 + warp * 0.6) * TAU * 0.25) * 0.5 + 0.5;
	return mix(r1, r2, 0.4);
}

vec3 ripple_normal(vec2 uv, float strength) {
	float eps = 0.008;
	float dx = ripple(uv + vec2(eps, 0.0)) - ripple(uv - vec2(eps, 0.0));
	float dy = ripple(uv + vec2(0.0, eps)) - ripple(uv - vec2(0.0, eps));
	return normalize(vec3(-dx * strength, -dy * strength * 0.5, 1.0));
}

void fragment() {
	// UV из мировых координат со случайным смещением сида мира — правильный тайлинг независимо от размера меша
	vec2 uv = (vec2(world_pos.x, world_pos.z) + uv_offset) * texture_scale;

	// Органические границы биомов с низкочастотным шумом
	float border_jitter = (fbm(world_pos.xz * 0.012) - 0.5) * 48.0;
	float bz = world_pos.z + border_jitter;

	float canyon_w = (1.0 - smoothstep(-610.0, -500.0, bz)) * smoothstep(-1300.0, -1190.0, bz);
	float ash_w    = (1.0 - smoothstep(-1310.0, -1190.0, bz)) * smoothstep(-1930.0, -1800.0, bz);
	float deep_w   = 1.0 - smoothstep(-1980.0, -1800.0, bz);

	// Крупный шум → цвет песка с учётом текущего биома
	float macro = fbm(uv * 0.14);
	float r     = ripple(uv);

	vec3 b_light = mix(sand_light, canyon_light, canyon_w);
	b_light      = mix(b_light, ash_light, ash_w);
	b_light      = mix(b_light, mix(sand_light * 0.72, ash_light, 0.55), deep_w);

	vec3 b_mid   = mix(sand_mid, canyon_mid, canyon_w);
	b_mid        = mix(b_mid, ash_mid, ash_w);
	b_mid        = mix(b_mid, mix(sand_mid * 0.68, ash_mid, 0.6), deep_w);

	vec3 b_dark  = mix(sand_dark, canyon_dark, canyon_w);
	b_dark       = mix(b_dark, ash_dark, ash_w);
	b_dark       = mix(b_dark, mix(sand_dark * 0.65, ash_dark, 0.65), deep_w);

	vec3 col = mix(b_dark, b_mid, smoothstep(0.2, 0.6, macro));
	col      = mix(col, b_light, smoothstep(0.35, 0.75, r) * 0.65);

	// Мелкий гравий / щебень / тёмные пятна гари и масла
	float spots = smoothstep(0.80, 0.88, fbm(uv * 0.8));
	float grit = vnoise(world_pos.xz * 7.5);
	float scorch = smoothstep(0.66, 0.88, fbm(world_pos.xz * 0.06 + vec2(3.1, -5.4)));
	col = mix(col, b_dark * 0.72, spots * 0.38);
	col *= mix(0.88, 1.08, grit);
	col = mix(col, b_dark * 0.45, scorch * 0.42);

	// Утрамбованный тракт каравана по центру (X = 0) и колеи от колёс
	float road_jitter = (fbm(vec2(world_pos.z * 0.045, 1.7)) - 0.5) * 1.1;
	float rx = abs(world_pos.x + road_jitter);
	float road_mask = 1.0 - smoothstep(2.4, 5.2, rx);
	float rut = 1.0 - smoothstep(0.18, 0.52, abs(rx - 1.18));
	vec3 biome_road = mix(road_color, canyon_dark * 1.05, canyon_w);
	biome_road = mix(biome_road, ash_dark * 1.15, clamp(ash_w + deep_w * 0.6, 0.0, 1.0));
	col = mix(col, biome_road, road_mask * 0.42);
	col = mix(col, biome_road * 0.78, rut * road_mask * 0.38);

	// Солнечное искрение песчинок (micro-glint)
	float glint_n = hash2(floor(world_pos.xz * 18.0));
	float glint = smoothstep(0.965, 0.998, glint_n) * glint_strength * (1.0 - ash_w * 0.75) * (1.0 - road_mask * 0.65) * (1.0 - sandstorm_intensity * 0.85);
	col += vec3(1.0, 0.95, 0.82) * glint * 0.35;

	// Наземная песчаная позёмка во время бури
	if (sandstorm_intensity > 0.01) {
		float drift = fbm(world_pos.xz * 0.16 + vec2(TIME * 2.4, TIME * 1.3));
		vec3 storm_dust = mix(vec3(0.84, 0.64, 0.38), vec3(0.55, 0.38, 0.28), canyon_w);
		col = mix(col, storm_dust, smoothstep(0.32, 0.85, drift) * sandstorm_intensity * 0.36);
	}

	// Рябь → нормаль (сглаженная на утрамбованной дороге, с микрозерном щебня)
	float eff_ripple = ripple_strength * (1.0 - road_mask * 0.55);
	vec3 n_ripple = ripple_normal(uv, eff_ripple);
	vec3 n_dune   = ripple_normal(uv * 0.08, 0.3);
	float grit_dx = vnoise(world_pos.xz * 7.5 + vec2(0.08, 0.0)) - grit;
	float grit_dz = vnoise(world_pos.xz * 7.5 + vec2(0.0, 0.08)) - grit;
	vec3 n_grit   = normalize(vec3(-grit_dx * 1.4, -grit_dz * 1.4, 1.0));
	vec3 n_final  = normalize(mix(mix(n_dune, n_ripple, 0.75), n_grit, 0.25));

	ALBEDO       = col;
	ROUGHNESS    = clamp(roughness_base - r * 0.14 + spots * 0.08 + (1.0 - grit) * 0.06 - glint * 0.25, 0.42, 1.0);
	SPECULAR     = specular_amt;
	NORMAL_MAP   = n_final * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = eff_ripple;
}
