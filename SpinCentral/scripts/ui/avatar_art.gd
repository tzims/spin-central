class_name AvatarArt
extends RefCounted
## Profile pictures (Economy.PICTURES), drawn in code from the game's own art: Volt Grid gems,
## Magma Vaults pieces and badge icons. "initial" is the player's first letter.

const TINT := {
	"ruby": Color("4a0f1c"), "emerald": Color("0c3a26"), "amethyst": Color("2c1450"), "sapphire": Color("0f1f52"),
	"topaz": Color("4a3208"), "diamond": Color("1b3446"), "volt_core": Color("0a1a3d"),
	"lantern": Color("3d1a06"), "pickaxe": Color("2e1d12"), "cart": Color("2b1a10"), "ember": Color("4a1206"),
	"magma_core": Color("3d0c04"), "vault": Color("2a1f12"),
	"heart": Color("4a0f2e"), "crown": Color("3d2e08"), "trophy": Color("3d2e08"), "shield": Color("0d2a45"),
	"rocket": Color("1d1446"),
}
const GEMS := {"amethyst": 0, "topaz": 1, "emerald": 2, "sapphire": 3, "ruby": 4, "diamond": 5, "volt_core": 6}
const MAGMA := {"pickaxe": 0, "lantern": 1, "cart": 3, "ember": 4, "magma_core": 5, "vault": 6}
const ICONS := {"heart": Color("ff5c9a"), "crown": Color("ffd75e"), "trophy": Color("ffcf4d"), "shield": Color("7fd2ff"), "rocket": Color("c8b6ff")}


## Background colour inside the avatar circle (`fallback` for the initial).
static func tint(id: String, fallback: Color) -> Color:
	return TINT.get(id, fallback)


## Draws picture `id` in a circle of radius `rr` centred on `c`.
static func draw_pic(ci: CanvasItem, id: String, c: Vector2, rr: float, t: float, initial: String) -> void:
	if GEMS.has(id):
		SymbolArt.draw_symbol(ci, int(GEMS[id]), c, rr * 0.55, 0.0, false, t)
	elif MAGMA.has(id):
		MagmaArt.draw_symbol(ci, int(MAGMA[id]), c, rr * 0.58, 0.0, false, t, 3, "")
	elif ICONS.has(id):
		UIKit.disc(ci, c, rr * 0.62, Color(ICONS[id], 0.12))
		BadgeArt.draw_icon(ci, id, c, rr * 0.5, ICONS[id])
	else:
		UIKit.draw_text_centered(ci, initial, c, int(rr * 0.95), Color.WHITE)
