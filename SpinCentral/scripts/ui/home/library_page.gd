class_name LibraryPage
extends Page
## Every game in one scrollable library of thumbnails: search by name, filter by type (cluster,
## lines, hold & spin...), and keep favourites. Built to stay quick to browse as the number of
## machines grows.

var _query := ""
var _filter := "all"
var _search: LineEdit
var _chips: HBoxContainer


func _init() -> void:
	title = "Library"
	embedded = true


func build() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_search = LineEdit.new()
	_search.placeholder_text = "Search games"
	_search.custom_minimum_size.y = 68
	_search.size_flags_horizontal = SIZE_EXPAND_FILL
	_search.clear_button_enabled = true
	_search.text_changed.connect(func(t: String) -> void:
		_query = t.strip_edges().to_lower()
		_fill())
	row.add_child(_search)
	top.add_child(row)
	# filter chips scroll sideways on their own (the home screen doesn't swipe pages from here)
	var cs := ScrollContainer.new()
	cs.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cs.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	cs.custom_minimum_size.y = 58
	cs.add_to_group("swipe_block")
	_chips = HBoxContainer.new()
	_chips.add_theme_constant_override("separation", 8)
	cs.add_child(_chips)
	top.add_child(cs)
	_make_chips()
	_fill()


func _make_chips() -> void:
	for ch in _chips.get_children():
		ch.queue_free()
	for f in Machines.FILTERS:
		var on: bool = f[0] == _filter
		var b := UIKit.button(String(f[1]), 19, on, UIKit.BLUE)
		b.custom_minimum_size = Vector2(0, 54)
		if on:
			b.add_theme_color_override("font_color", UIKit.BG_DEEP)
		var id: String = f[0]
		b.pressed.connect(func() -> void:
			_filter = id
			_make_chips()
			_fill())
		_chips.add_child(b)


static func favourites() -> Array:
	return GameState.settings.get("favs", [])


static func toggle_favourite(id: String) -> bool:
	var favs: Array = favourites().duplicate()
	if favs.has(id):
		favs.erase(id)
	else:
		favs.append(id)
	GameState.set_setting("favs", favs)
	return favs.has(id)


func _matches(m: Dictionary) -> bool:
	if _query != "" and not String(m["name"]).to_lower().contains(_query) and not String(m.get("short", "")).to_lower().contains(_query):
		return false
	match _filter:
		"all":
			return true
		"favs":
			return favourites().has(m["id"])
		_:
			return (m.get("tags", []) as Array).has(_filter)


func _fill() -> void:
	clear_body()
	var open := []
	var soon := []
	for m in Machines.shown():
		if _matches(m):
			(open if Machines.is_open(m) else soon).append(m)
	if open.is_empty() and soon.is_empty():
		var msg := "No favourites yet. Tap the heart on any game to keep it here." if _filter == "favs" else "No games match that search."
		body.add_child(Page.wrap(msg, 23))
		return
	if not open.is_empty():
		body.add_child(Page.heading("YOUR GAMES", "%d" % open.size(), UIKit.CYAN))
		body.add_child(_grid(open))
	if not soon.is_empty():
		body.add_child(Page.heading("LOCKED & COMING SOON", "%d" % soon.size()))
		body.add_child(_grid(soon))
	body.add_child(UIKit.spacer(false, 24, true))


func _grid(list: Array) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 2
	g.add_theme_constant_override("h_separation", 16)
	g.add_theme_constant_override("v_separation", 18)
	for m in list:
		g.add_child(_tile(m))
	return g


func _tile(m: Dictionary) -> Control:
	var open := Machines.is_open(m)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 6)
	var thumb := MachineThumb.new(m)
	thumb.custom_minimum_size = Vector2(0, 330)
	v.add_child(thumb)
	# favourite heart in the corner
	var fav := Control.new()
	fav.custom_minimum_size = Vector2(64, 64)
	fav.position = Vector2(8, 8)
	fav.mouse_filter = MOUSE_FILTER_STOP
	var faved := favourites().has(m["id"])
	fav.draw.connect(func() -> void:
		UIKit.disc(fav, fav.size / 2.0, 26, Color(0, 0, 0, 0.55))
		BadgeArt.draw_icon(fav, "heart", fav.size / 2.0, 15, Color("ff5470") if faved else Color(1, 1, 1, 0.55)))
	fav.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			faved = LibraryPage.toggle_favourite(m["id"])
			Sfx.play("click")
			fav.queue_redraw()
			if _filter == "favs":
				_fill.call_deferred())
	thumb.add_child(fav)
	var line := HBoxContainer.new()
	var sub := UIKit.label(String(m.get("short", "")), 18, UIKit.TEXT_DIM, 700)
	sub.size_flags_horizontal = SIZE_EXPAND_FILL
	sub.clip_text = true
	line.add_child(sub)
	if not open:
		line.add_child(UIKit.label("LV %d" % int(m["unlock_level"]), 18, m["color"], 900))
	v.add_child(line)
	Page.tappable(thumb, func() -> void:
		var root := get_tree().get_first_node_in_group("ui_root")
		if open:
			root.open_machine(m["id"])
		else:
			PlayTab.show_teaser(root, m))
	return v
