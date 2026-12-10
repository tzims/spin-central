class_name Machines
extends RefCounted
## Machine catalogue. Volt Grid is open from the start and Magma Vaults at level 5 (the levels
## are enforced by Economy.MACHINE_LEVEL); the rest are shown locked so players can see what
## they're levelling towards.

const LIST := [
	{
		"id": "volt_grid",
		"name": "VOLT GRID",
		"tagline": "Link touching symbols and charge the grid. 4 Volt Cores trigger Overload.",
		"unlock_level": 1,
		"playable": true,
		"color": Color("2ee6cf"),
		"chips": [["Cluster wins", Color("2ee6cf")], ["Charged cells", Color("9a7cff")], ["Overload bonus", Color("ff4fa3")]],
	},
	{
		"id": "magma_vaults",
		"name": "MAGMA VAULTS",
		"tagline": "Crack open Vaults of coins. 3 Lava Wilds spin the Magma Wheel.",
		"unlock_level": 5,
		"playable": true,
		"color": Color("ff7a1a"),
		"chips": [["20 lines", Color("ffc44d")], ["Magma Wheel", Color("ff7a1a")], ["Vault Lock", Color("ff4d6a")]],
	},
	{
		"id": "prism_split",
		"name": "PRISM SPLIT",
		"tagline": "Wins split and chain across the grid.",
		"unlock_level": 10,
		"playable": false,
		"color": Color("5be0ff"),
	},
	{
		"id": "machine_4",
		"name": "???",
		"tagline": "A new original machine.",
		"unlock_level": 15,
		"playable": false,
		"color": Color("2f7bff"),
	},
	{
		"id": "machine_5",
		"name": "???",
		"tagline": "A new original machine.",
		"unlock_level": 20,
		"playable": false,
		"color": Color("ffcc4d"),
	},
]
