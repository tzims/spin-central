class_name Machines
extends RefCounted
## Machine catalogue. Only Volt Grid is playable in the first release; the others are
## shown locked so players can see what they're levelling towards.

const LIST := [
	{
		"id": "volt_grid",
		"name": "VOLT GRID",
		"tagline": "Link touching symbols. Charge the grid. Trigger Overload.",
		"unlock_level": 1,
		"playable": true,
		"color": Color("35e8ff"),
	},
	{
		"id": "orbit",
		"name": "ORBIT",
		"tagline": "Three spinning rings. Line up the spokes.",
		"unlock_level": 5,
		"playable": false,
		"color": Color("a04dff"),
	},
	{
		"id": "prism_split",
		"name": "PRISM SPLIT",
		"tagline": "Wins split and chain across the grid.",
		"unlock_level": 10,
		"playable": false,
		"color": Color("ff3fa4"),
	},
	{
		"id": "machine_4",
		"name": "???",
		"tagline": "A new original machine.",
		"unlock_level": 15,
		"playable": false,
		"color": Color("3d8bff"),
	},
	{
		"id": "machine_5",
		"name": "???",
		"tagline": "A new original machine.",
		"unlock_level": 20,
		"playable": false,
		"color": Color("ffd23f"),
	},
]
