class_name NamePrompt
extends RefCounted
## Pick a username: asked for the first time a player opens a leaderboard or their club page
## (names are what other players see), and from Settings to change it.
## Names appear on the weekly leaderboards. Rules (length, characters, blocked words) are in Economy.

const ERRORS := {
	"name_taken": "Someone already has that name. Try another.",
	"name_length": "Use 3 to 16 characters.",
	"name_chars": "Start with a letter, then use letters, numbers or _ only.",
	"name_blocked": "That name isn't allowed. Please choose another.",
	"name_cooldown": "You can change your name once a week.",
	"network": "No connection. Check your internet and try again.",
}


static func suggestion() -> String:
	return "%s%s%d" % [Economy.ADJECTIVES.pick_random(), Economy.NOUNS.pick_random(), randi_range(10, 99)]


## Runs `then` straight away if the player has a name, or after they pick one. Test runs skip the
## prompt unless --name_prompt is given.
static func ensure(host: Node, then: Callable) -> void:
	var args := OS.get_cmdline_user_args() if OS.is_debug_build() else PackedStringArray()
	var test_run := false
	for a in args:
		test_run = test_run or a.begins_with("--profile=")
	if GameState.name_chosen() or (test_run and not args.has("--name_prompt")):
		then.call()
		return
	open(host, true, then)


static func open(host: Node, first_time: bool, on_done: Callable = Callable()) -> void:
	var m := Modal.open(host, "Choose your username" if first_time else "Change username", 640, first_time)
	m.add_text("Shown to other players on leaderboards.", 24, UIKit.TEXT)
	var edit := LineEdit.new()
	edit.placeholder_text = "e.g. " + suggestion()
	edit.max_length = Economy.NAME_MAX
	edit.custom_minimum_size = Vector2(580, 84)
	edit.add_theme_font_size_override("font_size", 34)
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not first_time:
		edit.text = String(GameState.profile.get("name", ""))
	m.content.add_child(edit)
	var hint := m.add_text("3 to 16 letters, numbers or _", 20)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var dice := UIKit.button("SUGGEST", 24, false, UIKit.CYAN)
	dice.custom_minimum_size = Vector2(190, 76)
	dice.pressed.connect(func() -> void:
		edit.text = suggestion()
		edit.text_changed.emit(edit.text))
	row.add_child(dice)
	var save := UIKit.button("SAVE NAME", 28, true, UIKit.PINK)
	save.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save.custom_minimum_size.y = 76
	row.add_child(save)
	m.content.add_child(row)
	edit.text_changed.connect(func(t: String) -> void:
		var err := Economy.check_name(t)
		hint.text = "Looks good!" if err == "" else (ERRORS.get(err, "") if t.length() >= Economy.NAME_MIN else "3 to 16 letters, numbers or _")
		hint.add_theme_color_override("font_color", UIKit.MINT if err == "" else UIKit.TEXT_DIM))
	if not first_time:
		m.add_text("After this you can change it again in 7 days.", 18)
	save.pressed.connect(func() -> void:
		var name := edit.text.strip_edges()
		var err := Economy.check_name(name)
		if err != "":
			hint.text = ERRORS.get(err, "Please try another name.")
			hint.add_theme_color_override("font_color", Color("ff8a8a"))
			Sfx.play("deny")
			return
		save.disabled = true
		var res := await GameState.set_player_name(name)
		save.disabled = false
		if res.get("ok", false):
			Sfx.play("levelup")
			m.close()
			if on_done.is_valid():
				on_done.call()
		else:
			hint.text = ERRORS.get(String(res.get("error", "")), "Couldn't save that name. Please try again.")
			hint.add_theme_color_override("font_color", Color("ff8a8a"))
			Sfx.play("deny"))
