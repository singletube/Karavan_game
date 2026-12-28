extends Node3D

enum AMMO_TYPES
{
	LIGHTAMMO, MEDIUMAMMO, HEAVYAMMO, SHELLAMMO, EXPLOSIVEAMMO, BOLTAMMO
}

var ammo_dict : Dictionary[AMMO_TYPES, int] = { #key = ammo type, value = ammo start number
	AMMO_TYPES.LIGHTAMMO : 90,
	AMMO_TYPES.MEDIUMAMMO : 120,
	AMMO_TYPES.HEAVYAMMO : 18,
	AMMO_TYPES.SHELLAMMO : 224,
	AMMO_TYPES.EXPLOSIVEAMMO : 5,
	AMMO_TYPES.BOLTAMMO : 24,
}

var max_nb_per_ammo_dict : Dictionary[AMMO_TYPES, int] = { #key = ammo type, value = ammo max number
	AMMO_TYPES.LIGHTAMMO : 180,
	AMMO_TYPES.MEDIUMAMMO : 300,
	AMMO_TYPES.HEAVYAMMO : 45,
	AMMO_TYPES.SHELLAMMO  : 512,
	AMMO_TYPES.EXPLOSIVEAMMO : 10,
	AMMO_TYPES.BOLTAMMO : 48,
}

func refill_ammo(percent: float = 0.5) -> void:
	for t in ammo_dict.keys():
		var max_val: int = max_nb_per_ammo_dict.get(t, 100)
		var gain: int = maxi(1, int(round(max_val * percent)))
		ammo_dict[t] = mini(max_val, ammo_dict[t] + gain)

func add_ammo(amount: int = 60) -> void:
	refill_ammo(0.5)

	
