class_name WaveView
extends Control
## A sound's waveform as a row of bars (louder = taller), with a playhead sweeping across while
## it plays. Used by the Sound Lab.

const BARS := 90

var stream: AudioStream
var color := UIKit.CYAN
var _peaks := PackedFloat32Array()
var _len := 0.0
var _started := -1.0


func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	set_process(false)


func set_stream(s: AudioStream) -> void:
	stream = s
	_peaks = SfxSynth.peaks(s, BARS)
	_len = maxf(0.05, s.get_length())
	queue_redraw()


func start() -> void:
	_started = Time.get_ticks_msec() / 1000.0
	set_process(true)


func stop() -> void:
	_started = -1.0
	set_process(false)
	queue_redraw()


func _process(_delta: float) -> void:
	queue_redraw()
	if _started >= 0.0 and Time.get_ticks_msec() / 1000.0 - _started > _len + 0.1:
		stop()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_style_box(UIKit.box(Color(0, 0, 0, 0.35), 16), r)
	if _peaks.is_empty():
		UIKit.draw_text_centered(self, "making…", size / 2.0, 18, UIKit.TEXT_DIM)
		return
	var w := (size.x - 24.0) / BARS
	var mid := size.y / 2.0
	var played := -1.0
	if _started >= 0.0:
		played = clampf((Time.get_ticks_msec() / 1000.0 - _started) / _len, 0.0, 1.0)
	for k in BARS:
		var h := maxf(2.0, _peaks[k] * (size.y - 20.0))
		var x := 12.0 + k * w
		var col := color
		if played >= 0.0:
			col = color.lightened(0.45) if float(k) / BARS <= played else Color(color, 0.35)
		draw_rect(Rect2(x + w * 0.15, mid - h / 2.0, w * 0.7, h), col)
	if played >= 0.0:
		var px := 12.0 + played * (size.x - 24.0)
		draw_line(Vector2(px, 6), Vector2(px, size.y - 6), Color.WHITE, 3.0, true)
	# length in the corner
	UIKit.draw_text_centered(self, "%.2fs" % _len, Vector2(size.x - 44.0, 16.0), 15, Color(1, 1, 1, 0.55))
