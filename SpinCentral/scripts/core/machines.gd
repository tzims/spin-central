class_name Machines
extends RefCounted
## Machine catalogue. Only Volt Grid is playable in the first release; the others are
## shown locked so players can see what they're levelling towards.

const LIST := [
	{
		"id": "volt_grid",
		"name": "VOLT GRID",
		"tagline": "Link touching symbols and charge the grid. 4 Volt Cores trigger Overload.",
		"unlock_level": 1,
		"playable": true,
		"color": Color("2ee6cf"),
	},
	{
		"id": "orbit",
		"name": "ORBIT",
		"tagline": "Three spinning rings. Line up the spokes.",
		"unlock_level": 5,
		"playable": false,
		"color": Color("7c9cff"),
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
