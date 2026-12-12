class_name HomeScreen
extends Control
## The home screen: five pages side by side, swiped left and right or picked from the bar along
## the bottom (Library, Customise, Play, Club, Rewards). It always opens on Play, in the middle.

const TABS := [
	{"id": "library", "name": "LIBRARY", "icon": "library", "color": UIKit.BLUE},
	{"id": "customise", "name": "CUSTOMISE", "icon": "palette", "color": Color("b18cff")},
	{"id": "play", "name": "PLAY", "icon": "play", "color": UIKit.GOLD},
	{"id": "club", "name": "CLUB", "icon": "shield", "color": UIKit.CYAN},
	{"id": "rewards", "name": "REWARDS", "icon": "gift", "color": Color("ff6b9d")},
]
const PLAY := 2
const SIDE := 22 ## the app's side margin: pages keep it, the pager and bar reach the screen edges

static var last_tab := PLAY

var pager: Pager
var nav: NavBar
var _dot_timer := 0.0


func _ready() -> void:
	add_to_group("home_screen")
	var bottom := float(get_tree().get_first_node_in_group("ui_root").call("safe_bottom")) + 6.0
	pager = Pager.new()
	pager.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	pager.offset_left = -SIDE
	pager.offset_right = SIDE
	pager.offset_bottom = 6.0 - NavBar.HEIGHT
	add_child(pager)
	for t in TABS:
		pager.add_page(_builder(String(t["id"])))
	nav = NavBar.new(TABS)
	nav.current = last_tab
	nav.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	nav.offset_left = -SIDE
	nav.offset_right = SIDE
	nav.offset_top = 6.0 - NavBar.HEIGHT
	nav.offset_bottom = bottom
	add_child(nav)
	nav.selected.connect(func(i: int) -> void: go_tab(i))
	pager.page_changed.connect(_on_page)
	await get_tree().process_frame
	pager.go(last_tab, false)
	_on_page(last_tab)
	update_dots()


func _builder(id: String) -> Callable:
	return func() -> Control:
		var page: Control
		match id:
			"library":
				page = LibraryPage.new()
			"customise":
				page = CustomisePage.new()
			"play":
				page = PlayTab.new()
			"club":
				page = SocialTab.new()
			"rewards":
				page = RewardsPage.new()
		# each page keeps the app's side margin inside the full-width pager
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_left", SIDE)
		m.add_theme_constant_override("margin_right", SIDE)
		m.add_child(page)
		return m


## The page's own content (inside its margin), or null if it hasn't been built yet.
func page(id_or_index: Variant) -> Control:
	var i := _index(id_or_index)
	var m := pager.content(i)
	return m.get_child(0) as Control if m and m.get_child_count() > 0 else null


func _index(id_or_index: Variant) -> int:
	if typeof(id_or_index) == TYPE_INT:
		return int(id_or_index)
	for i in TABS.size():
		if TABS[i]["id"] == String(id_or_index):
			return i
	return PLAY


func go_tab(id_or_index: Variant, animate: bool = true) -> void:
	var i := _index(id_or_index)
	if i == pager.index:
		return
	Sfx.play("tab")
	pager.go(i, animate)


## Opens a page, and a section within it (friends lives on the Club page).
func open_section(name: String) -> void:
	match name:
		"profile", "achievements", "customise":
			go_tab("customise")
			if name == "achievements":
				var cp := page("customise") as CustomisePage
				if cp and cp.is_node_ready():
					cp._tab_buttons[CustomisePage.TAB_KIND.find("badge")].pressed.emit()
		"friends", "club":
			go_tab("club")
			var st := page("club") as SocialTab
			if st and st.section != name:
				st.show_section(name)
		_:
			go_tab(name)


## Rebuilds a page next time it's shown (after a level-up opens a machine, for example).
func refresh(id: String) -> void:
	pager.rebuild(_index(id))


func _on_page(i: int) -> void:
	last_tab = i
	nav.select(i)
	var p := page(i)
	if p and p.has_method("on_shown"):
		p.call("on_shown")
	get_tree().call_group("ui_root", "set_parallax", 0.0)
	update_dots()


## Red dots on the bar: rewards waiting, new looks unlocked, a Spinoff result to collect.
func update_dots() -> void:
	if not GameState.is_ready:
		return
	nav.set_dot(1, Looks.fresh().size())
	var ls: Dictionary = GameState.profile.get("last_spinoff", {})
	nav.set_dot(3, 1 if not bool(ls.get("claimed", true)) and int(ls.get("points", 0)) > 0 else 0)
	nav.set_dot(4, int(RewardsPage.counts()["total"]))


func _process(delta: float) -> void:
	_dot_timer += delta
	if _dot_timer > 2.0:
		_dot_timer = 0.0
		update_dots()
