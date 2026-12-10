class_name SoundLab
extends Page
## Test builds: go through the game's sounds one at a time. Each style can be played and seen
## (its waveform, with a playhead), and USE THIS makes it the game's sound from then on.
## Sound files put in audio/sfx_library/<sound id>/ show up here as extra choices.

static var index := 0

var _synth := SfxSynth.new(11)
var _cache := {} ## "id|key" -> Array[AudioStream]
var _waves: Array[WaveView] = []
var _count: Label
var _bar: MeterBar
var _name: Label
var _when: Label


func _init() -> void:
	title = "Sound Lab"


func build() -> void:
	for ch in top.get_children():
		ch.queue_free()
	var card: Array = Page.card(UIKit.CYAN, true)
	var head := HBoxContainer.new()
	_count = UIKit.label("", 20, UIKit.CYAN, 900)
	head.add_child(_count)
	head.add_child(UIKit.spacer())
	head.add_child(UIKit.label("tap a style to hear it", 18, UIKit.TEXT_DIM, 700))
	(card[1] as VBoxContainer).add_child(head)
	_bar = MeterBar.new(10)
	_bar.color_a = UIKit.CYAN
	_bar.color_b = UIKit.PINK
	_bar.max_value = SfxSynth.SOUNDS.size()
	(card[1] as VBoxContainer).add_child(_bar)
	_name = UIKit.label("", 40, UIKit.TEXT, 900)
	(card[1] as VBoxContainer).add_child(_name)
	_when = Page.wrap("", 22, UIKit.TEXT_DIM)
	(card[1] as VBoxContainer).add_child(_when)
	top.add_child(card[0])
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 14)
	var prev := UIKit.button("PREVIOUS", 24, false, UIKit.CYAN)
	prev.size_flags_horizontal = SIZE_EXPAND_FILL
	prev.custom_minimum_size.y = 72
	prev.pressed.connect(func() -> void: _go(-1))
	var nxt := UIKit.button("NEXT SOUND", 24, true, UIKit.CYAN)
	nxt.add_theme_color_override("font_color", UIKit.BG_DEEP)
	nxt.size_flags_horizontal = SIZE_EXPAND_FILL
	nxt.custom_minimum_size.y = 72
	nxt.pressed.connect(func() -> void: _go(1))
	nav.add_child(prev)
	nav.add_child(nxt)
	top.add_child(nav)
	_show()


func _go(d: int) -> void:
	Sfx.stop_preview()
	index = posmod(index + d, SfxSynth.SOUNDS.size())
	_show()


func _show() -> void:
	clear_body()
	_waves.clear()
	var s: Dictionary = SfxSynth.SOUNDS[index]
	var id := String(s["id"])
	_count.text = "SOUND %d OF %d" % [index + 1, SfxSynth.SOUNDS.size()]
	_bar.set_value(index + 1, true, 0.25)
	_name.text = String(s["name"])
	_when.text = "Plays: " + String(s["when"])
	var current := Sfx.choice(id)
	var opts: Array = []
	for o in s["options"]:
		opts.append({"key": String(o[0]), "name": String(o[1]), "desc": String(o[2])})
	for path in SfxSynth.library_files(id):
		opts.append({"key": String(path), "name": String(path).get_file().get_basename(), "desc": "Your file: audio/sfx_library/%s/%s" % [id, String(path).get_file()]})
	for o in opts:
		body.add_child(_option(id, o, o["key"] == current))
	body.add_child(Page.wrap("Want to try a downloaded sound? Put .wav or .ogg files in SpinCentral/audio/sfx_library/%s/ and they'll appear here as extra choices." % id, 19))
	body.add_child(UIKit.spacer(false, 30, true))


func _streams_for(id: String, key: String) -> Array[AudioStream]:
	var ck := id + "|" + key
	if not _cache.has(ck):
		_cache[ck] = _synth.make(id, key)
	return _cache[ck]


func _option(id: String, o: Dictionary, using: bool) -> Control:
	var key := String(o["key"])
	var p := UIKit.panel(UIKit.PANEL, 24, Color(UIKit.CYAN, 0.9) if using else Color(1, 1, 1, 0.1), 16.0, Color(UIKit.CYAN, 0.2) if using else Color.TRANSPARENT)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	var play := IconButton.new("play", 76, UIKit.CYAN)
	row.add_child(play)
	var txt := VBoxContainer.new()
	txt.size_flags_horizontal = SIZE_EXPAND_FILL
	txt.add_theme_constant_override("separation", 2)
	txt.add_child(UIKit.label(String(o["name"]), 28, UIKit.TEXT, 900))
	txt.add_child(Page.wrap(String(o["desc"]), 19))
	row.add_child(txt)
	var use := UIKit.button("IN USE" if using else "USE THIS", 21, not using, UIKit.CYAN)
	use.disabled = using
	if not using:
		use.add_theme_color_override("font_color", UIKit.BG_DEEP)
	use.custom_minimum_size = Vector2(150, 64)
	use.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(use)
	v.add_child(row)
	var wave := WaveView.new()
	wave.custom_minimum_size.y = 96
	wave.color = UIKit.CYAN if using else Color(UIKit.TEXT_DIM, 0.9)
	v.add_child(wave)
	_waves.append(wave)
	# made the first time it's needed (building every style up front would take a few seconds)
	var ready_wave := func() -> Array[AudioStream]:
		var st := _streams_for(id, key)
		if not st.is_empty() and wave.stream == null:
			wave.set_stream(st[0])
		return st
	ready_wave.call_deferred()
	var listen := func() -> void:
		var st: Array[AudioStream] = ready_wave.call()
		if st.is_empty():
			toast("Couldn't load that sound")
			return
		var one: AudioStream = st.pick_random() if id == "coin" else st[0]
		for w in _waves:
			w.stop()
		wave.set_stream(one)
		wave.start()
		Sfx.preview(one, id)
	play.pressed.connect(listen)
	Page.tappable(wave, listen)
	use.pressed.connect(func() -> void:
		Sfx.set_choice(id, key, ready_wave.call())
		listen.call()
		toast("%s now uses %s" % [String(SfxSynth.info(id)["name"]), String(o["name"])])
		_show())
	return p
