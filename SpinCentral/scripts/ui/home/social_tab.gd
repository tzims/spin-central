class_name SocialTab
extends Control
## The home screen's Club page: a CLUB / FRIENDS switch at the top, then the club (or the friends
## list) below. Players who aren't in a club get a suggestion to join or start one the first time
## they come here each session; both open at level Economy.CLUB_LEVEL.

static var _prompted := false

var section := "club"
var _page: Page


func _ready() -> void:
	show_section(section)


func show_section(which: String) -> void:
	section = which
	if _page:
		_page.queue_free()
	_page = FriendsPage.new() if which == "friends" else ClubPage.new()
	_page.embedded = true
	_page.title_control = _switch()
	_page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_page)


## Called by the home screen whenever this page comes into view.
func on_shown() -> void:
	if Tutorial.is_active():
		return # no pop-ups while the tour shows this page
	var root := get_tree().get_first_node_in_group("ui_root")
	NamePrompt.ensure(root, func() -> void:
		if section == "club" and not GameState.in_club() and not SocialTab._prompted and GameState.level >= Economy.CLUB_LEVEL:
			SocialTab._prompted = true
			ClubPage.show_prompt(root, _focus_search, func() -> void:
				ClubForms.create(root, func() -> void: show_section("club"))))


## JOIN A CLUB in the prompt: the FIND tab is already showing, so put the cursor in its search box.
func _focus_search() -> void:
	for e in _page.find_children("*", "LineEdit", true, false):
		(e as LineEdit).grab_focus()
		return


func _switch() -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 0)
	h.size_flags_horizontal = SIZE_EXPAND_FILL
	for k in [["club", "CLUB"], ["friends", "FRIENDS"]]:
		var on: bool = k[0] == section
		var b := UIKit.button(String(k[1]), 26, on, UIKit.CYAN)
		b.custom_minimum_size = Vector2(190, 64)
		if on:
			b.add_theme_color_override("font_color", UIKit.BG_DEEP)
			b.add_theme_color_override("font_hover_color", UIKit.BG_DEEP)
		var id: String = k[0]
		b.pressed.connect(func() -> void:
			if id != section:
				show_section(id))
		h.add_child(b)
	return h
