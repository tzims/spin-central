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
	if r < 8.0:
		return
	if rank >= 6:
		rim = Color.from_hsv(fposmod(Time.get_ticks_msec() / 8000.0, 1.0), 0.45, 1.0)
	# a dark outline, a metal rim in the rank's colour (lit on top, shaded below), then the field
	var outer := _shield(c, r)
	var rim_pts := _shield(c, r * 0.92)
	var inner := _shield(c, r * 0.78)
	UIKit.poly(self, outer, Color(0.03, 0.035, 0.05, 0.95))
	var rc := PackedColorArray()
	for p in rim_pts:
		rc.append(rim.lightened(0.25).lerp(rim.darkened(0.35), clampf((p.y - (c.y - r)) / (2.0 * r), 0.0, 1.0)))
	draw_polygon(rim_pts, rc)
	var cols := PackedColorArray()
	for p in inner:
		cols.append(col.lerp(col.darkened(0.55), clampf((p.y - (c.y - r)) / (2.0 * r), 0.0, 1.0)))
	draw_polygon(inner, cols)
	# heraldic division: the upper-left half of the field catches more light
	var half := PackedVector2Array([c + Vector2(-r, -r), c + Vector2(r, -r), c + Vector2(-r, r)])
	for piece in Geometry2D.intersect_polygons(inner, half):
		UIKit.poly(self, piece, Color(1, 1, 1, 0.1))
	draw_polyline(PackedVector2Array([rim_pts[rim_pts.size() - 1], rim_pts[0], rim_pts[1], rim_pts[2]]), Color(1, 1, 1, 0.6), maxf(1.0, r * 0.04), true)
	var icon: String = ICONS[clampi(emblem, 0, ICONS.size() - 1)]
	var ic := c + Vector2(0, -r * 0.1)
	# a dark outline round the emblem keeps it sharp on every colour
	for o: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1)]:
		BadgeArt.draw_icon(self, icon, ic + o * maxf(1.5, r * 0.04), r * 0.4, Color(0, 0, 0, 0.35))
	BadgeArt.draw_icon(self, icon, ic, r * 0.4, Color.WHITE)
	# rank stars along the foot of the shield
	var stars := clampi(rank, 0, 6)
	if stars > 0 and r >= 24.0:
		var n := mini(stars, 3)
		for k in n:
			BadgeArt.draw_icon(self, "star", c + Vector2((k - (n - 1) / 2.0) * r * 0.22, r * 0.5), r * 0.1, Color(rim.lightened(0.3), 0.95))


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
