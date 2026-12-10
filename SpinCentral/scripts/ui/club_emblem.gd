class_name ClubEmblem
extends Control
## A club's crest: a shield in the club's colour with its chosen emblem and a rim in the
## club's rank metal (bronze up to rainbow for Legend).

const ICONS := ["bolt", "crown", "flame", "star", "shield", "gem", "skull", "wings", "moon", "clover", "rocket", "heart"]
const RANK_RIMS := [Color("c98a55"), Color("d7dde8"), Color("ffcc4d"), Color("8fe9ff"), Color("b8f6ff"), Color("ff6bd5"), Color.WHITE]

var emblem := 0
var color := 0
var rank := 0


func _init(p_emblem: int = 0, p_color: int = 0, p_rank: int = 0, px: float = 96.0) -> void:
	emblem = p_emblem
	color = p_color
	rank = p_rank
	custom_minimum_size = Vector2(px, px)
	mouse_filter = MOUSE_FILTER_IGNORE


static func from(club: Dictionary, px: float = 96.0) -> ClubEmblem:
	return ClubEmblem.new(int(club.get("emblem", 0)), int(club.get("color", 0)), int(club.get("rank", 0)), px)


func set_look(p_emblem: int, p_color: int) -> void:
	emblem = p_emblem
	color = p_color
	queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) / 2.0
	var col: Color = ClubRules.PALETTE[clampi(color, 0, ClubRules.PALETTE.size() - 1)]
	var rim: Color = RANK_RIMS[clampi(rank, 0, RANK_RIMS.size() - 1)]
	var outer := _shield(c, r)
	var inner := _shield(c, r * 0.82)
	draw_colored_polygon(outer, rim if rank < 6 else Color.from_hsv(fposmod(Time.get_ticks_msec() / 8000.0, 1.0), 0.45, 1.0))
	var cols := PackedColorArray()
	for p in inner:
		cols.append(col.lerp(col.darkened(0.6), clampf((p.y - (c.y - r)) / (2.0 * r), 0.0, 1.0)))
	draw_polygon(inner, cols)
	BadgeArt.draw_icon(self, ICONS[clampi(emblem, 0, ICONS.size() - 1)], c + Vector2(0, -r * 0.04), r * 0.42, Color(0, 0, 0, 0.3))
	BadgeArt.draw_icon(self, ICONS[clampi(emblem, 0, ICONS.size() - 1)], c + Vector2(0, -r * 0.08), r * 0.42, Color.WHITE)


static func _shield(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array([c + Vector2(-r * 0.82, -r * 0.78), c + Vector2(0, -r * 0.95), c + Vector2(r * 0.82, -r * 0.78)])
	for k in range(1, 9): # no repeated corners, or the polygon won't triangulate
		var t := k / 8.0
		# right side curving down to the point
		pts.append(c + Vector2(r * 0.82 * cos(t * PI * 0.5), -r * 0.78 + t * r * 1.0 + sin(t * PI * 0.5) * r * 0.75))
	for k in range(1, 8):
		var t := 1.0 - k / 8.0
		pts.append(c + Vector2(-r * 0.82 * cos(t * PI * 0.5), -r * 0.78 + t * r * 1.0 + sin(t * PI * 0.5) * r * 0.75))
	return pts
