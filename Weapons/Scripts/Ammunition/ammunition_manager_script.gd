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

func refill_ammo(percent: float = 0.42) -> void:
	for t in ammo_dict.keys():
		var max_val: int = max_nb_per_ammo_dict.get(t, 100)
		var gain: int = maxi(1, int(round(max_val * percent)))
		ammo_dict[t] = mini(max_val, ammo_dict[t] + gain)

func add_ammo(amount: int = 60) -> void:
	refill_ammo(0.42)

	
