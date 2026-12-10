class_name SymbolBake
extends RefCounted
## Pre-rendered, motion-blurred pictures of every symbol for spinning reels.
##
## A spinning reel shows dozens of symbols a second. Drawing each one from shapes costs
## about 1 ms; drawing a ready-made picture costs almost nothing. The pictures are made once,
## shortly after start-up, at twice the layout size so they stay sharp on a phone, and they
## carry a real motion-blur smear (the symbol repeated along the direction of travel, fading
## out), which looks more like a fast reel than a single stretched copy did. Until they're
## ready, reels simply draw symbols the old way.

const SCALE := 2.0
## Copies stacked to make the smear: vertical offset (x radius) and opacity.
const GHOSTS := [[-0.3, 0.12], [0.3, 0.12], [-0.15, 0.3], [0.15, 0.3], [0.0, 1.0]]
const ATLAS_WIDTH := 2048

static var _tex := {}
static var _material: CanvasItemMaterial
static var _started := false


static func is_ready() -> bool:
	return not _tex.is_empty()


## The picture for a Magma Vaults symbol (tier only matters for Vaults), or null.
static func magma(sym: int, tier: int = 1) -> Texture2D:
	return _tex.get("m%d_%d" % [sym, tier if sym == MagmaMath.VAULT else 1])


static func volt(sym: int) -> Texture2D:
	return _tex.get("v%d" % sym)


## The area a picture covers around a symbol of radius r (glows and the smear reach past the cell).
static func extent(r: float) -> Vector2:
	return Vector2(r * 2.9, r * 4.6)


## Pictures are stored with their colours already multiplied by opacity, so they're drawn with
## this blend mode (normal blending would darken the soft edges).
static func material() -> CanvasItemMaterial:
	if _material == null:
		_material = CanvasItemMaterial.new()
		_material.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	return _material


static func magma_radius() -> float:
	return minf(MagmaBoard.CELL_W * 0.44, MagmaBoard.CELL_H * 0.4)


static func volt_radius() -> float:
	return minf(VoltBoard.CELL_W * 0.4, VoltBoard.CELL_H * 0.3)


## Makes every picture. Call once (main does it after start-up); safe to call again.
static func bake(host: Node) -> void:
	if _started or DisplayServer.get_name() == "headless":
		return
	_started = true
	var jobs := []
	for s in MagmaMath.VAULT:
		jobs.append({"key": "m%d_1" % s, "kind": "magma", "sym": s, "tier": 1, "r": magma_radius()})
	for tier in range(1, 5):
		jobs.append({"key": "m%d_%d" % [MagmaMath.VAULT, tier], "kind": "magma", "sym": MagmaMath.VAULT, "tier": tier, "r": magma_radius()})
	for s in VoltMath.WILD + 1:
		jobs.append({"key": "v%d" % s, "kind": "volt", "sym": s, "tier": 0, "r": volt_radius()})
	# lay the pictures out in rows
	var x := 0.0
	var y := 0.0
	var row_h := 0.0
	for j in jobs:
		var px := (extent(j["r"]) * SCALE).ceil()
		if x + px.x > ATLAS_WIDTH:
			x = 0.0
			y += row_h
			row_h = 0.0
		j["rect"] = Rect2(Vector2(x, y), px)
		x += px.x + 2.0
		row_h = maxf(row_h, px.y + 2.0)
	var vp := SubViewport.new()
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.size = Vector2i(ATLAS_WIDTH, int(y + row_h))
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	for g in GHOSTS:
		var p := Painter.new()
		p.jobs = jobs
		p.offset = float(g[0])
		p.self_modulate.a = float(g[1])
		p.size = Vector2(vp.size)
		vp.add_child(p)
	host.add_child(vp)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		return
	var atlas := ImageTexture.create_from_image(img)
	for j in jobs:
		var at := AtlasTexture.new()
		at.atlas = atlas
		at.region = j["rect"]
		_tex[j["key"]] = at


## Draws one copy of every symbol, shifted down by `offset` x radius.
class Painter extends Control:
	var jobs: Array = []
	var offset := 0.0

	func _draw() -> void:
		for j in jobs:
			var rect: Rect2 = j["rect"]
			var r: float = float(j["r"]) * SymbolBake.SCALE
			var c := rect.get_center() + Vector2(0, offset * r)
			if j["kind"] == "magma":
				MagmaArt.draw_symbol(self, j["sym"], c, r, 0.0, true, 0.0, j["tier"], "")
			else:
				SymbolArt.draw_symbol(self, j["sym"], c, r, 0.0, true, 0.0)
