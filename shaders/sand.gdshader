shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// PBR текстуры террейна
uniform sampler2D sand_albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_rough_tex  : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D rock_albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

uniform sampler2D ash_albedo_tex  : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ash_normal_tex  : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

// Цвета песка и биомов
uniform vec3 sand_light  : source_color = vec3(0.82, 0.72, 0.56);
uniform vec3 sand_mid    : source_color = vec3(0.68, 0.57, 0.42);
uniform vec3 sand_dark   : source_color = vec3(0.48, 0.38, 0.27);

uniform vec3 canyon_light : source_color = vec3(0.68, 0.35, 0.23);
uniform vec3 canyon_mid   : source_color = vec3(0.50, 0.24, 0.16);
uniform vec3 canyon_dark  : source_color = vec3(0.28, 0.13, 0.09);

uniform vec3 ash_light    : source_color = vec3(0.36, 0.34, 0.33);
uniform vec3 ash_mid      : source_color = vec3(0.22, 0.21, 0.21);
uniform vec3 ash_dark     : source_color = vec3(0.11, 0.10, 0.11);

uniform vec3 salt_light   : source_color = vec3(0.84, 0.85, 0.83);
uniform vec3 salt_mid     : source_color = vec3(0.70, 0.72, 0.71);
uniform vec3 salt_dark    : source_color = vec3(0.50, 0.52, 0.52);

uniform vec3 road_color   : source_color = vec3(0.46, 0.37, 0.27);

// Масштаб и параметры
uniform float texture_scale       : hint_range(0.01, 2.0) = 0.085;
uniform vec2 uv_offset            = vec2(0.0, 0.0);
uniform float ripple_strength     : hint_range(0.0, 2.0)  = 0.36;
uniform float roughness_base      : hint_range(0.0, 1.0)  = 0.86;
uniform float specular_amt        : hint_range(0.0, 1.0)  = 0.16;
uniform float glint_strength      : hint_range(0.0, 2.0)  = 0.14;
uniform float sandstorm_intensity : hint_range(0.0, 1.0)  = 0.0;

varying vec3 world_pos;
varying vec3 world_norm;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_norm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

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
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p  = p * 2.13 + vec2(1.7, 9.2);
		a *= 0.5;
	}
	return v;
}

vec2 rotate_uv(vec2 uv, float ang) {
	float c = cos(ang);
	float s = sin(ang);
	return vec2(c * uv.x - s * uv.y, s * uv.x + c * uv.y);
}

void fragment() {
	vec2 base_uv = (world_pos.xz + uv_offset) * texture_scale;
	// Анти-тайлинг: два спокойных масштаба с поворотом на 37 градусов
	vec2 uv_detail = base_uv * 0.85;
	vec2 uv_macro  = rotate_uv(base_uv * 0.26, 0.645);

	float cam_dist = distance(world_pos, CAMERA_POSITION_WORLD);
	float dist_fade = 1.0 - smoothstep(14.0, 85.0, cam_dist);

	// Органические границы биомов + циклическая бесконечность после 2400м
	float border_jitter = (fbm(world_pos.xz * 0.012) - 0.5) * 48.0;
	float bz_raw = world_pos.z + border_jitter;
	float bz = (bz_raw < -2400.0) ? -mod(-bz_raw, 2400.0) : bz_raw;

	float canyon_w = (1.0 - smoothstep(-610.0, -500.0, bz)) * smoothstep(-1300.0, -1190.0, bz);
	float ash_w    = (1.0 - smoothstep(-1310.0, -1190.0, bz)) * smoothstep(-1900.0, -1790.0, bz);
	float salt_w   = (1.0 - smoothstep(-1900.0, -1790.0, bz)) * smoothstep(-2420.0, -2300.0, bz);

	// Сэмплирование PBR-карт песка
	vec3 s_alb_1 = texture(sand_albedo_tex, uv_detail).rgb;
	vec3 s_alb_2 = texture(sand_albedo_tex, uv_macro).rgb;
	vec3 sand_tex_col = mix(s_alb_1, s_alb_2, 0.42);

	vec3 s_nrm_1 = texture(sand_normal_tex, uv_detail).xyz * 2.0 - 1.0;
	vec3 s_nrm_2 = texture(sand_normal_tex, uv_macro).xyz * 2.0 - 1.0;
	vec3 sand_nrm = normalize(mix(s_nrm_1, s_nrm_2, 0.38));
	sand_nrm = normalize(mix(vec3(0.0, 0.0, 1.0), sand_nrm, 0.25 + 0.75 * dist_fade));

	float sand_rough = texture(sand_rough_tex, uv_detail).r;

	// Сэмплирование скальной породы (для крутых склонов и Красного Каньона)
	vec3 r_alb = mix(texture(rock_albedo_tex, uv_detail * 0.65).rgb, texture(rock_albedo_tex, uv_macro * 0.7).rgb, 0.4);
	vec3 r_nrm = texture(rock_normal_tex, uv_detail * 0.65).xyz * 2.0 - 1.0;

	// Сэмплирование выжженной земли (Пепельная пустошь)
	vec3 a_alb = mix(texture(ash_albedo_tex, uv_detail * 0.75).rgb, texture(ash_albedo_tex, uv_macro * 0.6).rgb, 0.45);
	vec3 a_nrm = texture(ash_normal_tex, uv_detail * 0.75).xyz * 2.0 - 1.0;

	// Цветовое тонирование биомов поверх реальной текстуры (без пересвета, с рельефом склонов дюн)
	float macro_var = fbm(world_pos.xz * 0.035);
	float dune_ridge = clamp(dot(normalize(world_norm), normalize(vec3(0.45, 0.85, -0.25))), 0.65, 1.15);
	vec3 desert_col = sand_tex_col * mix(sand_mid, sand_light, macro_var) * 1.02 * dune_ridge;
	vec3 canyon_col = mix(sand_tex_col * canyon_light * 1.05, r_alb * canyon_mid * 1.15, 0.65);
	vec3 ash_col    = a_alb * mix(ash_mid, ash_light, macro_var) * 1.15;
	vec3 salt_col   = mix(sand_tex_col * salt_light * 0.92, a_alb * salt_mid * 1.15, 0.35);

	vec3 col = mix(desert_col, canyon_col, canyon_w);
	col = mix(col, ash_col, ash_w);
	col = mix(col, salt_col, salt_w);

	vec3 n_final = mix(sand_nrm, r_nrm, canyon_w * 0.65);
	n_final = mix(n_final, a_nrm, clamp(ash_w + salt_w * 0.35, 0.0, 1.0) * 0.8);

	// Смешивание скальной породы по уклону склонов (Slope-based Cliff Blending)
	float slope = 1.0 - clamp(world_norm.y, 0.0, 1.0);
	float rock_mask = smoothstep(0.20, 0.42, slope);
	vec3 cliff_tint = mix(vec3(0.75, 0.64, 0.52), canyon_light * 1.10, canyon_w);
	col = mix(col, r_alb * cliff_tint * 1.05, rock_mask * 0.85);
	n_final = normalize(mix(n_final, r_nrm, rock_mask * 0.85));

	// Утрамбованный тракт каравана по центру (X = 0) и колеи от колёс
	float road_jitter = (fbm(vec2(world_pos.z * 0.045, 1.7)) - 0.5) * 1.1;
	float rx = abs(world_pos.x + road_jitter);
	float road_mask = 1.0 - smoothstep(2.4, 5.2, rx);
	float rut = 1.0 - smoothstep(0.18, 0.52, abs(rx - 1.18));
	vec3 biome_road = mix(road_color, canyon_dark * 1.2, canyon_w);
	biome_road = mix(biome_road, ash_dark * 1.3, ash_w);
	biome_road = mix(biome_road, salt_dark * 1.1, salt_w);
	col = mix(col, biome_road * (0.85 + 0.3 * sand_tex_col.r), road_mask * 0.45);
	col = mix(col, biome_road * 0.78, rut * road_mask * 0.35);

	// Солнечное искрение песчинок и кристаллов соли (micro-glint, только вблизи)
	float glint_n = hash2(floor(world_pos.xz * 18.0));
	float salt_boost = 1.0 + salt_w * 1.35;
	float glint = smoothstep(0.985, 0.999, glint_n) * glint_strength * salt_boost * dist_fade * (1.0 - ash_w * 0.75) * (1.0 - road_mask * 0.65) * (1.0 - rock_mask * 0.8) * (1.0 - sandstorm_intensity * 0.85);
	col += vec3(1.0, 0.95, 0.86) * glint * 0.26;

	// Наземная песчаная позёмка во время бури
	if (sandstorm_intensity > 0.01) {
		float drift = fbm(world_pos.xz * 0.16 + vec2(TIME * 2.4, TIME * 1.3));
		vec3 storm_dust = mix(vec3(0.84, 0.66, 0.44), vec3(0.62, 0.42, 0.30), canyon_w);
		col = mix(col, storm_dust, smoothstep(0.32, 0.85, drift) * sandstorm_intensity * 0.36);
	}

	float eff_depth = ripple_strength * (0.28 + 0.72 * dist_fade) * (1.0 - road_mask * 0.50);
	ALBEDO = col;
	ROUGHNESS = clamp(mix(sand_rough * roughness_base, 0.92, rock_mask) - glint * 0.25, 0.45, 0.98);
	SPECULAR = specular_amt;
	NORMAL_MAP = normalize(n_final) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = eff_depth;
}
