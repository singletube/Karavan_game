extends Node3D

enum AMMO_TYPES
{
	LIGHTAMMO, MEDIUMAMMO, HEAVYAMMO, SHELLAMMO, EXPLOSIVEAMMO, BOLTAMMO
}

var ammo_dict : Dictionary[AMMO_TYPES, int] = { #key = ammo type, value = ammo start number
	AMMO_TYPES.LIGHTAMMO : 12,
	AMMO_TYPES.MEDIUMAMMO : 15,
	AMMO_TYPES.HEAVYAMMO : 3,
	AMMO_TYPES.SHELLAMMO : 24,
	AMMO_TYPES.EXPLOSIVEAMMO : 0,
	AMMO_TYPES.BOLTAMMO : 8,
}

var max_nb_per_ammo_dict : Dictionary[AMMO_TYPES, int] = { #key = ammo type, value = ammo max number
	AMMO_TYPES.LIGHTAMMO : 120,
	AMMO_TYPES.MEDIUMAMMO : 210,
	AMMO_TYPES.HEAVYAMMO : 30,
	AMMO_TYPES.SHELLAMMO  : 256,
	AMMO_TYPES.EXPLOSIVEAMMO : 6,
	AMMO_TYPES.BOLTAMMO : 36,
}

func refill_ammo(percent: float = 0.22) -> void:
	for t in ammo_dict.keys():
		if t == AMMO_TYPES.EXPLOSIVEAMMO:
			# Взрывчатка не сыплется пачками: максимум +1 ракета при крупном пополнении, если запас мал
			if percent >= 0.30 and ammo_dict[t] < 3:
				ammo_dict[t] = mini(max_nb_per_ammo_dict.get(t, 6), ammo_dict[t] + 1)
			continue
		var max_val: int = max_nb_per_ammo_dict.get(t, 100)
		var gain: int = maxi(1, int(round(max_val * percent)))
		if t == AMMO_TYPES.SHELLAMMO:
			gain = maxi(8, int(round(float(gain) / 8.0)) * 8)
		ammo_dict[t] = mini(max_val, ammo_dict[t] + gain)

func add_ammo(amount: int = 30) -> void:
	refill_ammo(clampf(float(amount) / 100.0, 0.08, 0.50))

func add_scavenged_ammo(tier: String = "small", preferred_ammo_type: int = -1) -> String:
	var regular_types: Array[int] = [
		AMMO_TYPES.LIGHTAMMO,
		AMMO_TYPES.MEDIUMAMMO,
		AMMO_TYPES.HEAVYAMMO,
		AMMO_TYPES.SHELLAMMO,
		AMMO_TYPES.BOLTAMMO,
	]
	var chosen: Array[int] = []
	if preferred_ammo_type in regular_types:
		chosen.append(preferred_ammo_type)

	var target_count: int = 1 if tier == "drop" else (2 if tier == "small" else randi_range(2, 3))
	var pool: Array[int] = regular_types.duplicate()
	pool.shuffle()
	for t in pool:
		if chosen.size() >= target_count:
			break
		if not chosen.has(t):
			chosen.append(t)

	var parts: Array[String] = []
	for t in chosen:
		var gain: int = 0
		match t:
			AMMO_TYPES.LIGHTAMMO:
				gain = randi_range(2, 4) if tier == "drop" else (randi_range(4, 6) if tier == "small" else randi_range(5, 8))
			AMMO_TYPES.MEDIUMAMMO:
				gain = randi_range(5, 8) if tier == "drop" else (randi_range(10, 15) if tier == "small" else randi_range(14, 20))
			AMMO_TYPES.HEAVYAMMO:
				gain = 1 if tier == "drop" else (randi_range(2, 3) if tier == "small" else randi_range(2, 4))
			AMMO_TYPES.SHELLAMMO:
				var shells: int = 1 if tier == "drop" else (randi_range(2, 3) if tier == "small" else randi_range(3, 4))
				gain = shells * 8
			AMMO_TYPES.BOLTAMMO:
				gain = randi_range(1, 2) if tier == "drop" else (randi_range(3, 4) if tier == "small" else randi_range(3, 5))

		var max_val: int = int(max_nb_per_ammo_dict.get(t, 100))
		var cur_val: int = int(ammo_dict.get(t, 0))
		var next_val: int = mini(max_val, cur_val + gain)
		var actual_gain: int = next_val - cur_val
		ammo_dict[t] = next_val
		if actual_gain > 0:
			match t:
				AMMO_TYPES.LIGHTAMMO:
					parts.append("+%d РЕВ." % actual_gain)
				AMMO_TYPES.MEDIUMAMMO:
					parts.append("+%d АК" % actual_gain)
				AMMO_TYPES.HEAVYAMMO:
					parts.append("+%d ВИНТ." % actual_gain)
				AMMO_TYPES.SHELLAMMO:
					parts.append("+%d ДРОБ." % maxi(1, int(round(float(actual_gain) / 8.0))))
				AMMO_TYPES.BOLTAMMO:
					parts.append("+%d БОЛТ." % actual_gain)

	if tier == "stash" and randf() < 0.15:
		var cur_exp: int = int(ammo_dict.get(AMMO_TYPES.EXPLOSIVEAMMO, 0))
		var max_exp: int = int(max_nb_per_ammo_dict.get(AMMO_TYPES.EXPLOSIVEAMMO, 6))
		if cur_exp < mini(3, max_exp):
			ammo_dict[AMMO_TYPES.EXPLOSIVEAMMO] = cur_exp + 1
			parts.append("+1 РПГ")

	if parts.is_empty():
		return "ПАТРОНЫ (КАРМАНЫ ПОЛНЫ)"
	return " · ".join(parts)


func add_single_ammo_type(ammo_type: int, count: int) -> Dictionary:
	var label: String = "ПАТРОНЫ"
	match ammo_type:
		AMMO_TYPES.LIGHTAMMO:
			label = ".44 РЕВ."
		AMMO_TYPES.MEDIUMAMMO:
			label = "7.62 АК"
		AMMO_TYPES.HEAVYAMMO:
			label = "7.62×54 ВИНТ."
		AMMO_TYPES.SHELLAMMO:
			label = "12К ДРОБ."
		AMMO_TYPES.BOLTAMMO:
			label = "БОЛТЫ"
		AMMO_TYPES.EXPLOSIVEAMMO:
			label = "РПГ"

	if not ammo_dict.has(ammo_type):
		return {"added": 0, "raw_added": 0, "label": label, "full": true}

	var max_val: int = int(max_nb_per_ammo_dict.get(ammo_type, 100))
	var cur_val: int = int(ammo_dict.get(ammo_type, 0))
	var raw_gain: int = count * 8 if ammo_type == AMMO_TYPES.SHELLAMMO else count
	var next_val: int = mini(max_val, cur_val + raw_gain)
	var actual_raw: int = next_val - cur_val
	ammo_dict[ammo_type] = next_val

	if actual_raw <= 0:
		return {"added": 0, "raw_added": 0, "label": label, "full": true}

	var display_added: int = maxi(1, int(round(float(actual_raw) / 8.0))) if ammo_type == AMMO_TYPES.SHELLAMMO else actual_raw
	return {"added": display_added, "raw_added": actual_raw, "label": label, "full": false}
